"""Soldaten für Stahlfront: anatomische Körperquerschnitte, Rig, Ausrüstung, Animationen.

Aufruf:
  blender -b -P tools/blender/make_soldier.py -- <projektordner> [fraktion] [variante]
  fraktion: west | red | shadow | all (Standard: all)
  variante: inf | inf_at | worker | hero | all (Standard: all)
Ergebnis: models/units/<fraktion>_<variante>.glb. Optional: --preview für Vorschaubilder.

Konventionen: vorne = Blender -Y, Z oben, Ursprung zwischen den Füßen.
Materialname "TeamUniform" wird im Spiel durch das Tarnmuster der Fraktion ersetzt.
Animationen: Idle, Walk, Crouch, LowWalk, Shoot, CoverShot (Infanterie), Die.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Euler

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
root_dir = argv[0] if argv else os.getcwd()
FACTIONS = ["west", "red", "shadow"] if len(argv) < 2 or argv[1] == "all" else [argv[1]]
VARIANTS = ["inf", "inf_at", "worker", "hero"] if len(argv) < 3 or argv[2] == "all" else [argv[2]]
SCALE = 1.3   # im Spiel etwas größer für Lesbarkeit aus der RTS-Kamera
FPS = 24

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS

def material(name, color, metal=0.0, rough=0.7, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*color, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m

def activate(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob

# ------------------------------------------------------------------ Körper
# Gelenkpunkte (x, y, z) und Skin-Radien
J = {
    "pelvis": ((0, 0, 0.95), 0.165), "spine": ((0, 0.01, 1.15), 0.14), "chest": ((0, 0.0, 1.36), 0.19),
    "neck": ((0, 0.0, 1.53), 0.06), "head": ((0, -0.01, 1.68), 0.12), "headtop": ((0, 0.0, 1.8), 0.08),
    "hip.L": ((0.1, 0, 0.9), 0.115), "knee.L": ((0.11, -0.01, 0.52), 0.085), "ankle.L": ((0.115, 0.02, 0.1), 0.065), "toe.L": ((0.115, -0.13, 0.04), 0.05),
    "hip.R": ((-0.1, 0, 0.9), 0.115), "knee.R": ((-0.11, -0.01, 0.52), 0.085), "ankle.R": ((-0.115, 0.02, 0.1), 0.065), "toe.R": ((-0.115, -0.13, 0.04), 0.05),
    "shoulder.L": ((0.21, 0.0, 1.44), 0.088), "elbow.L": ((0.3, -0.05, 1.18), 0.066), "wrist.L": ((0.24, -0.25, 1.06), 0.052), "hand.L": ((0.2, -0.32, 1.05), 0.05),
    "shoulder.R": ((-0.21, 0.0, 1.44), 0.088), "elbow.R": ((-0.26, 0.02, 1.16), 0.066), "wrist.R": ((-0.16, -0.12, 1.02), 0.052), "hand.R": ((-0.1, -0.18, 1.02), 0.05),
}
EDGES = [("pelvis", "spine"), ("spine", "chest"), ("chest", "neck"),
         ("pelvis", "hip.L"), ("hip.L", "knee.L"), ("knee.L", "ankle.L"), ("ankle.L", "toe.L"),
         ("pelvis", "hip.R"), ("hip.R", "knee.R"), ("knee.R", "ankle.R"), ("ankle.R", "toe.R"),
         ("chest", "shoulder.L"), ("shoulder.L", "elbow.L"), ("elbow.L", "wrist.L"), ("wrist.L", "hand.L"),
         ("chest", "shoulder.R"), ("shoulder.R", "elbow.R"), ("elbow.R", "wrist.R"), ("wrist.R", "hand.R")]

def build_body(mat_uniform, mat_boot, faction, field=False):
    """Loft through anatomical sections in rest pose, with explicit joint weights."""
    vertices, faces, bindings, slots = [], [], [], []
    ease = {"west": 0.97, "red": 1.025, "shadow": 0.99}[faction]

    def tube(rows, n=14, boot=False):
        start = len(vertices)
        centers = [Vector(row[0]) for row in rows]
        for i, (center, width, depth, weights, fold) in enumerate(rows):
            tangent = (centers[min(i+1,len(rows)-1)]-centers[max(0,i-1)]).normalized()
            across = Vector((1,0,0))
            front = tangent.cross(across).normalized()
            across = front.cross(tangent)
            for k in range(n):
                a = math.tau*k/n
                ripple = 1 + fold*(0.72*math.sin(3*a+i*1.4)+0.28*math.cos(5*a-i))
                p = centers[i] + ripple*(across*(width*math.cos(a)) + front*(depth*math.sin(a)))
                p += tangent*(fold*0.092*math.sin(a*2+i*0.6))
                # Mehr Stoff an der Außenseite der Gelenke, Zugfalten innen.
                if not boot and fold>.05:
                    p += front*(fold*.055*math.sin(a+i*1.8))
                    # Diagonal compression lines turn into the inner joint.
                    p += tangent*(.009*math.cos(a+.7*i)+.003*math.sin(3*a+i))
                    p += (p-centers[i])*(.047*math.cos(i*2.7+2*a))
                vertices.append(p)
                bindings.append(weights)
                if i:
                    j = start+i*n+k
                    nxt = start+i*n+(k+1)%n
                    faces.append((j-n, nxt-n, nxt, j))
                    slots.append(int(boot))
        faces.extend([tuple(reversed(range(start,start+n))), tuple(range(len(vertices)-n,len(vertices)))])
        slots.extend([int(boot)]*2)

    def mix(a,b,t):
        return {a:1-t,b:t}

    torso = []
    for z,y,w,d in [(0.825,0.01,0.129,0.090),(0.88,0.016,0.183,0.136),
                    (0.94,0.009,0.188,0.14),(1.00,0,0.162,0.132),(1.055,0,0.179,0.147),
                    (1.096,0.004,0.159,0.128),(1.13,0.003,0.172,0.142),
                    (1.22,0,0.186,0.148),(1.335,0,0.207,0.164),(1.41,0.003,0.227,0.139),
                    (1.455,0.013,0.215,0.118),(1.493,0.014,0.143,0.098),(1.545,0,0.073,0.069)]:
        weights = mix("root","spine",min(1,max(0,(z-0.883)/0.22))) if z<1.11 else mix("spine","chest",min(1,(z-1.11)/0.16))
        torso.append(((0,y,z),w*ease,d,weights,0.052 if 1.02<z<1.17 else 0.014))
    if field:
        # Unter der Weste zieht sich die Jacke zur Taille zusammen.
        tailored = []
        for center,w,d,weights,fold in torso:
            z = center[2]
            waist = math.exp(-((z-1.085)/.103)**2)
            shoulder = math.exp(-((z-1.39)/.094)**2)
            tailored.append((center,w*(1-.09*waist+.04*shoulder),d*(1-.09*waist),weights,fold))
        torso = tailored
    tube(torso,20)
    for sign,side in [(1,".L"),(-1,".R")]:
        leg = []
        for z,x,y,w,d in [(0.145,.115,.02,.064,.058),(.23,.115,.019,.074,.081),
                          (.31,.114,.024,.079,.082),(.39,.113,.019,.092,.097),
                          (.438,.111,.008,.084,.088),(.467,.11,0,.093,.092),
                          (.51,.11,-.012,.081,.091),(.55,.11,-.016,.089,.091),
                          (.584,.11,-.014,.101,.104),(.612,.11,-.012,.091,.092),
                          (.646,.11,-.011,.099,.106),(.708,.108,-.009,.106,.118),
                          (.793,.102,.003,.108,.124),(.875,.097,.008,.109,.122),(.94,.09,.008,.092,.09)]:
            weights = mix("shin"+side,"thigh"+side,min(1,max(0,(z-.445)/.146)))
            if z>.81:
                weights = mix("thigh"+side,"root",min(1,(z-.81)/.13))
            calf = math.exp(-((z-.373)/.085)**2)
            quad = math.exp(-((z-.73)/.105)**2)
            leg.append(((sign*(x+.005*quad),y+.009*calf-.006*quad,z),
                        w*ease*(.85+.07*quad+.06*calf),d*ease*(.86+.09*calf+.08*quad),
                        weights,.072 if .39<z<.67 else .023))
        if field:
            # Schräg verlaufende Zugfalten oberhalb des Knies, flachere
            # Kniekehle und ein breiterer Übergang vom Ansatz zum Oberschenkel.
            cut = []
            for center,w,d,weights,fold in leg:
                x,y,z = center
                hip = math.exp(-((z-.83)/.11)**2)
                knee = math.exp(-((z-.515)/.055)**2)
                if .54<z<.71 or .30<z<.46:
                    c = Vector(cut[-1][0]).lerp(Vector(center),.52)
                    cut.append((c,w*.96,d*.94,weights,.043))
                cut.append(((x,y-.006*knee,z),w*(1+.085*hip-.045*knee),d*(1+.055*hip-.068*knee),
                            weights,fold*.8))
            leg = cut
        tube(leg,18 if field else 14)
        tube([((sign*.115,y,z),w,d,mix("foot"+side,"shin"+side,t),0) for z,y,w,d,t in [
            (.034,-.039,.051,.121,0),(.055,-.034,.054,.12,0),(.083,-.028,.054,.105,.1),
            (.119,.0,.055,.063,.53),(.176,.016,.059,.061,1),(.224,.017,.063,.063,1)]],14,True)
        shoulder, elbow, wrist, hand = [Vector(J[key+side][0]) for key in ("shoulder","elbow","wrist","hand")]
        sleeve = []
        for t,r in [(-.16,.048),(0,.085),(.18,.093),(.37,.086),(.58,.082),(.74,.074),
                    (.81,.082),(.89,.068),(.96,.076),(1.05,.067),(1.16,.079),
                    (1.29,.076),(1.55,.069),(1.73,.058),(1.82,.063),(1.94,.054),(2,.043),(2.12,.031)]:
            p = shoulder.lerp(elbow,t) if t<=1 else (elbow.lerp(wrist,t-1) if t<=2 else wrist.lerp(hand,t-2))
            weights = mix("upperarm"+side,"forearm"+side,min(1,max(0,(t-.78)/.44)))
            if t<.2:
                weights = mix("chest","upperarm"+side,(t+.16)/.36)
            if t>1.9:
                weights = mix("forearm"+side,"hand"+side,(t-1.9)/.42)
            fullness = .095*math.exp(-((t-.38)/.26)**2)+.075*math.exp(-((t-1.32)/.22)**2)
            sleeve.append((p,r*ease*(.83+fullness),r*(.88+fullness),weights,.08 if .72<t<1.31 or t>1.7 else .025))
        if field:
            # Bewegungsreserve über dem Deltamuskel, enge Manschette.
            sleeve = [(p,w*factor,d*factor,weights,fold*.84)
                      for j,(p,w,d,weights,fold) in enumerate(sleeve)
                      for factor in [1+.055*math.exp(-((j-2.0)/2)**2)-.08*math.exp(-((j-14)/2.5)**2)]]
        tube(sleeve,16 if field else 12)

    mesh = bpy.data.meshes.new("Body")
    mesh.from_pydata(vertices,[],faces)
    mesh.materials.append(mat_uniform)
    mesh.materials.append(mat_boot)
    for poly,slot in zip(mesh.polygons,slots):
        poly.material_index = slot
        poly.use_smooth = True
    body = bpy.data.objects.new("Body",mesh)
    bpy.context.scene.collection.objects.link(body)
    groups = {name:body.vertex_groups.new(name=name) for name in sorted(PARENT.keys() | {"root"})}
    for index,weights in enumerate(bindings):
        for bone,weight in weights.items():
            if weight>0:
                groups[bone].add([index],weight,"REPLACE")
    return body

# ------------------------------------------------------------------ Rig
BONES = [
    ("root", "pelvis", None, (0, 0, 0.55)),
    ("spine", "pelvis", "spine", None), ("chest", "spine", "chest", None), ("neck", "chest", "neck", None), ("head", "neck", "headtop", None),
    ("thigh.L", "hip.L", "knee.L", None), ("shin.L", "knee.L", "ankle.L", None), ("foot.L", "ankle.L", "toe.L", None),
    ("thigh.R", "hip.R", "knee.R", None), ("shin.R", "knee.R", "ankle.R", None), ("foot.R", "ankle.R", "toe.R", None),
    ("upperarm.L", "shoulder.L", "elbow.L", None), ("forearm.L", "elbow.L", "wrist.L", None), ("hand.L", "wrist.L", "hand.L", None),
    ("upperarm.R", "shoulder.R", "elbow.R", None), ("forearm.R", "elbow.R", "wrist.R", None), ("hand.R", "wrist.R", "hand.R", None),
]
PARENT = {"spine": "root", "chest": "spine", "neck": "chest", "head": "neck", "thigh.L": "root", "shin.L": "thigh.L", "foot.L": "shin.L",
          "thigh.R": "root", "shin.R": "thigh.R", "foot.R": "shin.R", "upperarm.L": "chest", "forearm.L": "upperarm.L", "hand.L": "forearm.L",
          "upperarm.R": "chest", "forearm.R": "upperarm.R", "hand.R": "forearm.R"}

def build_rig():
    arm = bpy.data.armatures.new("Rig")
    ob = bpy.data.objects.new("Rig", arm)
    bpy.context.scene.collection.objects.link(ob)
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.edit_bones
    for name, a, b, tail in BONES:
        bone = eb.new(name)
        bone.head = Vector(J[a][0])
        bone.tail = Vector(J[b][0]) if b else Vector(J[a][0]) + Vector((0, 0.0, -0.3))
        if name == "root":
            bone.head = Vector((0, 0, 0.95))
            bone.tail = Vector((0, 0, 0.6))
    for c, p in PARENT.items():
        eb[c].parent = eb[p]
        eb[c].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob

def skin_to(rig, body):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE")

def attach(ob, rig, bone):
    """Objekt fest an einen Knochen hängen (bleibt in Weltlage)."""
    mw = ob.matrix_world.copy()
    ob.parent = rig
    ob.parent_type = "BONE"
    ob.parent_bone = bone
    ob.matrix_world = mw

# ------------------------------------------------------------------ Ausrüstung
def prim(kind, name, loc, scale, mat, rot=(0, 0, 0), **kw):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=kw.get("v", 12), location=loc)
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=16, ring_count=8, location=loc)
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = scale
    ob.rotation_euler = rot
    bpy.ops.object.transform_apply(scale=True, rotation=False)
    ob.data.materials.append(mat)
    if kw.get("bevel", 0) > 0:
        m = ob.modifiers.new("B", "BEVEL")
        m.width = kw["bevel"]
        m.segments = 2
        bpy.ops.object.modifier_apply(modifier="B")
    for p in ob.data.polygons:
        p.use_smooth = kind != "cube"
    return ob


def plate(name, outline, front_y, thickness, mat, bevel):
    """Geformte Platte vor dem Körper. Die Seiten folgen der Wölbung des Rumpfs."""
    front = [(x, front_y + abs(x) * 0.32, z) for x, z in outline]
    back = [(x, y + thickness, z) for x, y, z in front]
    count = len(front)
    faces = [tuple(range(count)), tuple(reversed(range(count, count * 2)))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((j, i, i + count, j + count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(front + back, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    mesh.materials.append(mat)
    activate(ob)
    edge = ob.modifiers.new("Rounded edges", "BEVEL")
    edge.width = bevel
    edge.segments = 2
    bpy.ops.object.modifier_apply(modifier=edge.name)
    return ob


def join_gear(rig, parts):
    """Starre Teile eines Knochens gemeinsam exportieren und dessen Bewegung beibehalten."""
    by_bone = {}
    for ob, bone in parts:
        by_bone.setdefault(bone, []).append(ob)
    for bone, objects in by_bone.items():
        if bone == "head":
            for part in objects:
                if not part.data.color_attributes:
                    pigmented(part.data, [(1,1,1)]*len(part.data.vertices))
        activate(objects[0])
        for ob in objects[1:]:
            ob.select_set(True)
        if len(objects) > 1:
            bpy.ops.object.join()
        merged = bpy.context.active_object
        merged.name = "Equipment_" + bone
        attach(merged, rig, bone)


def loft(name, mat, rows, sample, count=16):
    """Closed, smooth sections. Each sample follows the positive section normal."""
    verts, faces = [], []
    for row in rows:
        k = len(verts)
        for i in range(count):
            a = math.tau*i/count
            verts.append(sample(row,math.cos(a),math.sin(a)))
            if k:
                j = (i+1)%count
                faces.append((k-count+i,k-count+j,k+j,k+i))
    faces += [tuple(reversed(range(count))),tuple(range(k,k+count))]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    ob = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    return ob


def hand_parts(side, M, objs, variant):
    """One continuous glove from wrist to metacarpals. Fingers curl around their own axes."""
    bone = "hand."+side
    wr = Vector(J["wrist."+side][0])
    d = (Vector(J[bone][0])-wr).normalized()
    x = Vector((0,0,1)).cross(d).normalized()
    up = d.cross(x)
    sign = 1 if side=="R" else -1
    if variant in ("inf","inf_at"):
        d = Vector((-.97,-.23,.08) if side=="L" else (.58,-.81,.075)).normalized()
        normal = Vector((.08,-.12,-1) if side=="L" else (-1,-.25,.1))
        x = normal.cross(d).normalized()
        up = d.cross(x)
    def palm(row,c,s):
        t,w,h = row
        return wr+d*t+x*w*c+up*(h*s-.09*t)
    objs.append((loft("Palm",M["glove"],[
        (-.023,.033,.031),(.014,.042,.034),(.045,.039,.024),
        (.082,.048,.024),(.099,.046,.021),(.109,.039,.012)],palm),bone))
    objs.append((loft("Wristband",M["gear"],[
        (-.024,.043,.041),(-.019,.053,.05),(.012,.052,.048),(.019,.043,.04)],palm),bone))

    def digit(start,forward,width,scale,curl):
        # Each ring follows the bend, including the fingertip.
        sections = [(0,0,1,0)]
        t = h = 0
        for length,angle,radius in [(.012,.15,1.04),(.017,.38,.86),(.004,.67,.96),
                                    (.016,1.0,.84),(.004,1.28,.89),(.014,1.58,.75),(.005,1.76,.43)]:
            a = angle*curl
            t += length*scale*math.cos(a)
            h -= length*scale*math.sin(a)
            sections.append((t,h,radius,a))
        def ring(row,c,s):
            t,h,r,a = row
            return start+forward*t+up*h+.011*scale*r*(width*c+(up*math.cos(a)+forward*math.sin(a))*s)
        objs.append((loft("Digit",M["glove"],sections,ring,9),bone))

    for i,scale in enumerate((1.0,1.07,.99,.83)):
        offset = (1.5-i)*.022*sign
        base = wr+d*(.096-.003*abs(i-1))+x*offset-up*.009
        curl = (1.17 if variant in ("inf","inf_at") else .72)+i*.11
        digit(base,d,x,scale,.55 if side=="R" and i==0 and variant in ("inf","inf_at") else curl)
        objs.append((prim("sphere","Knuckle",base+up*.019-d*.009,
                          (.019,.028,.012),M["boot"],rot=d.to_track_quat("Y","Z").to_euler()),bone))
    digit(wr+d*.046+x*sign*.032-up*.004,d*.8+x*sign*.6,x*.8-d*sign*.6,1.15,.86)


def headgear(objs, faction, M, worker=False):
    wrapped = faction=="shadow"
    radius = .129 if faction=="west" else .136
    def section(row,c,s):
        z,r = row
        fall = max(0,(1.855-z)*9)
        drop = (.014*c+.005*math.sin(4*c+2*s)) if wrapped else .021*s+.006*s*s
        if wrapped:
            r += .012*math.sin(12*c+4*s+z*45)
        return (radius*r*c,.009+.153*r*s,z-drop*fall)
    cover = M["cloth" if wrapped else ("hard" if worker else "armor")]
    rows = [(1.727,.92),(1.742,1),(1.778,.99),(1.811,.91),(1.839,.73),
            (1.858,.48),(1.867,.24),(1.869,.065)]
    objs.append((loft("Crown",cover,rows,section,36),"head"))
    if wrapped:
        for i in range(3):
            z = 1.725+i*.024
            def pleat(row,c,s):
                a,b,h = section(row,c,s)
                return a,b,h+.011*math.sin(3*c+2*s+i*1.4)
            objs.append((loft("Fold",M["scarf" if i==0 else "cloth"],
                         [(z,.97),(z+.007,1.04),(z+.017,1.06),(z+.034,.99)],pleat,36),"head"))
    else:
        objs.append((loft("Binding",M["gear"],[(1.726,.93),(1.727,1.02),(1.733,1.035),
                     (1.743,1.025),(1.746,.99)],section,36),"head"))
        objs.append((loft("Band",M["mark"],[(1.75,.99),(1.753,1.007),
                     (1.764,1.005),(1.766,.99)],section,36),"head"))


def boot_parts(side, M, objs):
    """Stiefel: Sohle, Absatz, Kappe, Schaft mit Zunge, Schnürung und Hosensaum."""
    x = J["ankle." + side][0][0]
    fb, sb = "foot." + side, "shin." + side
    objs.append((prim("cube", "Sole", (x, -0.045, 0.017), (0.112, 0.285, 0.034), M["sole"], bevel=0.008), fb))
    objs.append((prim("cube", "Heel", (x, 0.07, 0.036), (0.098, 0.085, 0.05), M["sole"], bevel=0.01), fb))
    objs.append((prim("sphere", "Upper", (x, -0.04, 0.07), (0.115, 0.255, 0.115), M["boot"]), fb))
    objs.append((prim("sphere", "ToeCap", (x, -0.145, 0.05), (0.105, 0.11, 0.075), M["boot"]), fb))
    objs.append((prim("cube", "ToeBumper", (x, -0.178, 0.025), (0.1, 0.03, 0.04), M["sole"], bevel=0.01), fb))
    objs.append((prim("cyl", "Shaft", (x, 0.025, 0.17), (0.125, 0.12, 0.2), M["boot"], v=14), sb))
    objs.append((prim("cube", "Tongue", (x, -0.045, 0.17), (0.06, 0.02, 0.15), M["boot"], bevel=0.006), sb))
    for k in range(5):
        z = 0.1 + k * 0.034
        objs.append((prim("cube", "Lace", (x, -0.056, z), (0.075, 0.012, 0.01), M["lace"], bevel=0.002), sb))
        for dx in (-0.034, 0.034):
            objs.append((prim("cyl", "Eyelet", (x + dx, -0.056, z), (0.012, 0.012, 0.012), M["metal"], rot=(math.pi / 2, 0, 0), v=6), sb))
    objs.append((prim("cyl", "Hem", (x, 0.022, 0.25), (0.15, 0.145, 0.07), M["team"], v=14), sb))
    objs.append((prim("cyl", "BootTop", (x, 0.025, 0.268), (0.13, 0.125, 0.02), M["sole"], v=14), sb))


HEAD_C = Vector((0.0, -0.004, 1.69))
HEAD_A = Vector((0.1, 0.118, 0.132))

def _G(x, z, x0, z0, sx, sz):
    return math.exp(-((x - x0) / sx) ** 2 - ((z - z0) / sz) ** 2)

# Proportionen in Metern im lokalen Kopfraum. Die Schalen für Haar und
# Kopfbedeckung benutzen dieselbe Stirn und denselben Kiefer wie die Haut.
PORTRAITS = { # Kieferbreite, Nasenrücken, Augenabstand, Lidneigung, Mundbreite
    "west":   (0.24, 0.85, 0.034, 0.0017, 0.028),
    "red":    (0.03, 1.10, 0.036, -0.0003, 0.031),
    "shadow": (0.17, 0.99, 0.034, 0.0012, 0.029),
}
profile = PORTRAITS["west"]

# Querschnitte in Millimetern ab Kinn. Halbe Breite, Vorder- und Hinterkante.
# Das Kinn liegt vor dem Hals, der Kieferwinkel unterhalb des Ohrs.
SECTIONS = (
    (0, 0, -81, -81), (6, 22, -100, -49), (15, 37, -108, -21),
    (29, 52, -111, 27), (45, 63, -107, 62), (66, 71, -113, 87),
    (86, 76, -116, 103), (108, 82, -117, 111), (126, 84, -118, 115),
    (141, 82, -116, 117), (157, 82, -119, 116), (181, 83, -115, 108),
    (206, 79, -102, 94), (234, 65, -79, 73), (254, 42, -48, 42),
    (264, 0, -4, -4))

def section(z):
    h = min(264,max(0,(z-1.558)*1000))
    i = next(i for i in range(len(SECTIONS)-1) if h<=SECTIONS[i+1][0])
    a,b,c,d = (SECTIONS[j] for j in (max(0,i-1),i,i+1,min(i+2,len(SECTIONS)-1)))
    span = c[0]-b[0]
    t = (h-b[0])/span
    def curve(k):
        m = span*(c[k]-a[k])/(c[0]-a[0])
        n = span*(d[k]-b[k])/(d[0]-b[0])
        return (b[k]*(1-t)**2*(1+2*t)+c[k]*t*t*(3-2*t)+t*(1-t)*(m*(1-t)-n*t))*0.001
    width,front,back = map(curve,(1,2,3))
    jawline = _G(h,0,40,0,42,1)
    width *= 1+(0.185-profile[0])*jawline+0.035*(profile[1]-0.9)
    width += 0.004*_G(h,0,86,0,36,1)*min(1,h/20)
    front -= (profile[1]-0.95)*0.035*jawline
    return width,front,back

def facial_relief(x,z):
    # Weiche Übergänge von Schläfe und Jochbein zur Augenhöhle.
    a = abs(x)
    red = profile==PORTRAITS["red"]
    d = -0.008*_G(a,z,profile[2],1.698,0.024,0.013)
    d += (0.007 if red else 0.004)*_G(a,z,0.033,1.715,0.032,0.011)
    d += (0.008 if red else 0.006)*_G(a,z,0.051,1.675,0.027,0.026)
    d += (0.001 if red else 0.004)*_G(a,z,0.049,1.648,0.024,0.023)
    d -= 0.004*_G(a,z,0.072,1.708,0.012,0.023)
    # Nasenwurzel, Rücken, Flügel und Übergang zum Philtrum.
    d += profile[1]*(0.015*_G(x,z,0,1.683,0.009,0.032)+
                     0.016*_G(x,z,0,1.663,0.011,0.010))
    d += 0.010*_G(a,z,0.013,1.659,0.006,0.006)
    d += 0.005*_G(x,z,0,1.654,0.004,0.006)
    d -= 0.003*_G(a,z,0.009,1.656,0.004,0.003)
    d += 0.005*_G(x,z,0,1.637,0.029,0.018)
    d += 0.002*_G(a,z,0.004,1.644,0.003,0.007)
    d -= 0.002*_G(a,z,0.019+0.51*(1.655-z),1.642,0.004,0.014)
    d -= 0.003*_G(x,z,0,1.617,0.018,0.005)
    d += 0.002*_G(x,z,0,1.593,0.026,0.014)
    return d

def facial_depth(x,z,ring=None):
    width,front,back = ring or section(z)
    c = math.sqrt(max(0,1-(x/max(1e-7,width))**2))
    return (front+back)*0.5+(front-back)*0.5*c**0.88-facial_relief(x,z)*min(1,3*c)

def sculpt(v):
    z = HEAD_C.z+HEAD_A.z*v.z
    ring = section(z)
    width,front,back = ring
    angle = math.atan2(v.x,-v.y)
    x = width*math.sin(angle)
    y = facial_depth(x,z,ring) if v.y<0 else (front+back-(back-front)*math.cos(angle))*0.5
    # Die Kinnhöhe läuft vor der Mundlinie aus. Die Ansatzpunkte der Lippen bleiben fest.
    chin = max(0,min(1,(1.620-z)/0.062))
    raise_by = 0.008 if profile==PORTRAITS["red"] else 0.016
    z += raise_by*chin*chin*(3-2*chin)
    return Vector((x/HEAD_A.x,(y-HEAD_C.y)/HEAD_A.y,(z-HEAD_C.z)/HEAD_A.z))

def pigmented(mesh, colors):
    attr = mesh.color_attributes.new(name="Complexion", type="BYTE_COLOR", domain="POINT")
    for v, color in zip(attr.data, colors):
        v.color = (*color, 1.0)

def complexion(p, beard, portrait=False):
    x, z = abs(p.x), p.z
    socket = _G(x,z,0.038,1.703,0.031,0.019)
    flush = _G(x,z,0.054,1.672,0.035,0.022) + _G(x,z,0,1.659,0.021,0.016)
    shadow = 0.5*socket + 0.29*_G(x,z,0,1.653,0.023,0.006)
    if beard:
        edge = 1.597 + 0.073*(x/0.084)**1.6 + 0.003*math.sin(370*x)
        stubble = min(1,max(0,(edge-z)*72)) * min(1,max(0,(1.697-z)*48))
        stubble = max(stubble,0.68*_G(x,z,0.016,1.641,0.021,0.006))
        shadow += stubble*(0.64+0.09*math.sin(1300*x+940*z))
    if portrait:
        # Sommersprossen, Lidfalte, Nasenflügel und Schatten unter der Unterlippe.
        grain = (math.sin(p.x*15771+z*9534)*4358.13)%1
        shadow += 0.14*_G(x,z,0.037,1.689,0.024,0.004)
        shadow += 0.22*_G(x,z,0.0,1.62,0.024,0.004)
        shadow += 0.20*_G(x,z,0.014,1.659,0.005,0.008)
        shadow += 0.13*_G(x,z,0.017+(1.657-z)*0.55,1.646,0.004,0.015)
        shadow += 0.025+0.025*grain
    shade = max(0.08,1-shadow)
    return (shade,shade*(1-0.23*flush),shade*(1-0.17*flush))

def patch(name, mat, nu, nv, sample, reverse=False, portrait=False):
    # Stetige Bänder statt einzelner Kugeln für Lid, Augenfläche und Lippen.
    points, faces, colors = [], [], []
    for j in range(nv+1):
        for i in range(nu+1):
            x,z,lift,col = sample(i/nu,j/nv)
            points.append((x,facial_depth(x,z)-lift,z))
            colors.append(col)
            if i and j:
                k = len(points)-1
                face = (k-nu-2,k-nu-1,k,k-1)
                faces.append(face[::-1] if reverse else face)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points,[],faces)
    mesh.materials.append(mat)
    pigmented(mesh,colors)
    for face in mesh.polygons:
        face.use_smooth = True
    ob = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    return ob

def portrait_skin(faction, base, field=False):
    """Abgestimmte Farb- und Tangentennormalkarten für die Kopfabwicklung."""
    import numpy as np
    rng = np.random.default_rng({"red":13,"west":38,"shadow":76}[faction])
    rows,cols = (384,512) if field else (768,1024)
    z = 1.54+0.30*(np.arange(rows)[:,None]+0.5)/rows
    phi = math.tau*((np.arange(cols)[None,:]+0.5)/cols-0.5)
    x = np.sin(phi)*np.array([section(v)[0] for v in z[:,0]])[:,None]
    a = np.abs(x)
    front = np.clip(2.5*np.cos(phi),0,1)
    shape = x.shape
    def spot(cx,cz,sx,sz):
        return np.exp(-((a-cx)/sx)**2-((z-cz)/sz)**2)*front
    def noise(radius):
        # Frequenzbänder für größere Farbzonen, kleine Gefäße und Hautrelief.
        field = rng.standard_normal(shape)
        for step in range(radius):
            stride = 1<<step
            for axis in (0,1):
                field = (2*field+np.roll(field,stride,axis)+np.roll(field,-stride,axis))/4
        return field/field.std()
    cheek = spot(0.044,1.671,0.031,0.015)
    nose = spot(0.0,1.662,0.019,0.012)
    socket = spot(profile[2],1.697,0.024,0.014)
    blush = 0.68*cheek+0.6*nose+0.34*spot(0,1.591,0.033,0.016)
    speckle = noise(0)
    grain = noise(2)
    blood = noise(4)
    pigment = 1+0.021*speckle+0.018*grain+0.019*blood
    dots = rng.random(shape)
    freckles = (dots>0.991)*(cheek+0.4*nose)
    pigment -= (0.3*freckles+0.14*np.roll(freckles,1,axis=1)+0.14*np.roll(freckles,1,axis=0))
    pores = np.maximum(0,-speckle-1.0)*(1+0.55*nose+0.3*cheek)
    height = 0.009*grain-0.026*pores
    if faction=="red":
        line = 1.601+0.078*(a/0.084)**1.6+0.001*blood
        chin = np.clip((line-z)*95,0,1)*np.clip((1.7-z)*54,0,1)
        beard = np.maximum(chin,spot(0.014,1.641,0.016,0.005))*np.clip(1.8-np.abs(phi),0,1)
        stubble = ((dots>0.77)*0.46+0.32*np.roll(dots>0.77,1,axis=0))*beard
        pigment -= stubble
        height += 0.071*stubble
    # Kleine Höhen in mm. Falten laufen am Lid, Mundwinkel und seitlich am Auge aus.
    crease = spot(0.019+0.52*(1.656-z),1.644,0.0018,0.015)
    crease += spot(profile[2],1.685+0.004*((a-profile[2])/0.019)**2,0.016,0.0012)
    for slope in (-0.4,0.08,0.41):
        crease += 0.58*spot(0.058,1.697+slope*(a-0.050),0.008,0.00085)
    for level in (1.728,1.734):
        crease += 0.42*spot(0.012,level+0.002*np.sin(a*83)+0.0004*grain,0.036,0.00085)
    strength = {"red":1.0,"west":0.42,"shadow":0.62}[faction]
    height -= 0.18*strength*crease
    pigment -= 0.14*strength*crease+0.05*pores
    pigment *= 1-0.21*socket-0.12*spot(0.015,1.655,0.008,0.006)
    rgba = np.ones((*shape,4),dtype=np.float32)
    color = base.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
    rgba[:,:,:3] = pigment[:,:,None]*(.91 if field else np.array(color[:3]))
    rgba[:,:,0] *= 1+0.043*blush+0.017*blood
    rgba[:,:,1] *= 1-0.12*blush-0.045*socket
    rgba[:,:,2] *= 1-0.055*blush+0.057*socket
    image = bpy.data.images.new("Complexion_"+faction,cols,rows)
    # Lineare Materialfarben für die 8-Bit-sRGB-Textur kodieren.
    rgb = np.clip(rgba[:,:,:3],0,1)
    rgba[:,:,:3] = np.where(rgb<=0.0031308,12.92*rgb,1.055*rgb**(1/2.4)-0.055)
    image.pixels.foreach_set(rgba.ravel())
    image.pack()
    mat = base.copy()
    mat.name = "FieldSkin" if field else "PortraitSkin"
    nodes = mat.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    links = mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    links.new(tex.outputs["Color"],bsdf.inputs["Base Color"])
    dy,dx = np.gradient(height,300/rows,math.tau*85/cols)
    vectors = np.stack((-dx,-dy,np.ones(shape)),axis=-1)
    vectors /= np.linalg.norm(vectors,axis=-1,keepdims=True)
    rgba[:,:,:3] = vectors*0.5+0.5
    detail = bpy.data.images.new("SkinNormal_"+faction,cols,rows,is_data=True)
    detail.colorspace_settings.name = "Non-Color"
    detail.pixels.foreach_set(rgba.ravel())
    detail.pack()
    relief = nodes.new("ShaderNodeTexImage")
    relief.image = detail
    normal = nodes.new("ShaderNodeNormalMap")
    normal.uv_map = "PortraitUV"
    links.new(relief.outputs["Color"],normal.inputs["Color"])
    links.new(normal.outputs["Normal"],bsdf.inputs["Normal"])
    return mat

def auricle(side,skin):
    """Ohrmuschel von der Concha über die innere Falte bis zum Helixrand."""
    points,faces,colors = [],[],[]
    rings = [(0.025,0.083,0.46),(0.27,0.085,0.52),(0.42,0.091,0.79),
             (0.53,0.096,0.91),(0.67,0.093,0.63),(0.76,0.094,0.71),
             (0.87,0.099,0.94),(0.96,0.097,0.88),(1,0.088,0.78),
             (0.91,0.075,0.51),(0.25,0.071,0.48)]
    count = 40
    for j,(radius,width,shade) in enumerate(rings):
        for i in range(count):
            theta = math.tau*i/count
            v = radius*math.sin(theta)
            u = radius*math.cos(theta)*(0.92+0.22*v)
            outer = width+u*0.006+v*0.003
            points.append((side*outer,0.005+u*0.019+v*0.006,1.679+v*0.033))
            colors.append((shade,0.84*shade,0.77*shade))
            if j:
                a = (j-1)*count+i
                b = (j-1)*count+(i+1)%count
                quad = (a,a+count,b+count,b)
                faces.append(quad if side>0 else quad[::-1])
    faces.append(tuple(range(count)) if side>0 else tuple(reversed(range(count))))
    mesh = bpy.data.meshes.new("Ear")
    mesh.from_pydata(points,[],faces)
    mesh.materials.append(skin)
    pigmented(mesh,colors)
    for p in mesh.polygons:
        p.use_smooth = True
    ear = bpy.data.objects.new("Ear",mesh)
    bpy.context.collection.objects.link(ear)
    return ear

def globe_front(x,z):
    # Vorderkante der Sklera. Der innere Augenwinkel liegt vor dem äußeren.
    radius = 0.017
    dx = abs(x)-(profile[2]-0.004)
    return -0.0915-math.sqrt(max(0,radius**2-dx*dx-(z-1.698)**2))

def eye_globe(sign,mat):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm,u_segments=48,v_segments=32,radius=0.017)
    for vertex in bm.verts:
        vertex.co += Vector((sign*(profile[2]-0.004),-0.0915,1.698))
    mesh = bpy.data.meshes.new("Globe")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    for poly in mesh.polygons:
        poly.use_smooth = True
    pigmented(mesh,[(1,1,1)]*len(mesh.vertices))
    ob = bpy.data.objects.new("Globe",mesh)
    bpy.context.collection.objects.link(ob)
    return ob

def expressive_head(rig, faction, M):
    """Gemeinsame lokale Formziele für Haut, Lidkanten, Lippen und Zähne."""
    face = make_head("Head", 1, portrait_skin(faction,M["skin"]), None, portrait=True)
    parts = [(face,"head")]
    features(parts,M,faction,True)
    _, _, spacing, tilt, width = profile
    # Helle Schneidekante im oberen Drittel der Mundöffnung.
    oral = material("Oral", (0.77,0.63,0.53), rough=0.58)
    def cavity(u,v):
        t = 2*u-1
        arch = (1-t*t)**0.85
        z = seam(t,faction)+0.00032*(2*v-1)*arch
        shade = 0.012+0.12*max(0,0.41-v)
        if 0.74 < v < 0.95:
            shade += 0.59*arch**2*(0.84+0.15*math.cos(25*t))
        return width*t,z,0.0018+0.0006*arch,(shade,shade*0.87,shade*0.83)
    parts.append((patch("Oral",oral,40,12,cavity,portrait=True),"head"))
    for ob,_ in parts:
        kind = ob.name.split(".")[0]
        ob.shape_key_add(name="Basis")
        keys = [ob.shape_key_add(name=k) for k in ("Speak","Round","Smile","Frown","Raise","Blink")]
        for i,vert in enumerate(ob.data.vertices):
            x,y,z = vert.co
            a = abs(x)
            if y > -0.015 or kind=="Globe":
                continue
            t = min(1,a/width)
            arch = (1-t*t)**0.85
            local = _G(a,z,0,1.63,width*1.2,0.016)
            corner = _G(a,z,width,1.632,0.019,0.017)
            lower = max(0,min(1,(1.646-z)/0.047))
            dz = -0.009*lower*max(0,min(1,-y/0.063))
            if kind in ("Lips","Oral"):
                v = (i//41)/12
                if kind=="Lips":
                    v = 0 if z<seam(t,faction) else 1
                dz = arch**0.82*(-0.011+0.013*v)
                local = 1
            elif kind=="Head":
                dz -= 0.004*local*lower
            else:
                dz = 0
            keys[0].data[i].co += Vector((0,-dz*0.12,dz))
            keys[1].data[i].co += Vector((-x*0.26*local,-0.005*local,0))
            cheek = _G(a,z,0.048,1.67,0.032,0.02)
            keys[2].data[i].co += Vector((x*0.10*corner,0,0.003*corner+0.0014*cheek))
            brow = _G(a,z,0.034,1.718,0.03,0.012)
            if kind=="Brow":
                brow = 1
            keys[3].data[i].co += Vector((0,0,-0.005*corner-0.006*brow*(1-a/0.053)))
            keys[4].data[i].co.z += 0.007*brow*(1 if x>0 else 0.75)
            if kind in ("Lid","Lash"):
                u = (a-spacing)/0.016
                mid = 1.697+tilt*u
                target = mid-0.002*max(0,1-u*u)
                weight = 1
                if kind=="Lid":
                    weight = 1-(i//21)/5
                keys[5].data[i].co.z += (target-z)*weight*(0.86 if kind=="Lash" else 0.985)
                keys[5].data[i].co.y -= weight*0.0016
    activate(face)
    for ob,_ in parts[1:]:
        ob.select_set(True)
    bpy.ops.object.join()
    face.name = "Portrait"
    unwrap_skin(face)
    attach(face,rig,"head")

def unwrap_skin(face):
    uv = face.data.uv_layers.new(name="PortraitUV")
    # Abwicklung nach Winkel statt Frontalprojektion. Die Naht liegt am Hinterkopf.
    coords = []
    for vertex in face.data.vertices:
        x,y,z = vertex.co
        w,front,back = section(z)
        phi = math.asin(max(-1,min(1,x/max(w,1e-7))))
        if y > (front+back)*0.5:
            phi = math.copysign(math.pi,phi)-phi
        coords.append((0.5+phi/math.tau,(z-1.54)/0.30))
    for poly in face.data.polygons:
        corners = [coords[i] for i in poly.vertices]
        wraps = max(u for u,v in corners)-min(u for u,v in corners)>0.5
        for loop,(u,v) in zip(poly.loop_indices,corners):
            uv.data[loop].uv = (u+1 if wraps and u<0.5 else u,v)

def seam(t,faction):
    return 1.63 + (0.0028 if faction=="red" else 0.0012)*t*t - 0.0005*math.cos(2*math.pi*t)

def features(parts, M, faction, portrait=False):
    _, _, spacing, tilt, mouth = profile
    white = (1,1,1)
    def add(*args):
        parts.append((patch(*args,portrait=portrait),"head"))
    for sign in [-1,1]:
        def orbit(u):
            t = 2*u-1
            arch = max(0.01,1-t*t)**0.8
            mid = 1.697 + tilt*t
            if portrait:
                mid += 0.0012*arch*(0.6-t)
            height = 0.73 if faction=="red" else (0.8 if faction=="west" else 0.91)
            if portrait:
                height *= 1.14
            return sign*(spacing+0.016*t),mid-0.005*arch*height,mid+0.006*arch*height,arch
        def eye(u,v):
            x,lo,hi,arch = orbit(u)
            z = lo+(hi-lo)*v
            dx, dz = x-sign*spacing,z-1.698
            radius = math.hypot(dx,dz)
            c = (0.36,0.33,0.29)
            if radius<0.0059:
                c = (0.13,0.06,0.028) if faction!="red" else (0.067,0.115,0.122)
                if radius<0.0029 or radius>0.0049:
                    c = (0.009,0.007,0.006)
                if math.hypot(dx+0.002,dz-0.002)<0.0011:
                    c = white
            return x,z,0.0013+arch*(0.003+0.001*math.sin(v*math.pi)),tuple(q*(1-0.65*v**2) for q in c)
        if portrait:
            parts.append((eye_globe(sign,M["eyew"]),"head"))
        else:
            M["eyew"].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .56
            add("Eye",M["eyew"],32,12,eye,sign<0)
        for upper in [False,True]:
            def lid(u,v):
                x,lo,hi,arch = orbit(u)
                z = hi+(0.006 if portrait else 0.0065)*v*arch if upper else lo-(0.004 if portrait else 0.0045)*v*arch
                lift = (0.0016+0.003*arch)*(1-v)+0.0008*arch*math.sin(math.pi*v)
                if portrait:
                    boundary = hi if upper else lo
                    rim = max(0.0006,facial_depth(x,boundary)-globe_front(x,boundary)+0.00045)
                    lift = rim*(1-v)**1.35+0.0011*arch*math.sin(math.pi*v)
                value = 0.58+0.39*v-0.18*math.exp(-((v-0.74)/0.15)**2)
                return x,z,lift,(value,value*0.86,value*0.82)
            add("Lid",M["skin"],20,5,lid,(sign<0)==upper)
        def lash(u,v):
            x,lo,hi,arch = orbit(u)
            lift = max(0.001,facial_depth(x,hi)-globe_front(x,hi)+0.001) if portrait else 0.0021+arch*0.003
            return x,hi+(v-0.56)*0.0015*arch,lift,white
        add("Lash",M["pupil"],22,1,lash,sign<0)
        def brow(u,v):
            x = sign*(0.014+0.048*u)
            z = 1.715 + (0.004 if faction=="red" else 0.006)*math.sin(3.35*u)+tilt*u
            z += (v-0.5)*(0.008 if faction=="red" else 0.005)*(1-u**3)*(0.4+0.6*min(1,7*u))
            if portrait:
                z += 0.00021*math.sin(137*u+v*4)
                return x,z,0.0012,(1,0.86,0.74) if math.sin(135*u+v*4)>0 else (0.43,0.39,0.36)
            return x,z,0.0012+0.0004*math.sin(v*math.pi),white
        add("Brow",M["brow"],72 if portrait else 20,4 if portrait else 3,brow,sign<0)
        def nostril(u,v):
            return sign*(0.005+0.009*u),1.655+0.002*u+0.0033*(v-0.5)*math.sin(math.pi*u),0.0014,white
        add("Nostril",M["brow"],10,2,nostril,sign<0)
    def lips(u,v):
        t = u*2-1
        arch = (1-t*t)**0.85
        mid = 1.63 + (0.0004 if faction=="red" else 0.0017)*t*t - 0.0005*math.cos(2*math.pi*t)
        high = 0.0045+0.0019*math.exp(-((abs(t)-0.25)/0.19)**2)
        z = mid+arch*(v-0.5)*2*(high if v>0.5 else 0.006)*(0.76 if faction=="red" else 1)
        volume = 0.001 + arch*(0.0012+0.0014*abs(math.sin(v*math.tau)))
        value = (0.94 if v<0.5 else 0.75)*(1-0.70*math.exp(-((v-0.5)/0.068)**2))
        if portrait:
            z += seam(t,faction)-mid+(-1 if v<0.5 else 1)*arch*0.00018
            volume += 0.0006
        return t*mouth,z,volume,(value,value,value)
    if portrait:
        add("Lips",M["lip"],40,6,lambda u,v: lips(u,0.499*v))
        add("Lips",M["lip"],40,6,lambda u,v: lips(u,0.501+0.499*v))
    else:
        add("Lips",M["lip"],32,12,lips)

def make_head(name, scale, mat_skin, mat_lip, keep=None, smooth=0, portrait=False):
    """Kopfnetz. keep(nx,ny,nz) wählt Flächen (für Haar-/Bartschalen); ohne keep: ganzer Kopf mit Lippenmaterial."""
    bm = bmesh.new()
    # Kopf feiner, Schalen (Haar, Bart, Lippen) gröber: sie werden anschließend noch geglättet
    segments = (144,96) if portrait else ((80,54) if keep is None else (40,26))
    bmesh.ops.create_uvsphere(bm, u_segments=segments[0], v_segments=segments[1], radius=1.0)
    for v in bm.verts:
        v.co = sculpt(v.co)
        if portrait and v.co.y<0:
            # Augenhöhle hinter der Sklera, mit weichem Übergang an den Augenwinkeln.
            x,z = abs(v.co.x)*HEAD_A.x, HEAD_C.z+v.co.z*HEAD_A.z
            v.co.y += 0.009*_G(x,z,profile[2]-0.006,1.698,0.013,0.005)/HEAD_A.y
    if keep is not None:
        dele = []
        for f in bm.faces:
            c = f.calc_center_median()
            if not keep(c.x, c.y, c.z):
                dele.append(f)
        bmesh.ops.delete(bm, geom=dele, context="FACES")
    for v in bm.verts:
        v.co = Vector((v.co.x * HEAD_A.x * scale, v.co.y * HEAD_A.y * scale, v.co.z * HEAD_A.z * scale)) + HEAD_C
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat_skin)
    if name == "Head":
        pigmented(me,[complexion(v.co,profile==PORTRAITS["red"],True) for v in me.vertices])
    for p in me.polygons:
        p.use_smooth = True
    if smooth > 0:
        # Schalen (Haar, Bart, Lippen) weich runden, damit die Ränder nicht stufig sind
        activate(ob)
        md = ob.modifiers.new("Soft", "SUBSURF")
        md.levels = smooth
        md.render_levels = smooth
        md.boundary_smooth = "ALL"
        bpy.ops.object.modifier_apply(modifier="Soft")
        for p in ob.data.polygons:
            p.use_smooth = True
    return ob

def swept_hair(parts, faction):
    """Gewölbte Haarbänder mit durchgehender Faserkoordinate vom Ansatz zur Spitze."""
    vertices, polygons, colors, texcoords = [], [], [], []
    strands = material("SilkHair", (0.043,0.028,0.022), rough=0.64)
    strands.use_backface_culling = False
    bob = faction=="west"
    def lock(a,b,c,d,r,tint):
        a,b,c,d = map(Vector,(a,b,c,d))
        seed = len(vertices)//105
        across = None
        for j in range(15):
            t = j/14
            u = 1-t
            p = u**3*a+3*u*u*t*b+3*u*t*t*c+t**3*d
            tangent = (u*u*(b-a)+2*u*t*(c-b)+t*t*(d-c)).normalized()
            outward = (p-Vector((0,0.012,1.682))).normalized()
            width = tangent.cross(outward).normalized()
            if across is not None:
                if width.dot(across)<0:
                    width.negate()
                width = across.lerp(width,0.58).normalized()
            across = width
            radius = r*(0.75+0.74*math.sin(math.pi*t)**0.5)*(1-0.91*t**6)
            for k in range(7):
                s = k/3-1
                vertices.append(p+radius*(width*s+outward*0.28*(1-s*s)))
                value = tint*(0.57+0.39*t+0.10*math.sin(7*s+seed))
                colors.append((value,value,value))
                texcoords.append((k/6+seed*0.173,t))
                if j and k:
                    i = len(vertices)-1
                    polygons.append((i-8,i-7,i,i-1))
    for s in (-1,1):
        if faction=="red":
            # Kurze Koteletten zwischen Band und Ohr.
            for i in range(11):
                t = i/10
                lock((s*0.075,-0.058+0.057*t,1.737),
                     (s*0.099,-0.057+0.052*t,1.71),
                     (s*0.090,-0.043+0.035*t,1.69),
                     (s*0.082,-0.035+0.025*t,1.666+0.014*t+0.003*math.sin(4*i)),
                     0.004,0.49+0.24*math.cos(i))
            continue
        part = -0.025 if bob else 0.009
        # Vom Scheitel über den Hinterkopf, überlappend bis zum Nacken.
        for i in range(28):
            t = i/27
            a = 0.32+1.29*t
            dx,dy = math.cos(a),math.sin(a)
            lock((part,-0.046+0.104*t,1.804),
                 (s*0.105*dx,0.13*dy,1.863-0.019*t),
                 (s*0.149*dx,0.182*dy,1.701+0.022*math.sin(4*t)),
                 (s*0.081*dx,0.115*dy,1.57+0.015*math.sin(i)) if bob else
                 (s*0.036*dx,0.181,1.611+0.035*t),
                 0.008+0.003*math.cos(2*i),0.78+0.23*math.cos(4*i))
        for i in range(12):
            t = i/11
            lock((part, -0.091+0.094*t,1.811+0.026*t),
                 (part+s*0.048,-0.155+0.102*t,1.773+0.065*t),
                 (s*0.097,-0.104+0.053*t,1.797+0.022*t),
                 (s*(0.103+0.006*t),-0.025+0.045*t,1.654+0.043*t),
                 0.014+0.004*math.sin(i*0.8),0.58+0.37*math.cos(i*1.43)**2)
        for i in range(32):
            t = i/31
            y = -0.069+0.156*t
            arc = math.sin(3.7*i)
            lock((s*0.048,y*0.64,1.785+0.02*math.sin(math.pi*t)),
                 (s*(0.128+0.007*arc),y-0.045,1.769-0.027*t),
                 (s*(0.116+0.009*arc),y+0.012*t,1.627 if bob else 1.711),
                 (s*(0.086+0.015*arc) if bob else s*0.024,y+0.018*arc if bob else 0.155,
                  1.543+0.048*t+0.012*arc if bob else 1.64+0.015*arc),
                 0.005+0.004*math.cos(i*8)**2,0.45+0.63*math.sin(i*3.9)**2)
        # Dünne, versetzte Kontursträhnen am Haaransatz.
        for i in range(24):
            t = i/23
            lock((part+s*0.009*t,-0.085,1.793+0.006*t),
                 (part+s*(0.028+t*0.044),-0.162,1.729+0.055*t),
                 (s*(0.071+0.034*t),-0.123+0.03*t,1.735+0.039*t),
                 (s*(0.071+0.032*t),-0.079+0.06*t,1.726-0.067*t+0.008*math.sin(i*5)),
                 0.0015+0.002*t,0.31+1.18*math.sin(i*4)**2)
        # Kurze, unregelmäßige Stirnfransen über dem Scheitel.
        for i in range(12):
            t = i/11
            start = part+s*(0.001+0.024*t)
            lock((part,-0.091,1.792),(start,-0.128,1.775),
                 (start+s*0.012,-0.134,1.767-0.013*t),
                 (start+s*(0.018+0.013*t),-0.119,1.748-0.008*math.sin(4*i)),
                 0.0016+0.0015*t,0.39+0.61*math.cos(i)**2)
        for i in range(11):
            t = i/10
            lock((s*0.079,-0.062,1.761),(s*0.092,-0.107,1.694),
                 (s*(0.119-0.034*t),-0.068,1.63 if bob else 1.696),
                 (s*(0.08+0.021*t),-0.064+0.03*t,1.538+0.038*t if bob else 1.601+0.043*t),
                 0.0014,0.54+0.6*t)
    mesh = bpy.data.meshes.new("Locks")
    mesh.from_pydata(vertices,[],polygons)
    mesh.materials.append(strands)
    uv = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        uv.data[loop.index].uv = texcoords[loop.vertex_index]
    pigmented(mesh,colors)
    for poly in mesh.polygons:
        poly.use_smooth=True
    ob = bpy.data.objects.new("Locks",mesh)
    bpy.context.collection.objects.link(ob)
    parts.append((ob,"head"))

def hero_shawl(faction, cloth, border):
    """Drapierte Stoffbahnen mit einem am Saum eingewebten Streifen."""
    shadow = faction == "shadow"
    verts, faces = [], []
    sides = 40
    for row, t in enumerate((0.0, 0.23, 0.83, 0.9, 1.0)):
        for i in range(sides):
            a = math.tau * i / sides
            x, y = math.cos(a), math.sin(a)
            fold = 0.016 * math.cos(8 * a + t) * t
            width = 0.142 + min(t / 0.45, 1.0) * (0.24 if shadow else 0.12)
            depth = 0.135 + t * (0.19 if shadow else 0.10)
            drop = (0.42 + 0.23 * x + 0.09 * y) if shadow else (0.15 + 0.085 * y)
            verts.append((x * (width + fold), y * (depth + fold), 1.56 - t * drop + t * 0.014 * math.cos(5 * a)))
            if row:
                k, j = (row - 1) * sides + i, (row - 1) * sides + (i + 1) % sides
                faces.append((k, k + sides, j + sides, j))
    mesh = bpy.data.meshes.new("WovenMantle")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(cloth)
    mesh.materials.append(border)
    for p in mesh.polygons:
        p.use_smooth = True
        p.material_index = int(p.index // sides == 2)
    ob = bpy.data.objects.new("AshaMantle" if shadow else "MiraCollar", mesh)
    bpy.context.collection.objects.link(ob)
    return ob

def hero_gear(faction, M):
    parts = []
    def piece(bone, kind, name, pos, size, mat, **kwargs):
        parts.append((prim(kind, name, pos, size, mat, **kwargs), bone))

    swept_hair(parts,faction)
    if faction == "red":
        band = material("KarpowBandana", (0.52, 0.053, 0.028))
        copper = material("KarpowCopper", (0.48, 0.23, 0.085), 0.62, 0.44)
        piece("head", "sphere", "FunkeBandana", (0, 0.012, 1.768), (0.265, 0.28, 0.19), band)
        piece("head", "sphere", "BandKnot", (0.04, 0.146, 1.73), (0.103, 0.095, 0.08), band)
        piece("head", "sphere", "BandTails", (0.077, 0.165, 1.67), (0.09, 0.042, 0.19), band, rot=(0.1, -0.4, 0))
        for x in (-0.063, 0.063):
            piece("head", "cube", "GoggleRim", (x, -0.099, 1.79), (0.12, 0.088, 0.081), M["gear"], bevel=0.025)
            piece("head", "cube", "AmberLens", (x, -0.142, 1.795), (0.094, 0.019, 0.052), copper, bevel=0.012)
        for x in (-0.118, 0.118):
            piece("chest", "cyl", "FunkeTank", (x, 0.198, 1.32), (0.204, 0.205, 0.52), copper, bevel=0.035)
            for z in (1.18, 1.47):
                piece("chest", "cyl", "TankBand", (x, 0.198, z), (0.217, 0.218, 0.044), M["gear"])
        piece("hand.R", "cube", "TorchBody", (-0.065, -0.34, 1.1), (0.1, 0.45, 0.105), M["gun"], bevel=0.022)
        piece("hand.R", "cyl", "TorchBell", (-0.065, -0.63, 1.10), (0.12, 0.12, 0.21), copper, rot=(math.pi/2, 0, 0))
        return parts

    hair = material("DarkHair", (0.042,0.029,0.023) if faction=="west" else (0.056,0.028,0.017), rough=0.72)
    cap = make_head("MiraBob" if faction == "west" else "AshaHair", 1.055, hair, None,
                    keep=lambda x,y,z: z>0.64-0.37*x*x+0.036*math.sin(8*x) or (y>0.14 and z>-0.56) or (abs(x)>0.79 and z>0.12), smooth=1)
    parts.append((cap, "head"))
    parts.append((hero_shawl(faction, M["cloth"], M["gear"] if faction == "west" else M["mark"]), "chest"))
    if faction == "west":
        for x in (-0.095,0.095):
            piece("head","sphere","BobSide",(x,0.02,1.68),(0.046,0.144,0.178),hair)
        piece("hand.R", "cube", "MiraRifle", (-0.057, -0.36, 1.1), (0.077, 0.61, 0.096), M["armor"], bevel=0.018)
        piece("hand.R", "cyl", "LongBarrel", (-0.057, -0.88, 1.114), (0.044, 0.044, 0.52), M["gun"], rot=(math.pi/2, 0, 0))
        piece("hand.R", "cyl", "Optic", (-0.057, -0.406, 1.18), (0.078, 0.078, 0.214), M["visor"], rot=(math.pi/2, 0, 0))
    else:
        piece("head", "sphere", "AshaChignon", (0, 0.15, 1.636), (0.147, 0.135, 0.138), hair)
        piece("spine", "cube", "DispatchSatchel", (-0.189, 0.065, 0.98), (0.119, 0.241, 0.207), M["scarf"], bevel=0.033)
        piece("spine", "cube", "SatchelClasp", (-0.25, 0.053, 1.005), (0.015, 0.049, 0.04), M["gold"], bevel=0.004)
        piece("hand.R", "cube", "AshaSidearm", (-0.069, -0.245, 1.076), (0.047, 0.215, 0.058), M["gun"], bevel=0.01)
    return parts

def field_prop(faction, heavy, M, objs):
    """Decorative shapes in the same rest space as both gloves."""
    west, red = faction=="west", faction=="red"
    shell = "armor" if west else ("launcher" if red else "wood")
    def panel(name, y, z, dims, mat, x=0, tilt=0, bevel=.005):
        ob = prim("cube", name, (-.066+x,y,z), dims, M[mat], rot=(tilt,0,0), bevel=bevel)
        objs.append((ob,"hand.R"))
    def round_part(name, y, z, length, diameter, mat, x=0):
        ob = prim("cyl",name,(-.066+x,y,z),(diameter,diameter,length),M[mat],
                  rot=(math.pi/2,0,0),v=16)
        objs.append((ob,"hand.R"))

    panel("Grip",-.211,1.033,(.041,.055,.108),"boot",tilt=.19,bevel=.012)
    panel("PalmRest",-.399,1.082,(.057,.177,.037),"gear",bevel=.013)
    if heavy:
        z = 1.181
        round_part("Casing",-.202,z,1.106,.126,shell)
        round_part("ShoulderPad",.021,z,.283,.138,"boot")
        round_part("RearCollar",.327,z,.082,.178,"gun")
        round_part("RearInset",.37,z,.012,.126,"sole")
        for y in (-.618,-.331,-.16,.179):
            round_part("Binding",y,z,.032,.146,"gun")
        panel("Control",-.277,1.102,(.069,.207,.087),"gun",bevel=.014)
        panel("Padding",-.437,1.113,(.073,.163,.058),"boot",bevel=.015)
        panel("Display",-.257,1.205,(.097,.115,.081),"gun",x=.076,bevel=.012)
        panel("Screen",-.196,1.21,(.061,.011,.042),"visor",x=.076,bevel=.004)
        if west:
            panel("Shroud",-.589,z,(.151,.322,.151),shell,bevel=.033)
            for i in range(5):
                panel("Inset",-.53-i*.036,z,(.154,.016,.055),"gun",tilt=-.33)
        elif red:
            for i in range(6):
                round_part("Rib",-.507-i*.036,z,.014,.145,"gear")
        else:
            for i in range(9):
                round_part("Wrap",-.44-i*.022,z,.024,.135+.005*math.cos(i),"scarf")
        round_part("Cap",-.757,z,.069,.175,"gun")
        round_part("Lip",-.795,z,.012,.143,"metal")
        round_part("Recess",-.802,z,.006,.116,"sole")
        round_part("Band",-.684,z,.033,.163,"mark")
        return

    panel("Frame",-.252,1.109,(.063,.313,.081),"gun",bevel=.013)
    panel("SidePlate",-.242,1.117,(.069,.196,.047),shell,bevel=.008)
    panel("Pad",-.015,1.102,(.062,.029,.104),"boot",tilt=-.12)
    panel("Stock",-.077,1.116,(.055,.134,.055 if west else .074),shell,bevel=.014)
    panel("Magazine",-.31,1.014,(.038,.066,.141),"gun",tilt=-.18 if red else -.07)
    panel("Base",-.321,.952,(.044,.071,.015),"boot",bevel=.003)
    end = -.662 if west else (-.708 if red else -.622)
    panel("Forearm",(-.366+end)*.5,1.107,(.067,-end-.366,.064),shell,bevel=.014)
    for i in range(5 if west else 3):
        panel("Vent",-.49-i*.031,1.117,(.071,.016,.022),"sole",tilt=-.29)
    if west:
        panel("VisorFrame",-.24,1.173,(.049,.094,.061),"gun",bevel=.009)
        panel("Lens",-.29,1.176,(.034,.012,.036),"visor")
        panel("Badge",-.187,1.115,(.072,.021,.025),"mark")
    elif red:
        round_part("Sight",-.237,1.175,.156,.05,"gun")
        round_part("Glass",-.317,1.175,.01,.038,"visor")
        panel("Band",-.61,1.107,(.074,.031,.071),"mark")
    else:
        panel("IronSight",-.231,1.155,(.034,.045,.025),"gun")
        for i in range(4):
            panel("Wrap",-.444+i*.023,1.104,(.075,.025,.071),"scarf",tilt=.14,bevel=.008)
    round_part("Barrel",end-.077,1.109,.17,.026,"gun")
    round_part("Tip",end-.144,1.109,.065,.042,"gear")
    round_part("End",end-.179,1.109,.007,.024,"sole")
    panel("Front",end+.028,1.15,(.024,.025,.056),"gun")


def gear(faction, variant, rig, M):
    global profile
    profile = PORTRAITS[faction]
    objs = []
    masked = faction == "shadow"
    # Kopfbedeckung
    if variant == "hero":
        objs.extend(hero_gear(faction, M))
    elif masked:
        headgear(objs,faction,M)
        objs.append((prim("sphere", "Knot", (0.067, 0.13, 1.742), (0.107, 0.069, 0.068), M["cloth"]), "head"))
        objs.append((prim("sphere", "ScarfTail", (0.118, 0.097, 1.655), (0.055, 0.082, 0.19), M["scarf"], rot=(0.16, -0.36, 0)), "head"))
        for z, depth, tilt in ((1.563, 0.203, 0.15), (1.601, 0.224, -0.12), (1.629, 0.246, 0.095)):
            objs.append((prim("sphere", "FaceWrap", (0, -0.023, z), (0.214, depth, 0.09), M["scarf"], rot=(0, tilt, 0)), "head"))
        if variant in ("worker", "rider"):
            objs.append((prim("sphere", "GoggleStrap", (0, 0.01, 1.704), (0.245, 0.245, 0.034), M["gear"]), "head"))
            for sx in (-0.052, 0.052):
                objs.append((prim("cube", "GoggleFrame", (sx, -0.113, 1.7), (0.101, 0.051, 0.074), M["gear"], bevel=0.02), "head"))
                objs.append((prim("cube", "GoggleLens", (sx, -0.141, 1.7), (0.077, 0.015, 0.047), M["visor"], bevel=0.006), "head"))
    elif variant == "worker":
        headgear(objs,faction,M,True)
        objs.append((prim("cube", "Brim", (0, -0.115, 1.757), (0.19, 0.09, 0.014), M["hard"], rot=(-0.12, 0, 0), bevel=0.005), "head"))
        objs.append((prim("cube", "Ridge", (0, 0.0, 1.869), (0.035, 0.24, 0.016), M["hard"], bevel=0.008), "head"))
        if faction != "west":
            objs.append((prim("sphere", "Star", (0, -0.135, 1.81), (0.04, 0.018, 0.04), M["gold"]), "head"))
    elif faction == "west":
        headgear(objs,faction,M)
        # Visier in der hochgeklappten Stellung.
        visor = [(-.093,1.806),(0,1.818),(.093,1.806),(.082,1.764),
                 (.024,1.758),(0,1.766),(-.024,1.758),(-.082,1.764)]
        gasket = [(x*1.1,1.784+(z-1.784)*1.19) for x,z in visor]
        objs.append((plate("VisorGasket", gasket,-.157,.047,M["gear"],.007),"head"))
        objs.append((plate("Visor", visor,-.164,.016,M["visor"],.004),"head"))
        for side in (-1, 1):
            objs.append((prim("sphere", "HelmetEarCup", (side * 0.11, 0.005, 1.715), (0.068, 0.106, 0.105), M["armor"]), "head"))
            objs.append((prim("cube", "HelmetRail", (side * 0.122, 0.008, 1.721), (0.022, 0.08, 0.03), M["gear"], bevel=0.009), "head"))
    elif faction == "red":
        headgear(objs,faction,M)
        objs.append((prim("cyl", "Collar", (0, 0.0, 1.5), (0.22, 0.2, 0.08), M["team"], v=14), "chest"))
    # Gesicht: modellierter Kopf mit Augen, Brauen, Ohren; Haar und Bart als Schalen
    objs.append((prim("sphere", "Neck", (0, 0.014, 1.553), (0.131, 0.126, 0.147), M["skin"]), "neck"))
    if variant=="hero":
        expressive_head(rig,faction,M)
    else:
        face = make_head("Head",1.0,portrait_skin(faction,M["skin"],field=True),None)
        unwrap_skin(face)
        objs.append((face,"head"))
        features(objs,M,faction)
    for sign in (-1,1):
        objs.append((auricle(sign,M["skin"]),"head"))
    objs.append((prim("sphere", "AdamsApple", (0, -0.045, 1.52), (0.022, 0.024, 0.026), M["skin"]), "head"))
    if not masked and variant != "hero":
        if faction == "west":
            # kurzer Seitenscheitel: Schale über Stirn, Scheitel und Hinterkopf
            hair = make_head("Hair", 1.045, M["hair"], None, keep=lambda x, y, z: z > 0.5 or (y > -0.05 and z > -0.25) or (abs(x) > 0.7 and z > 0.15), smooth=1)
        else:
            hair = make_head("Hair", 1.025, M["hair"], None, keep=lambda x, y, z: z > 0.6 or (y > 0.0 and z > -0.2), smooth=1)
        objs.append((hair, "head"))
    # Reißverschluss mit Zipper, Werkzeuggürtel (Arbeiter)
    if variant == "worker":
        objs.append((prim("cube", "Zip", (0, -0.151, 1.28), (0.009, 0.006, 0.247), M["gear"]), "chest"))
        for sx in (-0.13, 0.13):
            objs.append((prim("cube", "ToolPouch", (sx, -0.14, 0.95), (0.075, 0.05, 0.095), M["gear"], bevel=0.01), "spine"))
        objs.append((prim("cyl", "HammerHandle", (-0.2, -0.04, 0.84), (0.022, 0.022, 0.3), M["wood"], v=8), "spine"))
        objs.append((prim("cube", "HammerHead", (-0.2, -0.04, 0.99), (0.075, 0.03, 0.04), M["metal"], bevel=0.004), "spine"))
    # Gürtel und Knieschützer
    objs.append((prim("cyl", "Belt", (0, 0, 0.98), (0.36, 0.3, 0.07), M["gear"], v=16), "spine"))
    objs.append((prim("cube", "Buckle", (0, -0.15, 0.98), (0.06, 0.02, 0.05), M["metal"]), "spine"))
    for side, x in (("L", 0.11), ("R", -0.11)):
        shin = "shin." + side
        objs.append((prim("sphere", "KneePadding", (x, -0.069, 0.519), (0.149, 0.109, 0.16), M["gear"]), shin))
        objs.append((prim("cube", "KneeShell", (x, -0.114, 0.513), (0.11, 0.047, 0.107), M["armor"], bevel=0.018), shin))
    # Weste/Rucksack
    if variant != "worker":
        chest = [(-0.09, 1.47), (0.09, 1.47), (0.181, 1.375), (0.152, 1.225),
                 (0.08, 1.185), (-0.08, 1.185), (-0.152, 1.225), (-0.181, 1.375)]
        if faction == "shadow":
            chest = [(-0.082, 1.443), (0.132, 1.386), (0.14, 1.253), (0.095, 1.196),
                     (-0.1, 1.196), (-0.165, 1.272), (-0.16, 1.408)]
        objs.append((plate("VestBacking", chest, -0.184, 0.08, M["gear"], 0.018), "chest"))
        if faction == "west":
            for sign in (-1, 1):
                panel = [(sign * x, z) for x, z in (
                    (0.008, 1.425), (0.069, 1.451), (0.16, 1.371), (0.129, 1.277), (0.009, 1.258),
                )]
                objs.append((plate("ChestShell", panel, -0.225, 0.074, M["armor"], 0.012), "chest"))
            for z in (1.228, 1.257):
                layer = [(-0.122, z + 0.022), (0.122, z + 0.022), (0.098, z - 0.016), (-0.098, z - 0.016)]
                objs.append((plate("AbdominalLame", layer, -0.221, 0.059, M["armor"], 0.007), "chest"))
        elif faction == "red":
            for x in (-0.098, 0, 0.098):
                objs.append((prim("cube", "VestPadding", (x, -0.16, 1.329), (0.089, 0.095, 0.18), M["pack"], rot=(0, x, x * 2.0), bevel=0.026), "chest"))
            for z in (1.285, 1.354):
                objs.append((prim("cube", "VestWebbing", (0, -0.213, z), (0.267, 0.024, 0.026), M["gear"], bevel=0.006), "chest"))
        else:
            objs.append((plate("ChestPanel", chest, -0.21, 0.06, M["armor"], 0.014), "chest"))
            objs.append((prim("cube", "Sling", (0, -0.22, 1.314), (0.043, 0.027, 0.347), M["pack"], rot=(0, 0.57, 0), bevel=0.007), "chest"))
            objs.append((prim("cube", "SlingBuckle", (0.033, -0.239, 1.37), (0.054, 0.02, 0.038), M["metal"], rot=(0, 0.57, 0), bevel=0.005), "chest"))
        for side, sign in (("L", 1), ("R", -1)):
            elbow = Vector(J["elbow." + side][0])
            shoulder = Vector(J["shoulder." + side][0])
            upper_arm = shoulder.lerp(elbow, 0.22) + Vector((sign * 0.033, -0.005, 0.025))
            patch = M["mark"] if faction != "shadow" or side == "R" else M["gear"]
            shoulder_mat = M["pack"] if faction == "red" else M["armor"]
            objs.append((prim("cube", "ShoulderPanel", upper_arm, (0.112, 0.164, 0.128), shoulder_mat, rot=(0, -sign * 0.32, 0), bevel=0.05), "upperarm." + side))
            objs.append((prim("cube", "ShoulderMark", upper_arm + Vector((sign * 0.04, -0.071, 0.025)), (0.05, 0.037, 0.038), patch, rot=(0, -sign * 0.32, 0), bevel=0.009), "upperarm." + side))
            if faction == "west":
                wrist = Vector(J["wrist." + side][0])
                forearm = elbow.lerp(wrist, 0.48) + Vector((sign * 0.041, 0, 0.01))
                angle = (elbow - wrist).to_track_quat("Z", "Y").to_euler()
                objs.append((prim("cube", "ForearmGuard", forearm, (0.061, 0.095, 0.16), M["armor"], rot=angle, bevel=0.018), "forearm." + side))
        pack_size = (0.27, 0.17, 0.34) if variant == "inf_at" else (0.24, 0.115, 0.28)
        if variant in ("inf","inf_at"):
            # Der Rucksack liegt am Rücken an. Abgerundete, gefüllte
            # Stoffbahnen statt eines einzigen starren Kastens.
            w,depth,h = pack_size
            def sack(row,c,s):
                level, fullness = row
                seam = .006*math.cos(3*math.pi*level+s)*c
                return (w*.54*c*fullness, .145+depth*(.41+.56*s*fullness)+seam, 1.30+h*level)
            objs.append((loft("Ruck",M["pack"],[(-.5,.58),(-.46,.92),(-.36,1),(-.12,.96),
                         (.15,1),(.34,1.02),(.45,.84),(.5,.46)],sack,20),"chest"))
            for sign in (-1,1):
                objs.append((prim("cube","Webbing",(sign*w*.23,.148+depth*.91,1.3),
                                  (.025,.025,h*.86),M["gear"],bevel=.007),"chest"))
            for j in range(3):
                objs.append((prim("cube","CarrierLoop",(0,-.224,1.29+j*.039),
                                  (.204,.015,.017),M["gear"],bevel=.004),"chest"))
        elif variant != "hero":
            objs.append((prim("cube", "Pack", (0, 0.167, 1.305), pack_size, M["pack"], bevel=0.027), "chest"))
        for sx in (-0.11, 0.11):
            objs.append((prim("cube", "UtilityPouch", (sx, -0.156, 1.158), (0.087, 0.072, 0.084), M["gear"], bevel=0.012), "chest"))
            objs.append((prim("cube", "PouchFlap", (sx, -0.184, 1.184), (0.09, 0.028, 0.034), M["pack"], bevel=0.007), "chest"))
    else:
        for sx in (-0.095, 0.095):
            objs.append((prim("cube", "WorkVestPanel", (sx, -0.123, 1.335), (0.113, 0.085, 0.273), M["hiviz"], bevel=0.025), "chest"))
            objs.append((prim("cube", "ReflectiveBand", (sx, -0.165, 1.275), (0.107, 0.013, 0.032), M["reflective"], bevel=0.004), "chest"))
        if faction == "shadow":
            objs.append((prim("cube", "WorkHarness", (-0.133, -0.137, 1.38), (0.056, 0.032, 0.245), M["pack"], rot=(0, -0.21, 0), bevel=0.007), "chest"))
            objs.append((prim("cube", "HarnessBuckle", (-0.134, -0.163, 1.419), (0.052, 0.019, 0.037), M["gear"], bevel=0.006), "chest"))
        objs.append((prim("cube", "WorkVestBack", (0, 0.115, 1.33), (0.32, 0.091, 0.239), M["hiviz"], bevel=0.027), "chest"))
        objs.append((prim("cube", "BackMark", (0, 0.164, 1.39), (0.106, 0.01, 0.043), M["mark"], bevel=0.004), "chest"))
    # Waffe in den Händen
    if variant in ("inf","inf_at"):
        field_prop(faction,variant=="inf_at",M,objs)
    elif variant == "worker":
        objs.append((prim("cube", "Toolbox", (-0.15, -0.2, 0.95), (0.28, 0.12, 0.18), M["tool"], bevel=0.01), "hand.R"))
    # Schuhe und Hände mit allen Einzelheiten
    for side in ("L", "R"):
        boot_parts(side, M, objs)
        hand_parts(side, M, objs, variant)
    # Kleidungsdetails: Kragen, Taschen und Gürtelschlaufen
    objs.append((prim("cyl", "Collar2", (0, 0.0, 1.52), (0.17, 0.16, 0.05), M["team"], v=14), "chest"))
    for sx in (-0.095, 0.095):
        if variant == "worker":
            objs.append((prim("cube", "ChestPocket", (sx, -0.172, 1.34), (0.068, 0.017, 0.062), M["gear"], bevel=0.006), "chest"))
        objs.append((prim("cube", "BackPocket", (sx, 0.115, 0.9), (0.1, 0.012, 0.1), M["team"], bevel=0.004), "spine"))
    for side, xx in (("L", 0.175), ("R", -0.175)):
        objs.append((prim("cube", "CargoPocket", (xx, -0.03, 0.7), (0.034, 0.12, 0.14), M["team"], bevel=0.01), "thigh." + side))
        objs.append((prim("cube", "CargoFlap", (xx + (0.002 if side == "L" else -0.002), -0.03, 0.765), (0.036, 0.125, 0.03), M["gear"], bevel=0.005), "thigh." + side))
    for k in range(8):
        a = math.tau * k / 8.0 + 0.2
        objs.append((prim("cube", "BeltLoop", (math.cos(a) * 0.178, math.sin(a) * 0.15, 0.985), (0.02, 0.015, 0.06), M["team"], rot=(0, 0, a + math.pi / 2), bevel=0.003), "spine"))
    join_gear(rig, objs)

# ------------------------------------------------------------------ Animationen
# Posen in Armature-Achsen (Grad): um X = Scharnier vorne/hinten, um Y = seitlich kippen, um Z = drehen.
#   Oberschenkel/Oberarm um -X: nach vorne, um +X: nach hinten.
#   Unterschenkel um +X: Knie beugt (Ferse nach hinten) – nie negativ.
#   Unterarm um -X: Ellbogen beugt (Hand nach oben/vorne).
#   Fuß um +X: Spitze nach unten, um -X: Spitze nach oben.
ALL_BONES = [b[0] for b in BONES]

def _q(rig, bname, deg):
    pb = rig.pose.bones[bname]
    rest = pb.bone.matrix_local.to_quaternion()
    q = Euler([math.radians(a) for a in deg], "XYZ").to_quaternion()
    return rest.inverted() @ q @ rest

def recoil(frame, heavy):
    # Fast rise, delayed shoulder recovery and a small settling motion.
    curve = (0,.76,1,.84,.57,.29,.1,-.03,-.05,-.04,-.02,0,0) if heavy else (
        0,1,.79,.43,.18,.02,-.08,-.06,-.02,0,0,0,0)
    return curve[frame-1]


def shot_pose(rig, heavy, low):
    act = new_action(rig,"CoverShot" if low else "Shoot")
    drop = .382 if low else .064
    for frame in range(1,14):
        kick = recoil(frame,heavy)
        lean = 19 if low else 7
        brace = 4 if heavy else 2.6
        pose = {"spine":(lean-brace*kick,0,3),"chest":(3-1.1*kick,0,-3),
                "neck":(-lean*.55,-6,0),"head":(-lean*.45+kick*2+4,-7,0)}
        for side,step in (("L",.04),("R",.46)):
            thigh,shin,foot = _leg(step,drop,.326 if low else .176)
            pose["thigh."+side] = (thigh,0,0)
            pose["shin."+side] = (shin,0,0)
            pose["foot."+side] = (foot,0,0)
        key_pose(rig,frame,pose,(0,.036 if low else 0,-drop))
    return act


def carry_pose(pose, action, frame, heavy):
    """Solve each arm in chest space. The two wrists share one moving reference."""
    if action=="Die":
        return
    t = math.tau*(frame-1)/24
    low = action in ("LowWalk","Crouch","CoverShot")
    moving = action in ("Walk","LowWalk")
    lift = .006*math.cos(t*(2 if moving else 1))
    pivot = Vector((-.331 if heavy else -.192,-.102 if heavy else -.164,
                    (1.39 if heavy else 1.19)+lift))
    pitch = -21 if low else 1
    yaw = .021*math.sin(t)
    if low:
        pivot.z += .018 if heavy else .073
    if action in ("Shoot","CoverShot"):
        kick = recoil(frame,heavy)
        pivot = Vector((-.335 if heavy else -.213,-.114 if heavy else -.154,1.434 if heavy else 1.455))
        pivot.y += kick*(.029 if heavy else .022)
        pivot.z -= .023 if low else 0
        yaw = 0
        pitch = (-22 if low else -10)-kick*(1.9 if heavy else 3.8)
    turn = Euler((math.radians(pitch),0,yaw)).to_quaternion()
    for side,sign in (("L",1),("R",-1)):
        shoulder, elbow, wrist = [Vector(J[k+"."+side][0]) for k in ("shoulder","elbow","wrist")]
        target = pivot+turn@Vector((.227,-.255,.035) if side=="L" else (0,0,0))
        a,b = elbow-shoulder,wrist-elbow
        axis = (target-shoulder).normalized()
        length = min((target-shoulder).length,a.length+b.length-.001)
        reach = (a.length_squared-b.length_squared+length**2)/(2*length)
        pole = Vector((sign*.62,.34,-1))
        bend = (pole-axis*pole.dot(axis)).normalized()
        upper = axis*reach+bend*math.sqrt(max(0,a.length_squared-reach**2))
        q = a.rotation_difference(upper)
        r = b.rotation_difference(axis*length-upper)
        for bone,rot in (("upperarm",q),("forearm",q.inverted()@r),("hand",r.inverted()@turn)):
            pose[bone+"."+side] = tuple(math.degrees(v) for v in rot.to_euler("XYZ"))


def key_pose(rig, frame, pose, root_loc=(0, 0, 0)):
    if rig.get("carry",False):
        pose = pose.copy()
        carry_pose(pose,rig.animation_data.action.name,frame,rig["heavy"])
    for b in ALL_BONES:
        pb = rig.pose.bones[b]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = _q(rig, b, pose.get(b, (0, 0, 0)))
        pb.keyframe_insert("rotation_quaternion", frame=frame)
    root = rig.pose.bones["root"]
    rest = root.bone.matrix_local.to_quaternion()
    root.location = rest.inverted() @ Vector(root_loc)
    root.keyframe_insert("location", frame=frame)

def new_action(rig, name):
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    return act

def _leg(phase, drop, reach):
    """Zweigliedrige IK im Seitenprofil. Standfuß läuft linear unter der Hüfte durch."""
    phase %= 1.0
    lift = pitch = 0.0
    if phase < 0.5:
        y = reach*(4*phase-1)
    else:
        u = (phase-0.5)*2
        swing = math.sin(math.pi*u)
        # Hermite-Übergang mit der gleichen Geschwindigkeit wie im Bodenkontakt.
        y = reach*(1+2*u-12*u*u+8*u**3)
        pitch = math.radians(22*math.sin(2*math.pi*u)*swing + 9*swing*swing)
        lift = 0.102*swing*swing + max(0,0.18*math.sin(pitch),-0.086*math.sin(pitch))
        if drop > .15:
            # Kurzer, flacher Auslauf vor dem Aufsetzen bei geducktem Gang.
            landing = min(1.0,(1-u)*5)
            lift *= landing*landing*(3-2*landing)
            pitch *= landing*landing*(3-2*landing)
    ankle_y, down = 0.02+y, 0.80-drop-lift
    upper, lower = math.hypot(0.38,0.01), math.hypot(0.42,0.03)
    cosine = (ankle_y**2+down**2-upper**2-lower**2)/(2*upper*lower)
    knee = math.acos(min(1.0,max(-1.0,cosine)))
    thigh = math.atan2(ankle_y,down)-math.atan2(lower*math.sin(knee),upper+lower*math.cos(knee))
    # Gelenke relativ zur leicht gebeugten Ruhepose des importierten Skeletts.
    a = thigh-math.atan2(-0.01,0.38)
    b = thigh+knee-math.atan2(0.03,0.42)
    return tuple(math.degrees(v) for v in (a,b-a,pitch-b))

def make_anims(rig, variant):
    rig["carry"] = variant in ("inf","inf_at")
    rig["heavy"] = variant=="inf_at"
    worker = variant == "worker"
    acts = []

    # ---------- Idle: Atmen, Gewicht verlagern, Umschauen (2 s)
    a = new_action(rig, "Idle")
    for f in range(1, 50, 4):
        t = (f - 1) / 48.0 * math.tau
        shift = math.sin(t)
        pose = {
            "root": (0, 2.0 * shift, 0),
            "thigh.L": (-3, -2.0 * shift, 0), "shin.L": (4 + 2 * max(0, shift), 0, 0), "foot.L": (-1, 0, 0),
            "thigh.R": (3, -2.0 * shift, 0), "shin.R": (4 + 2 * max(0, -shift), 0, 0), "foot.R": (-7, 0, 0),
            "spine": (1.5 * math.sin(2 * t), -1.5 * shift, 0), "chest": (1.5 * math.sin(2 * t), 0, 0),
            "neck": (-0.7*math.sin(2*t), 0, 2*shift),
            "head": (1.4*math.sin(2*t), -shift, 8*shift-3*math.sin(2*t)),
            "upperarm.L": (0, 0, 4), "upperarm.R": (0, 0, -4),
        }
        if worker:
            pose.update({"upperarm.L": (4, 0, 4), "upperarm.R": (4, 0, -4), "forearm.L": (-10, 0, 0), "forearm.R": (-10, 0, 0)})
        drop = .006
        if variant in ("inf","inf_at"):
            # Versetzter Stand, Gewicht zwischen den Füßen, Knie weich.
            drop = .025 if variant=="inf" else .039
            for leg,sign,step in (("L",1,.058),("R",-1,.46)):
                thigh,shin,foot = _leg(step,drop,.165)
                pose["thigh."+leg] = (thigh,-sign*5.0-2*shift,sign*6)
                pose["shin."+leg] = (shin,0,0)
                pose["foot."+leg] = (foot,sign*5,0)
            pose["spine"] = (5+math.sin(2*t),-1.5*shift,5)
            pose["head"] = (1.4*math.sin(2*t)-4,-shift,8*shift-3*math.sin(2*t)-5)
        key_pose(rig, f, pose, (0.006 * shift, 0, -drop + 0.004 * math.sin(2 * t)))
    acts.append(a)

    # Walk: ein geschlossener Zyklus mit 24 Abtastpunkten für die Fernanimation.
    a = new_action(rig, "Walk")
    reach = 0.284 if worker else (0.301 if variant=="inf_at" else 0.323)
    lean = 3 if worker else (8 if variant=="inf_at" else 6)
    for f in range(1,26):
        phase = (f-1)/24
        t = phase * math.tau
        sway, turn = math.sin(t), math.cos(t)
        drop = 0.027 + 0.061*turn*turn
        tl, kl, fl = _leg(phase,drop,reach)
        tr, kr, fr = _leg(phase+0.5,drop,reach)
        pose = {
            "thigh.L": (tl,0,0), "shin.L": (kl,0,0), "foot.L": (fl,0,0),
            "thigh.R": (tr,0,0), "shin.R": (kr,0,0), "foot.R": (fr,0,0),
            "spine": (lean+1.2*math.sin(2*t), -2*sway, 4*turn),
            "chest": (-1, 1.3*sway, 3*math.cos(t-0.28)),
            "neck": (1-lean*0.48,0,-2*turn),
            "head": (-lean*0.46+0.9*math.cos(2*t),0.6*sway,-4*turn),
        }
        swing = 22 if worker else (5 if variant=="inf_at" else 9)
        for s, side in [(1,"L"),(-1,"R")]:
            pose["upperarm."+side] = (s*swing*math.cos(t-.13),s*2,s*2.5*sway)
            pose["forearm."+side] = (-9-7*max(0,-s*turn) if worker else -4+3*s*math.sin(t-.3),0,0)
        key_pose(rig, f, pose, (0.024*sway,0,-drop))
    acts.append(a)

    # Both lowered poses retain the original bone lengths and planted ankle height.
    for moving in (False, True):
        a = new_action(rig, "LowWalk" if moving else "Crouch")
        for frame in range(25):
            phase = frame/24
            t = phase*math.tau
            sway = math.sin(t)
            drop = .196+.034*math.cos(2*t) if moving else .256+.006*sway
            if rig["carry"]:
                drop += .052 if moving else .126
            pose = {"spine":(21+2*sway,0,0),"chest":(6,1.5*sway,3*math.cos(t)),
                    "neck":(-14,0,0),"head":(-11,0,-3*math.cos(t))}
            for side,sign in (("L",1),("R",-1)):
                step = phase+(0 if sign==1 else .5) if moving else ((.04 if sign==1 else .46) if rig["carry"] else (.06 if sign==1 else .43))
                thigh,shin,foot = _leg(step,drop,.222 if moving else (.326 if rig["carry"] else .18))
                pose["thigh."+side] = (thigh,0,0)
                pose["shin."+side] = (shin,0,0)
                pose["foot."+side] = (foot,0,0)
                pose["upperarm."+side] = (-9+sign*3*sway,0,sign*7)
                pose["forearm."+side] = (-7,0,0)
            key_pose(rig,frame+1,pose,(.019*sway if moving else .004*sway,.036,-drop))
        acts.append(a)

    # ---------- Shoot: Gewehr an die Schulter, Rückstoß (0,5 s)
    if rig["carry"]:
        acts.extend(shot_pose(rig,rig["heavy"],low) for low in (False,True))
    else:
        a = new_action(rig, "Shoot")
        stance = {"thigh.L": (-14, 0, 0), "shin.L": (14, 0, 0), "foot.L": (0, 0, 0),
                  "thigh.R": (10, 0, 0), "shin.R": (12, 0, 0), "foot.R": (-22, 0, 0),
                  "root": (0, 0, -12), "spine": (6, 0, 6), "chest": (2, 0, 8)}
        aim = {"upperarm.R": (-40, 0, 18), "forearm.R": (-38, 0, 0), "hand.R": (78, 0, 0),
                   "upperarm.L": (-58, 0, -22), "forearm.L": (-22, 0, 0), "head": (8, 6, 4)}
        kick = 5
        base = {**stance, **aim}
        key_pose(rig, 1, base, (0, 0, -0.04))
        recoil = dict(base)
        recoil["chest"] = (2 + kick, 0, 8)
        recoil["upperarm.R"] = (aim["upperarm.R"][0] + kick * 0.6, aim["upperarm.R"][1], aim["upperarm.R"][2])
        key_pose(rig, 3, recoil, (0, 0.02, -0.04))
        key_pose(rig, 7, base, (0, 0, -0.04))
        key_pose(rig, 13, base, (0, 0, -0.04))
        acts.append(a)

    # ---------- Die: Knie knicken ein, Fall nach hinten (1 s)
    a = new_action(rig, "Die")
    key_pose(rig, 1, {}, (0, 0, 0))
    key_pose(rig, 7, {"thigh.L": (-38, 0, 0), "shin.L": (72, 0, 0), "foot.L": (-30, 0, 0),
                      "thigh.R": (-30, 0, 0), "shin.R": (64, 0, 0), "foot.R": (-30, 0, 0),
                      "spine": (18, 0, 6), "chest": (10, 0, 0), "head": (20, 0, 0),
                      "upperarm.L": (12, 0, -10), "upperarm.R": (12, 0, 10)}, (0, 0, -0.3))
    lie = {"root": (-82, 0, 6), "thigh.L": (58, 0, 6), "shin.L": (22, 0, 0), "foot.L": (-25, 0, 0),
           "thigh.R": (48, 0, -8), "shin.R": (38, 0, 0), "foot.R": (-25, 0, 0),
           "spine": (-6, 0, 0), "head": (-12, 0, 28),
           "upperarm.L": (-120, 0, -45), "forearm.L": (-20, 0, 0), "upperarm.R": (-100, 0, 55), "forearm.R": (-40, 0, 0)}
    key_pose(rig, 15, lie, (0, 0.35, -0.8))
    bounce = dict(lie)
    bounce["root"] = (-86, 0, 6)
    key_pose(rig, 18, bounce, (0, 0.38, -0.76))
    key_pose(rig, 24, lie, (0, 0.38, -0.8))
    acts.append(a)
    rig.animation_data.action = acts[0]
    return acts
# ------------------------------------------------------------------ Aufbau je Fraktion/Variante
def soldier_materials(faction, variant):
    """Materialsatz einer Figur (auch für Fahrer und Schützen auf Fahrzeugen). Gibt (M, Uniform) zurück."""
    team_col = {"west": (0.18, 0.22, 0.26), "red": (0.19, 0.22, 0.125), "shadow": (0.35, 0.28, 0.18)}[faction]
    M = {
        "team": material("TeamUniform", team_col, 0.0, 0.85),
        "mark": material("TeamMarking", {"west": (0.18, 0.33, 0.62), "red": (0.55, 0.12, 0.08), "shadow": (0.62, 0.42, 0.15)}[faction], 0.0, 0.56),
        "armor": material("Armor", {"west": (0.21, 0.25, 0.29), "red": (0.23, 0.25, 0.16), "shadow": (0.32, 0.24, 0.16)}[faction], 0.12, 0.57),
        "reflective": material("ReflectiveTape", (0.64, 0.66, 0.63), 0.0, 0.43),
        "skin": material("Skin", (0.72, 0.53, 0.4), 0.0, 0.6),
        "boot": material("Boots", (0.08, 0.07, 0.06), 0.0, 0.7),
        "gear": material("Gear", (0.15, 0.16, 0.13), 0.0, 0.8),
        "pack": material("Pack", (0.22, 0.22, 0.17), 0.0, 0.9),
        "gun": material("Gun", (0.06, 0.06, 0.065), 0.5, 0.5),
        "metal": material("Metal", (0.35, 0.36, 0.38), 0.85, 0.35),
        "launcher": material("Launcher", (0.25, 0.3, 0.2), 0.3, 0.6),
        "visor": material("Visor", (0.021, 0.074, 0.09), 0.48, 0.14),
        "gold": material("Gold", (0.95, 0.75, 0.2), 0.9, 0.3),
        "cloth": material("Cloth", (0.55, 0.47, 0.33), 0.0, 0.95),
        "scarf": material("Scarf", (0.24, 0.163, 0.108), 0.0, 0.93),
        "hard": material("HardHat", (0.95, 0.75, 0.1), 0.1, 0.4),
        "hiviz": material("HiViz", (1.0, 0.45, 0.05), 0.0, 0.6, 0.3),
        "tool": material("Toolbox", (0.7, 0.1, 0.08), 0.4, 0.5),
        "skin_dark": material("SkinDark", (0.45, 0.28, 0.22), 0.0, 0.7),
        "iris_blue": material("IrisBlue", (0.25, 0.5, 0.75), 0.0, 0.3),
        "iris_grey": material("IrisGrey", (0.45, 0.5, 0.52), 0.0, 0.3),
        "iris_brown": material("IrisBrown", (0.3, 0.17, 0.08), 0.0, 0.3),
        "glove": material("Gloves", (0.095, 0.082, 0.066), 0.0, 0.86),
        "wood": material("Wood", (0.45, 0.3, 0.16), 0.0, 0.8),
        "sole": material("Sole", (0.04, 0.04, 0.04), 0.0, 0.9),
        "lace": material("Lace", (0.14, 0.13, 0.105), 0.0, 0.8),
        "eyew": material("EyeWhite", (0.94, 0.95, 0.95), 0.0, 0.35),
        "brow": material("Eyebrow", (0.047, 0.026, 0.019), 0.0, 0.88),
        "pupil": material("Pupil", (0.05, 0.05, 0.06), 0.0, 0.2),
        "hair": material("Hair", (0.14, 0.1, 0.07) if faction != "west" else (0.32, 0.22, 0.12), 0.0, 0.85),
        "lip": material("Lip", (0.315,0.146,0.112) if faction=="red" else (0.405,0.161,0.134),0,0.81),
    }
    if variant == "worker":
        # Arbeitskleidung je Fraktion
        wk = {"west": ((0.72, 0.75, 0.8), (0.92, 0.94, 0.97), (0.75, 0.95, 0.15)),
              "red": ((0.27, 0.3, 0.22), (0.72, 0.1, 0.08), (0.2, 0.22, 0.17)),
              "shadow": ((0.44, 0.35, 0.24), (0.55, 0.47, 0.33), (0.3, 0.26, 0.18))}[faction]
        M["hard"] = material("HardHat", wk[1], 0.1, 0.4)
        M["hiviz"] = material("HiViz", wk[2], 0.0, 0.7)
    if variant == "hero":
        M["skin"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = {
            "west": (0.61,0.36,0.276,1), "red": (0.50,0.263,0.187,1), "shadow": (0.375,0.186,0.115,1)}[faction]
    if variant == "hero" and faction == "west":
        M["armor"] = material("MiraCeramic", (0.72, 0.77, 0.79), 0.12, 0.52)
        M["iris_blue"] = M["iris_brown"]
    uniform = M["team"] if variant != "worker" else material("Overall", {"west": (0.72, 0.75, 0.8), "red": (0.27, 0.3, 0.22), "shadow": (0.44, 0.35, 0.24)}[faction], 0.0, 0.85)
    if variant == "worker":
        M["team"] = uniform   # Saum, Taschen, Manschetten in Arbeitskleidung, nicht in Teamfarbe
    return M, uniform

def build(faction, variant):
    reset()
    M, uniform = soldier_materials(faction, variant)
    body = build_body(uniform, M["boot"], faction, variant in ("inf","inf_at"))
    rig = build_rig()
    skin_to(rig, body)
    gear(faction, variant, rig, M)
    make_anims(rig, variant)
    # Größe für das Spiel
    rig.scale = (SCALE, SCALE, SCALE)
    out = os.path.join(root_dir, "models", "units", "%s_%s.glb" % (faction, variant))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=False, export_yup=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_skins=True, export_def_bones=False, export_vertex_color="ACTIVE")
    print("SOLDIER_OK", out)
    return rig

def preview(faction):
    rig = build(faction, "inf")
    rig.animation_data.action = bpy.data.actions["Walk"]
    bpy.context.scene.frame_set(7)
    bpy.ops.mesh.primitive_plane_add(size=10)
    g = bpy.context.active_object
    g.data.materials.append(material("Ground", (0.3, 0.32, 0.22), 0, 0.95))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(45), 0, math.radians(30))
    bpy.context.scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (-2.6, -3.6, 2.3)
    cam.rotation_euler = (Vector((0, 0, 1.1)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    sc = bpy.context.scene
    sc.camera = cam
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.45, 0.55, 0.7, 1)
    sc.world = w
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 900
    sc.render.resolution_y = 900
    sc.render.filepath = os.path.join(root_dir, "shots", "soldier_%s.png" % faction)
    os.makedirs(os.path.dirname(sc.render.filepath), exist_ok=True)
    bpy.ops.render.render(write_still=True)

if __name__ == "__main__":
    os.makedirs(os.path.join(root_dir, "models", "units"), exist_ok=True)
    for f in FACTIONS:
        for v in VARIANTS:
            build(f, v)
def anim_sheet(faction):
    """Seitenansicht mehrerer Bilder je Animation nach shots/anim/."""
    rig = build(faction, "inf")
    sc = bpy.context.scene
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 4
    sun.rotation_euler = (math.radians(45), 0, math.radians(60))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.location = (5.2, -1.6, 1.3)
    cam.rotation_euler = (Vector((0, 0, 1.1)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    sc.camera = cam
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.62, 0.7, 1)
    sc.world = w
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 300
    sc.render.resolution_y = 420
    out = os.path.join(root_dir, "shots", "anim")
    os.makedirs(out, exist_ok=True)
    for act, frames in (("Walk", [1, 4, 7, 10, 13, 16, 19, 22]), ("Shoot", [1, 3]), ("Die", [7, 15]), ("Idle", [1])):
        rig.animation_data.action = bpy.data.actions[act]
        for fr in frames:
            sc.frame_set(fr)
            sc.render.filepath = os.path.join(out, "%s_%02d.png" % (act, fr))
            bpy.ops.render.render(write_still=True)

if __name__ == "__main__":
    if "--sheet" in sys.argv:
        anim_sheet("west")
    elif "--preview" in sys.argv:
        for f in FACTIONS:
            preview(f)
