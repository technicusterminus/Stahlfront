"""Rebuild three game-ready haulers. blender -b -P tools/blender/make_trucks.py -- . [west|red|shadow|all]
Coordinates below are lateral, forward, height. Each wheel pivots at its own axle.
"""
import bpy
import bmesh
from math import sin, cos, pi, tau
from pathlib import Path
import sys

args = sys.argv[sys.argv.index("--")+1:]
ROOT = Path(args[0]) / "models" / "units"
RUBBER, BLACK, STEEL, EDGE = "272828", "333638", "656b68", "989e98"


class Shell:
    def __init__(self):
        self.vertices, self.colors, self.faces = [], [], []

    def loft(self, rings, color, smooth=False):
        n = len(rings[0])
        start = len(self.vertices)
        for j, ring in enumerate(rings):
            for i, (x,y,z) in enumerate(ring):
                self.vertices.append((x,-y,z))
                self.colors.append(color if isinstance(color,str) else color[j])
                if j:
                    a = start + j*n+i
                    b = start + j*n+(i+1)%n
                    self.faces.append(((a-n,b-n,b,a),smooth))
        end = len(self.vertices)
        self.faces.extend([(tuple(reversed(range(start,start+n))),False),
                           (tuple(range(end-n,end)),False)])

    def cabin(self, sections, color, x=0, steps=4):
        # Sections give height, half width, fore/aft limits, corner radius.
        rings = []
        for z,w,front,back,r in sections:
            ring = []
            for j,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
                for k in range(steps+1):
                    a = (j+k/steps)*pi/2
                    ring.append((x+sx*(w-r)+r*cos(a),(front if sy>0 else back)-sy*r+r*sin(a),z))
            rings.append(ring)
        self.loft(rings,color,True)

    def box(self,x,y,z,w,d,h,color):
        self.loft([[(x+i*w/2,y+j*d/2,z+k*h/2) for i,j in ((1,1),(-1,1),(-1,-1),(1,-1))]
                   for k in (-1,1)],color)

    def lathe(self, profile, color, y=0,z=0,n=24):
        self.loft([[(x,y+r*cos(i*tau/n),z+r*sin(i*tau/n)) for i in range(n)]
                   for x,r in profile], color,True)

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],[face for face,_ in self.faces])
        for face,(_,smooth) in zip(mesh.polygons,self.faces):
            face.use_smooth = smooth
        attr = mesh.color_attributes.new(name="Paint",type="BYTE_COLOR",domain="POINT")
        for dest,code in zip(attr.data,self.colors):
            dest.color_srgb = (*[v/255 for v in bytes.fromhex(code)],1)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(bpy.data.materials.new(name))
        return mesh


def wheel(r, half):
    s = Shell()
    s.lathe([(-half,.53*r),(-half,.81*r),(-half*.87,.94*r),(-half*.68,.975*r),
             (half*.68,.975*r),(half*.87,.94*r),(half,.81*r),(half,.53*r)],RUBBER)
    # Offset shoulders leave a narrow groove down the tread.
    for side in (-1,1):
        for i in range(24):
            a = (i+0.23*side)*tau/24
            s.loft([[(side*half*x,rad*r*cos(a+t+.065*x),rad*r*sin(a+t+.065*x))
                     for x,t in ((.02,-.093),(.78,-.093),(.78,.093),(.02,.093))]
                    for rad in (.94,1)],"353432")
    s.lathe([(half*.9,.59*r),(half+.016,.59*r),(half+.028,.515*r),(half+.012,.46*r),(half+.013,.29*r)],
            [BLACK,STEEL,EDGE,STEEL,BLACK])
    s.lathe([(half,.25*r),(half+.071,.225*r),(half+.083,.16*r)],BLACK)
    for i in range(8):
        a = i*tau/8
        s.lathe([(half+.021,.026),(half+.049,.022)],EDGE,.37*r*cos(a),.37*r*sin(a),6)
        a += pi/8
        s.lathe([(half+.017,.04),(half+.033,.033)],"161819",.444*r*cos(a),.444*r*sin(a),8)
    return s.build("FleetWheel")


