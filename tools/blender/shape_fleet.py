"""Postprocess Blender GLBs with Blender's bundled Python and NumPy.

Run after making vehicles. Operate on Hull only, preserving animated nodes,
texture coordinates and material slots. Re-running skips finished files.
"""
import copy
import json
from pathlib import Path
import struct
import numpy as np

ROOT = Path(__file__).resolve().parents[2] / "models/units"
AXLES = {
    "technical": (.95,.4,[1.3,-1.2]), "technical_aa": (.95,.4,[1.3,-1.2]),
    "buggy": (1,.55,[1.2,-1.2]), "rocketlauncher": (1,.52,[1.4,-.4,-1.5]),
    "scud": (1.05,.55,[2.4,.9,-.9,-2.2]),
    "bombtruck": (1,.5,[1.5,-.35,-1.5]), "toxin_truck": (1,.5,[1.5,-.35,-1.5])
}
LAND = list(AXLES) + ["aa","artillery","dozer","apc","heavy_tank","bike","dunebuggy"]
AIR = ["builddrone","drone","glider","sprayer","heli_transport"] + [
    f+"_"+kind for f in ("west","red") for kind in ("heli","jet","bomber")]
DTYPES = {5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}


class Model:
    def __init__(self, name):
        self.path = ROOT / (name+".glb")
        data = self.path.read_bytes()
        length = struct.unpack_from("<I",data,12)[0]
        self.doc = json.loads(data[20:20+length])
        self.buf = bytearray(data[28+length:])

    def read(self,i):
        a = self.doc["accessors"][i]
        view = self.doc["bufferViews"][a["bufferView"]]
        assert "byteStride" not in view
        start = view.get("byteOffset",0)+a.get("byteOffset",0)
        count = a["count"]
        width = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
        return np.frombuffer(self.buf,DTYPES[a["componentType"]],count*width,start).reshape(count,width).copy()

    def store(self,a,data):
        assert np.isfinite(data).all()
        self.buf.extend(bytes(-len(self.buf)%4))
        views = self.doc["bufferViews"]
        a.update(bufferView=len(views),count=len(data),byteOffset=0)
        if "min" in a:
            a.update(min=data.min(axis=0).tolist(),max=data.max(axis=0).tolist())
        raw = data.astype(DTYPES[a["componentType"]]).tobytes()
        views.append(dict(buffer=0,byteOffset=len(self.buf),byteLength=len(raw)))
        self.buf.extend(raw)

    def save(self):
        self.doc["asset"].setdefault("extras",{})["profiled"] = True
        self.buf.extend(bytes(-len(self.buf)%4))
        self.doc["buffers"][0]["byteLength"] = len(self.buf)
        text = json.dumps(self.doc,separators=(",",":")).encode()
        text += b" "*(-len(text)%4)
        header = struct.pack("<4sIII4s",b"glTF",2,28+len(text)+len(self.buf),len(text),b"JSON")
        self.path.write_bytes(header+text+struct.pack("<I4s",len(self.buf),b"BIN\0")+self.buf)

    def wheels(self,template,layout):
        x,r,stations = layout
        materials = self.doc["materials"]
        materials.append(template.doc["materials"][0])
        for side in (-1,1):
            source = template.doc["nodes"][0 if side<0 else 1]
            mesh = copy.deepcopy(template.doc["meshes"][source["mesh"]])
            p = mesh["primitives"][0]
            p["material"] = len(materials)-1
            for table,key in [(p,"indices")]+[(p["attributes"],k) for k in p["attributes"]]:
                a = copy.copy(template.doc["accessors"][table[key]])
                data = template.read(table[key])
                if key=="POSITION":
                    data[:,1:] *= r/.48
                self.store(a,data)
                table[key] = len(self.doc["accessors"])
                self.doc["accessors"].append(a)
            for j,z in enumerate(stations):
                self.doc["scenes"][0]["nodes"].append(len(self.doc["nodes"]))
                self.doc["nodes"].append(dict(name="Wheel%d%s"%(j,"L" if side<0 else "R"),
                    mesh=len(self.doc["meshes"]),translation=[side*x,r,z]))
            self.doc["meshes"].append(mesh)


