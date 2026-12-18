"""Zweigtexturen für Bäume und Sträucher: modelliert Zweige mit einzelnen Blättern und Nadeln und
rendert sie senkrecht von oben als Atlas (Farbe mit Durchsicht, Relief).

Aufruf: blender -b --factory-startup --python tools/blender/make_foliage.py -- models/vegetation
Ergebnis: zweige_albedo.png und zweige_normal.png, 4 x 2 Felder zu je 512 Pixeln.
Reihenfolge der Felder wie CELLS in scripts/tree_builder.gd. Der Zweigansatz liegt unten in der Mitte.
"""
import bpy, math, os, random, sys
from mathutils import Vector, Matrix

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
CELLS = ["spruce", "pine", "oak", "birch", "willow", "mangrove", "palm", "shrub"]
PX = 512
verts, faces, colors = [], [], []
rng = random.Random(7)


def add(points, tris, tint):
    base = len(verts)
    verts.extend(points)
    faces.extend([tuple(base + i for i in t) for t in tris])
    colors.extend(tint)


def shade(c, k):
    return tuple(max(0.0, min(1.0, v * k)) for v in c)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def leaf(root, yaw, length, outline, color, rib, roll=0.0, pitch=0.0, curl=0.16):
    """Blatt aus Querstreifen mit Mittelrippe, gefaltet und zur Spitze gebogen."""
    n = 9
    turn = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(pitch, 3, "X") @ Matrix.Rotation(roll, 3, "Y")
    pts, cols, tris = [], [], []
    for i in range(n + 1):
        t = i / n
        w = outline(t) * length
        z = -curl * length * t * t
        for s in (-1.0, -0.5, 0.0, 0.5, 1.0):
            vein = 0.5 + 0.5 * math.cos((t * 7.0 - abs(s) * 1.6) * math.tau)
            p = Vector((s * w, t * length + abs(s) * w * 0.25, z + abs(s) * w * 0.30 + 0.0022 * vein * (s != 0)))
            pts.append(turn @ p + root)
            c = mix(color, rib, 0.55 if s == 0.0 else 0.13 * vein)
            cols.append(shade(c, 1.0 - 0.16 * abs(s) + 0.10 * t))
    for i in range(n):
        for j in range(4):
            a = i * 5 + j
            tris.append((a, a + 1, a + 6, a + 5))
    add(pts, tris, cols)


def needle(root, direction, length, width, color):
    d = direction.normalized()
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 0.01 else Vector((1, 0, 0))
    roll = rng.uniform(-0.8, 0.8)
    side = side * math.cos(roll) + d.cross(side) * math.sin(roll)
    tip = root + d * length
    mid = root + d * length * 0.55
    add([root - side * width * 0.6, root + side * width * 0.6, mid + side * width, mid - side * width, tip],
        [(0, 1, 2, 3), (3, 2, 4)],
        [shade(color, 0.62)] * 2 + [color] * 2 + [shade(color, 1.22)])


def stick(a, b, ra, rb, color):
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(d)
    pts, tris = [], []
    for p, r in ((a, ra), (b, rb)):
        for k in range(5):
            ang = math.tau * k / 5
            pts.append(p + (side * math.cos(ang) + up * math.sin(ang)) * r)
    for k in range(5):
        tris.append((k, (k + 1) % 5, 5 + (k + 1) % 5, 5 + k))
    add(pts, tris, [shade(color, rng.uniform(0.8, 1.2)) for _ in pts])


def jitter(c, k=0.22):
    v = 1.0 + rng.uniform(-k, k)
    warm = rng.uniform(-0.12, 0.12)
    return (c[0] * v * (1.0 + warm), c[1] * v, c[2] * v * (1.0 - warm))


def at(origin, x, y, z=0.0):
    return origin + Vector((x, y, z))