def cargo(s,f):
    if f=="west":
        s.cabin([(1.06,1.00,.04,-3.18,.12),(1.18,1.07,.04,-3.22,.13),
                 (2.56,1.07,.04,-3.22,.13),(2.73,1.02,.02,-3.20,.16),
                 (2.82,.91,-.03,-3.17,.16)],["475569","778690","bac3c1","a1b1b6","84949c"])
        for side in (-1,1):
            for i in range(12):
                s.box(side*1.066,-.24-i*.244,2,.032,.06,1.22,"869699")
            s.box(side*1.071,-1.58,2.36,.044,2.94,.23,"355069")
        for i in range(10):
            s.box(0,-3.23,1.33+.133*i,1.77,.045,.106,"808e93")
    elif f=="red":
        s.box(0,-1.51,1.35,2.09,3.08,.43,"59563c")
        # Stretched canvas droops between bows, with diagonal tension wrinkles.
        rings = []
        for j in range(41):
            y = -.14-j*.067
            sag = sin(pi*j/10)**2
            ring = []
            for i in range(25):
                a = i*pi/24
                x = 1.035*pow(abs(cos(a)),.36)*(1 if cos(a)>0 else -1)
                z = 1.46+1.315*pow(abs(sin(a)),.49)
                wrinkle = .018*sin(17*x+12*y+z*13)*sag
                ring.append((x*(1-.054*sag+wrinkle),y,z-.083*sag+wrinkle))
            sring = ring + [(-.97,y,1.41),(.97,y,1.41)]
            rings.append(sring)
        s.loft(rings,"948564",True)
        for side in (-1,1):
            for i in range(3):
                s.box(side*1.06,-1.48,1.23+i*.119,.052,2.89,.098,"696045")
    else:
        s.box(0,-1.25,1.13,2.04,2.96,.21,"584434")
        for side in (-1,1):
            for i,color in enumerate(("825137","985e3b","65432e")):
                s.box(side*1.01,-1.25,1.29+i*.135,.08,2.95,.117,color)
            for j in range(4):
                s.box(side*1.057,.13-j*.92,1.43,.06,.074,.59,STEEL)
        for j in range(3):
            s.box(0,-2.71,1.3+j*.13,1.98,.081,.11,"865737")
        for i in range(3):
            s.cabin([(1.2,.75,-.02-i*.83,-.81-i*.83,.12),
                     (1.71,.8,-.02-i*.83,-.81-i*.83,.19),
                     (1.92+.09*(i%2),.65,-.1-i*.83,-.76-i*.83,.2)],"928466")
            s.box(0,-.46-i*.83,1.93+.09*(i%2),1.32,.076,.035,"443627")


def build(f):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    west, red = f=="west", f=="red"
    paint = dict(west="899da3",red="63634d",shadow="874e39")[f]
    s = Shell()
    nose = 2.53 if west else 3.57 if red else 2.86
    rear = -3.22 if west else -3.04 if red else -2.75
    front = 2.49 if west else 1.99 if red else 1.79
    sill = 1.59 if west else 1.88
    for side in (-1,1):
        s.box(.61*side,(nose+rear)/2,.78,.22,nose-rear,.37,BLACK)
        s.box(.89*side,-.07,.87,.32,.78,.31,STEEL)
        s.box(.81*side,rear,.91,.28,.08,.12,"9d392a")
    s.cabin([(.91,.76,front-.06,.1,.14),(1.08,.96,front+.02,.08,.18),
             (sill-.16,1,front+.03,.07,.18),(sill,.97,front,.07,.14)],
            [BLACK,paint,paint,paint])
    if not west:
        z = 1.925 if red else 1.761
        s.cabin([(1.02,.62,nose-.07,front-.25,.14),(1.21,.76,nose,front-.25,.17),
                 (z-.18,.74,nose,front-.25,.16),(z-.047,.61,nose-.08,front-.25,.14),
                 (z,.42,nose-.18,front-.25,.11)], [BLACK,paint,paint,paint,"79734e" if red else "af6438"])
    for side in (-1,1):
        if not west:
            s.box(side*.754,front+.36,1.51,.043,.55,.33,"434439")
            for j in range(5):
                s.box(side*.779,front+.15+j*.103,1.51,.028,.046,.253,paint)
            s.box(side*.74,(nose+front)/2,1.29,.052,nose-front-.16,.055,BLACK)
        else:
            s.box(side*.965,.367,1.43,.097,.32,.085,"375569")
        x = side*(.79 if west else .634)
        z = 1.34 if west else 1.53
        s.box(x,nose+.018,z,.34,.139,.227,BLACK)
        s.box(x,nose+.099,z,.229,.03,.143,"f4e5bd")
        s.box(x+side*.14,nose+.097,z,.052,.035,.129,"e18b37")
    cargo(s,f)
    hull = bpy.data.objects.new("Hull",s.build("FleetPaint"))
    bpy.context.scene.collection.objects.link(hull)
    r,half,x = (.48,.191,.97) if west else (.59,.228,1.046)
    mesh = wheel(r,half)
    mirror = mesh.copy()
    for v in mirror.vertices:
        v.co.x *= -1
        v.co.y *= -1
    mirror.update()
    for j,y in enumerate([1.5,-1,-2.1] if west else [2,-.55,-1.95] if red else [1.45,-1.55]):
        for side in (-1,1):
            obj = bpy.data.objects.new("Wheel%d%s"%(j,"L" if side<0 else "R"),mirror if side<0 else mesh)
            bpy.context.scene.collection.objects.link(obj)
            obj.location = (side*x,-y,r)
            obj.parent = hull
    bpy.ops.export_scene.gltf(filepath=str(ROOT/(f+"_truck.glb")),export_format="GLB",
        export_yup=True,export_vertex_color="ACTIVE",export_animations=False)


factions = ("west","red","shadow")
if len(args)>1 and args[1]!="all":
    if args[1] not in factions:
        raise ValueError(args[1])
    factions = (args[1],)
for faction in factions:
    build(faction)