def profile(name,template):
    model = Model(name)
    doc = model.doc
    if doc["asset"].get("extras",{}).get("profiled"):
        return
    node = next(n for n in doc["nodes"] if n["name"]=="Hull")
    x,y,z,w = node.get("rotation",(0,0,0,1))
    skew = np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
    rot = np.eye(3)+2*(w*skew+skew@skew)
    origin = np.array(node.get("translation",(0,0,0)))
    assert "scale" not in node or np.allclose(node["scale"],1)
    hull = doc["meshes"][node["mesh"]]
    body = []
    removed = 0
    for prim in hull["primitives"]:
        material = doc["materials"][prim["material"]]["name"].split("_")[0]
        ids = prim["attributes"]
        fields = {k:model.read(v) for k,v in ids.items()}
        points = fields["POSITION"]@rot.T+origin
        triangles = model.read(prim["indices"]).reshape(-1,3).astype(int)
        if name in AXLES and material in ("Rubber","Steel","Dark"):
            # Remove complete cylinder faces only. Keep the axle and spare wheel.
            half,r,stations = AXLES[name]
            mask = np.zeros(len(points),bool)
            width = .25 if name=="buggy" else .19
            for station in stations:
                dist = np.hypot(points[:,1]-r,points[:,2]-station)
                for rad,depth in [(r,width),(.55*r,width+.02),(.2*r,width+.04)]:
                    mask |= (abs(dist-rad)<.002)&(abs(abs(abs(points[:,0])-half)-depth)<.002)
            keep = ~mask[triangles].all(axis=1)
            removed += int((~keep).sum())
            triangles = triangles[keep]
            if not len(triangles):
                continue
        body.append(prim)
        if material in ("TeamPaint","Glass","DozerYellow","HullSand","TransportHull","Olive","CanvasPlane"):
            # Refine long panels before bending. Split each shared edge once.
            edges = np.sort(triangles[:,[[0,1],[1,2],[2,0]]],axis=2)
            unique,reverse = np.unique(edges.reshape(-1,2),axis=0,return_inverse=True)
            a,b,c = triangles.T
            d,e,f = (reverse.reshape(-1,3)+len(points)).T
            triangles = np.vstack([np.column_stack(t) for t in [(a,d,f),(b,e,d),(c,f,e),(d,e,f)]])
            for key,values in fields.items():
                fields[key] = np.vstack([values,values[unique].mean(axis=1)])
            pos = fields["POSITION"]@rot.T+origin
            lateral,h,fore = pos.T
            if name in AIR:
                # Subtle dihedral outboard, rounded shoulders on the fuselage.
                out = np.maximum(np.abs(lateral)-.85,0)
                h += np.minimum(out*.062,.17) if "heli" not in name else 0
                lateral *= 1-.065*np.clip(h,0,1)*np.exp(-lateral*lateral)
            elif name in AXLES and name!="buggy":
                start = 1.28 if name.startswith("technical") else 1.48
                belt = np.clip(h-start,0,1)
                fore -= .31*belt*np.clip((fore-.1)*1.8,0,1)
                lateral *= 1-.095*belt
                h += .038*np.maximum(0,1-lateral*lateral)*np.clip((h-1.15)*2,0,1)
            else:
                lateral *= 1-.044*np.clip(h-.82,0,1)
                h += .046*np.exp(-lateral*lateral)*np.clip(h-.62,0,1)
            fields["POSITION"] = (pos-origin)@rot
            # Recompute normals on each UV island, without welding hard creases.
            v = fields["POSITION"][triangles]
            normals = np.zeros_like(fields["POSITION"])
            face = np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0])
            for col in triangles.T:
                np.add.at(normals,col,face)
            length = np.linalg.norm(normals,axis=1)
            ok = length>1e-10
            normals[ok] /= length[ok,None]
            normals[~ok] = fields["NORMAL"][~ok]
            fields["NORMAL"] = normals
        used,inv = np.unique(triangles.ravel(),return_inverse=True)
        assert len(used)<65535
        for table,key,values in [(ids,k,v[used]) for k,v in fields.items()]+[(prim,"indices",inv.reshape(-1,1))]:
            accessor = copy.copy(doc["accessors"][table[key]])
            model.store(accessor,values)
            table[key] = len(doc["accessors"])
            doc["accessors"].append(accessor)
    hull["primitives"] = body
    if name in AXLES:
        count = len(AXLES[name][2])*2
        assert removed==count*140,(name,removed,count)
        model.wheels(template,AXLES[name])
    print(name,removed)
    model.save()


if __name__=="__main__":
    template = Model("west_truck")
    for name in LAND+AIR:
        profile(name,template)