def conifer(o, long_needles):
    wood = (0.16, 0.095, 0.055)
    if not long_needles:
        # Fichtenwedel: Hauptzweig mit fiedrigen Seitentrieben, dicht benadelt.
        dark, light = (0.030, 0.072, 0.034), (0.085, 0.155, 0.060)
        def shoot(a, b, r):
            stick(a, b, r, r * 0.5, wood)
            span = b - a
            n = int(span.length / 0.0040)
            for i in range(n):
                t = i / n
                p = a + span * t
                for s in (-1, 1):
                    ang = rng.uniform(0.60, 1.15) * s
                    d = Matrix.Rotation(ang, 3, "Z") @ span.normalized() + Vector((0, 0, rng.uniform(-0.25, 0.75)))
                    needle(p, d, rng.uniform(0.034, 0.050) * (1.0 - 0.3 * t), 0.0021, jitter(mix(dark, light, t * t)))
        tip = at(o, 0.015, 0.955)
        shoot(at(o, 0, 0.0), tip, 0.0085)
        for i in range(11):
            t = 0.06 + i * 0.078
            reach = 0.44 * math.sin(math.pi * min(1.0, 0.22 + t * 0.74)) ** 0.9
            for s in (-1, 1):
                a = at(o, 0.01 * t, t + rng.uniform(-0.02, 0.02), rng.uniform(-0.01, 0.01))
                far = reach * rng.uniform(0.62, 1.12)
                ang = rng.uniform(0.82, 1.0)
                end = a + Vector((s * math.sin(ang) * far, math.cos(ang) * far, rng.uniform(-0.05, 0.01)))
                end.x = o.x + max(-0.44, min(0.44, end.x - o.x))
                end.y = min(end.y, o.y + 0.93)
                shoot(a, end, 0.0045)
                for q in (0.45, 0.70):
                    b = a.lerp(end, q)
                    e2 = b + Matrix.Rotation(-s * 0.62 * (1 if q < 0.5 else -0.8), 3, "Z") @ (end - a) * 0.34
                    e2.x = o.x + max(-0.45, min(0.45, e2.x - o.x))
                    shoot(b, e2, 0.003)
    else:
        # Kiefer: Büschel langer Nadeln an wenigen kräftigen Trieben.
        dark, light = (0.050, 0.088, 0.036), (0.135, 0.190, 0.075)
        ends = [(0.0, 0.64), (-0.23, 0.50), (0.24, 0.54), (-0.13, 0.76), (0.15, 0.78), (-0.27, 0.28), (0.26, 0.30), (0.0, 0.42)]
        for k, (x, y) in enumerate(ends):
            a, b = at(o, 0, y * 0.30), at(o, x, y, 0.01 * k)
            stick(a, b, 0.010, 0.006, wood)
            axis = (b - a).normalized()
            for i in range(230):
                t = rng.random()
                p = a.lerp(b, 0.45 + 0.55 * t)
                ang = rng.uniform(-1.25, 1.25) * (1.15 - 0.45 * t)
                d = Matrix.Rotation(ang, 3, "Z") @ axis + Vector((0, 0, rng.uniform(-0.1, 0.8)))
                needle(p, d, rng.uniform(0.11, 0.17), 0.0019, jitter(mix(dark, light, rng.random() ** 1.5)))
        stick(at(o, 0, 0), at(o, 0, 0.25), 0.014, 0.010, wood)


OAK = lambda t: 0.30 * math.sin(math.pi * t ** 0.72) ** 0.8 * (0.80 + 0.26 * math.cos(t * 4.3 * math.tau)) + 0.008
BIRCH = lambda t: 0.36 * math.sin(math.pi * t ** 0.58) ** 1.15 * (1.0 + 0.06 * math.cos(t * 9 * math.tau)) + 0.006
WILLOW = lambda t: 0.085 * math.sin(math.pi * t ** 0.7) + 0.004
WAXY = lambda t: 0.23 * math.sin(math.pi * t ** 0.9) ** 0.8 + 0.006
OVAL = lambda t: 0.29 * math.sin(math.pi * t ** 0.75) + 0.006


def broadleaf(o, outline, size, per_twig, dark, light, rib, wood, twigs=7):
    """Lockerer Trieb: Seitenzweige mit wechselständigen Blättern, dazwischen viel Luft, Rand ausgefranst."""
    def spray(a, b, count, depth):
        stick(a, b, 0.0045, 0.0015, wood)
        axis = b - a
        base = -math.atan2(axis.x, axis.y)
        for i in range(count + 1):
            t = 0.22 + 0.78 * i / count
            s = 0 if i == count else (1 if i % 2 else -1)
            p = a.lerp(b, t) + Vector((0, 0, depth + 0.012 * rng.random()))
            yaw = base + s * rng.uniform(0.45, 1.15) + rng.uniform(-0.18, 0.18)
            length = size * rng.uniform(0.70, 1.15)
            tip = p + Vector((-math.sin(yaw), math.cos(yaw), 0)) * length
            if abs(tip.x - o.x) > 0.47 or tip.y > o.y + 0.97 or tip.y < o.y + 0.02:
                continue
            c = jitter(mix(dark, light, min(1.0, 0.15 + depth * 9.0 + 0.35 * rng.random())), 0.26)
            if rng.random() < 0.02:
                c = jitter((0.26, 0.22, 0.06))
            leaf(p, yaw, length, outline, c, rib, rng.uniform(-0.85, 0.85), rng.uniform(-0.5, 0.25))
    stick(at(o, 0, 0, -0.01), at(o, 0.01, 0.62, -0.01), 0.0085, 0.003, wood)
    for k in range(twigs):
        side = 0 if k == twigs - 1 else (1 if k % 2 else -1)
        y = 0.12 + 0.50 * k / (twigs - 1)
        ang = side * rng.uniform(0.62, 1.02)
        reach = (0.30 if side == 0 else rng.uniform(0.34, 0.50))
        a = at(o, 0.005, y)
        b = a + Vector((math.sin(ang) * reach, math.cos(ang) * reach, 0))
        depth = 0.015 + 0.07 * rng.random()
        spray(a, b, per_twig, depth)
        for q in (0.42, 0.66):
            r = a.lerp(b, q)
            turn = rng.choice((-1, 1)) * rng.uniform(0.55, 0.95)
            e = r + Matrix.Rotation(turn, 3, "Z") @ (b - a) * rng.uniform(0.36, 0.55)
            spray(r, e, max(3, per_twig // 2), depth * rng.uniform(0.2, 1.2))


def willow(o):
    wood = (0.21, 0.17, 0.07)
    for k in range(9):
        x = -0.36 + k * 0.09
        a = at(o, x * 0.35, 0.0)
        prev = a
        bottom = rng.uniform(0.78, 0.96)
        for seg in range(1, 13):
            t = seg / 12
            p = at(o, x * (0.35 + 0.65 * min(1.0, t * 1.8)) + 0.012 * math.sin(t * 7 + k), t * bottom, 0.01 * (k % 3))
            stick(prev, p, 0.0035, 0.003, wood)
            for s in (-1, 1):
                for q in (0.0, 0.5):
                    root = prev.lerp(p, q)
                    c = jitter(mix((0.085, 0.135, 0.045), (0.215, 0.285, 0.100), rng.random()))
                    length = rng.uniform(0.085, 0.125)
                    if root.y + length < o.y + 0.98:
                        leaf(root, s * rng.uniform(0.25, 0.75), length, WILLOW, c, (0.30, 0.36, 0.17),
                             rng.uniform(-0.8, 0.8), rng.uniform(-0.2, 0.3), 0.25)
            prev = p


def palm(o):
    rib = (0.28, 0.27, 0.10)
    prev = at(o, 0, 0)
    for i in range(1, 47):
        t = i / 47
        p = at(o, 0, t * 0.93, 0.02)
        stick(prev, p, 0.011 * (1.1 - t), 0.010 * (1.1 - t), rib)
        reach = 0.12 + 0.42 * math.sin(math.pi * min(1.0, 0.16 + t * 0.80)) ** 0.8
        for s in (-1, 1):
            c = jitter(mix((0.055, 0.125, 0.030), (0.150, 0.250, 0.065), 0.4 + 0.6 * rng.random()), 0.16)
            yaw = -s * (1.12 - 0.60 * t + rng.uniform(-0.06, 0.06))
            leaf(p, yaw, min(reach, 0.47 / max(0.3, abs(math.sin(yaw))), (0.965 - t * 0.93) / max(0.2, math.cos(yaw))), lambda u: 0.042 * math.sin(math.pi * min(1, 0.12 + u * 0.88)) + 0.002,
                 c, (0.24, 0.31, 0.12), s * rng.uniform(0.1, 0.7), 0.0, 0.05)
        prev = p


for index, name in enumerate(CELLS):
    origin = Vector((index % 4 + 0.5, index // 4 + 0.01, 0))
    bark = (0.13, 0.085, 0.05)
    if name in ("spruce", "pine"):
        conifer(origin, name == "pine")
    elif name == "oak":
        broadleaf(origin, OAK, 0.120, 9, (0.034, 0.066, 0.020), (0.105, 0.165, 0.048), (0.26, 0.31, 0.13), bark)
    elif name == "birch":
        broadleaf(origin, BIRCH, 0.072, 14, (0.050, 0.092, 0.026), (0.150, 0.220, 0.064), (0.33, 0.38, 0.15), (0.10, 0.06, 0.05), twigs=9)
    elif name == "mangrove":
        broadleaf(origin, WAXY, 0.125, 9, (0.028, 0.080, 0.030), (0.105, 0.200, 0.070), (0.22, 0.30, 0.12), bark)
    elif name == "shrub":
        broadleaf(origin, OVAL, 0.080, 12, (0.038, 0.068, 0.022), (0.112, 0.165, 0.055), (0.25, 0.29, 0.13), bark, twigs=9)
    elif name == "willow":
        willow(origin)
    else:
        palm(origin)
print("Punkte", len(verts))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
mesh = bpy.data.meshes.new("Zweige")
mesh.from_pydata(verts, [], faces)
layer = mesh.color_attributes.new("Farbe", "FLOAT_COLOR", "POINT")
layer.data.foreach_set("color", [v for c in colors for v in (*c, 1.0)])
ob = bpy.data.objects.new("Zweige", mesh)
scene.collection.objects.link(ob)

mat = bpy.data.materials.new("Zweige")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
emit = nt.nodes.new("ShaderNodeEmission")
attr = nt.nodes.new("ShaderNodeAttribute")
attr.attribute_name = "Farbe"
ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
ao.inputs["Distance"].default_value = 0.06
ao.samples = 8
ramp = nt.nodes.new("ShaderNodeMapRange")
ramp.inputs["To Min"].default_value = 0.30
scale = nt.nodes.new("ShaderNodeVectorMath")
scale.operation = "SCALE"
nt.links.new(ao.outputs["AO"], ramp.inputs["Value"])
nt.links.new(attr.outputs["Color"], scale.inputs[0])
nt.links.new(ramp.outputs["Result"], scale.inputs["Scale"])
nt.links.new(scale.outputs[0], emit.inputs["Color"])
nt.links.new(emit.outputs[0], out.inputs["Surface"])
mesh.materials.append(mat)

cam = bpy.data.cameras.new("Oben")
cam.type = "ORTHO"
cam.ortho_scale = 4.0
eye = bpy.data.objects.new("Oben", cam)
eye.location = (2.0, 1.0, 5.0)
scene.collection.objects.link(eye)
scene.camera = eye
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 48
scene.cycles.use_denoising = False
scene.render.film_transparent = True
scene.render.resolution_x = PX * 4
scene.render.resolution_y = PX * 2
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.render.filepath = OUT + "/zweige_albedo.png"
bpy.ops.render.render(write_still=True)

# Relief: Flächenrichtung zur Kamera gewendet, 0..1 gepackt.
geo = nt.nodes.new("ShaderNodeNewGeometry")
half = nt.nodes.new("ShaderNodeVectorMath")
half.operation = "MULTIPLY_ADD"
half.inputs[1].default_value = (0.5, 0.5, 0.5)
half.inputs[2].default_value = (0.5, 0.5, 0.5)
nt.links.new(geo.outputs["Normal"], half.inputs[0])
nt.links.new(half.outputs[0], emit.inputs["Color"])
world = bpy.data.worlds.new("Flach")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 1.0, 1.0)
scene.render.film_transparent = False
scene.render.image_settings.color_mode = "RGB"
scene.view_settings.view_transform = "Raw"
scene.cycles.samples = 16
scene.render.filepath = OUT + "/zweige_normal.png"
bpy.ops.render.render(write_still=True)
