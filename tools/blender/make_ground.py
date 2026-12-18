"""Kachelbare Bodentexturen von oben: Grasnarbe, Waldboden, Erde mit Steinen.
Modelliert Halme, Blätter, Nadeln, Zweige und Kiesel einzeln und rendert Farbe und Relief.

Aufruf: blender -b --factory-startup --python tools/blender/make_ground.py -- models/ground
Ergebnis: boden_<name>_albedo.png und boden_<name>_normal.png, 1024 Pixel für 2,4 m.
"""
import bpy, math, os, random, sys
from mathutils import Vector, Matrix, noise

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
SIZE, PX = 2.4, 1024
rng = random.Random(11)


class Tile:
    def __init__(self):
        self.verts, self.faces, self.colors = [], [], []

    def add(self, points, faces, colors):
        """Körper am Rand doppelt setzen, damit die Kachel nahtlos bleibt."""
        xs, ys = [p[0] for p in points], [p[1] for p in points]
        for ox in (-SIZE, 0, SIZE):
            for oy in (-SIZE, 0, SIZE):
                if max(xs) + ox < 0 or min(xs) + ox > SIZE or max(ys) + oy < 0 or min(ys) + oy > SIZE:
                    continue
                base = len(self.verts)
                self.verts.extend((p[0] + ox, p[1] + oy, p[2]) for p in points)
                self.faces.extend(tuple(base + i for i in f) for f in faces)
                self.colors.extend(colors)


def wrap(x, y, f, seed=0.0):
    """Rauschen, das sich nach SIZE wiederholt: vier versetzte Felder, am Rand ineinander geblendet."""
    u, v = x / SIZE, y / SIZE
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    total = power = 0.0
    for dx, wx in ((0.0, 1 - u), (SIZE, u)):
        for dy, wy in ((0.0, 1 - v), (SIZE, v)):
            w = wx * wy
            p = Vector(((x - dx) * f, (y - dy) * f, seed * 3.7 + 0.5))
            total += w * (noise.noise(p) * 0.7 + noise.noise(p * 2.1) * 0.3)
            power += w * w
    return total / math.sqrt(power)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def vary(c, k=0.22, hue=0.10):
    v, w = 1.0 + rng.uniform(-k, k), rng.uniform(-hue, hue)
    return (c[0] * v * (1 + w), c[1] * v, c[2] * v * (1 - w))


def ground(tile, low, high, rough, n=240):
    pts, cols, faces = [], [], []
    for j in range(n + 1):
        for i in range(n + 1):
            x, y = i / n * SIZE, j / n * SIZE
            h = wrap(x, y, 2.2) * 0.6 + wrap(x, y, 9.0, 3.0) * 0.4
            f = wrap(x, y, 34.0, 7.0)
            pts.append((x, y, (h * 0.035 + f * 0.010) * rough))
            cols.append(mix(low, high, 0.5 + h * 0.8 + f * 0.6))
    for j in range(n):
        for i in range(n):
            a = j * (n + 1) + i
            faces.append((a, a + 1, a + n + 2, a + n + 1))
    base = len(tile.verts)
    tile.verts.extend(pts)
    tile.colors.extend(cols)
    tile.faces.extend(tuple(base + i for i in f) for f in faces)


def blade(tile, x, y, yaw, length, width, color, z=0.0, lift=0.75):
    d, s = Vector((math.cos(yaw), math.sin(yaw), 0)), Vector((-math.sin(yaw), math.cos(yaw), 0))
    sway = rng.uniform(-0.35, 0.35)
    pts, cols = [], []
    for i in range(5):
        t = i / 4
        c = Vector((x, y, z)) + d * length * t * (0.55 + 0.45 * t) + s * sway * length * t * t
        c.z += length * lift * math.sin(min(1.0, t * 1.15) * math.pi * 0.62)
        w = width * (1.0 - t ** 1.8) + 0.0004
        pts += [c - s * w, c + s * w + Vector((0, 0, w * 0.8))]
        cols += [mix(tuple(v * 0.45 for v in color), tuple(v * 1.15 for v in color), t)] * 2
    tile.add(pts, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(4)], cols)


def litter(tile, x, y, yaw, length, width, color, z):
    d, s = Vector((math.cos(yaw), math.sin(yaw), 0)), Vector((-math.sin(yaw), math.cos(yaw), 0))
    tilt, curl = rng.uniform(-0.3, 0.3), rng.uniform(-0.5, 0.5)
    pts, cols, faces = [], [], []
    for i in range(7):
        t = i / 6
        w = width * math.sin(math.pi * min(1.0, 0.04 + t * 0.95)) ** 0.8 * (1.0 + 0.22 * math.cos(t * 19.0))
        for k in (-1, 0, 1):
            p = Vector((x, y, z)) + d * length * t + s * w * k
            p.z += tilt * w * k + abs(k) * w * 0.35 + curl * length * (t - 0.5) ** 2 + 0.006
            pts.append(p)
            cols.append(mix(color, (0.30, 0.23, 0.14), 0.35) if k == 0 else tuple(v * rng.uniform(0.85, 1.1) for v in color))
    for i in range(6):
        for k in range(2):
            a = i * 3 + k
            faces.append((a, a + 1, a + 4, a + 3))
    tile.add(pts, faces, cols)


def stone(tile, x, y, r, color, sink=0.35):
    pts, cols, faces = [], [], []
    turn = Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z")
    ax, ay, az = rng.uniform(0.75, 1.25), rng.uniform(0.7, 1.1), rng.uniform(0.45, 0.8)
    seed = Vector((rng.uniform(0, 90), rng.uniform(0, 90), 0))
    rings, seg = (6, 10) if r > 0.02 else (3, 6)
    for j in range(rings + 1):
        v = j / rings * math.pi * 0.62
        for i in range(seg):
            u = i / seg * math.tau
            n = Vector((math.sin(v) * math.cos(u), math.sin(v) * math.sin(u), math.cos(v)))
            k = 1.0 + 0.30 * noise.noise(n * 1.6 + seed)
            p = turn @ Vector((n.x * ax, n.y * ay, n.z * az)) * r * k
            pts.append((x + p.x, y + p.y, p.z - r * az * sink))
            cols.append(tuple(c * (0.8 + 0.35 * n.z + 0.35 * noise.noise(n * 5.0 + seed)) for c in color))
    for j in range(rings):
        for i in range(seg):
            a, b = j * seg + i, j * seg + (i + 1) % seg
            faces.append((a, a + seg, b + seg, b))
    tile.add(pts, faces, cols)


def twig(tile, x, y, yaw, length, r, color):
    a = Vector((x, y, r + 0.008))
    for part in range(4):
        yaw += rng.uniform(-0.3, 0.3)
        b = a + Vector((math.cos(yaw), math.sin(yaw), rng.uniform(-0.05, 0.05))) * length / 4
        s = Vector((-math.sin(yaw), math.cos(yaw), 0))
        pts = []
        for p, rr in ((a, r), (b, r * 0.86)):
            for k in range(6):
                ang = k / 6 * math.tau
                pts.append(p + s * math.cos(ang) * rr + Vector((0, 0, math.sin(ang) * rr)))
        tile.add(pts, [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)], [vary(color, 0.15) for _ in pts])
        r *= 0.86
        a = b


def place():
    return rng.uniform(0, SIZE), rng.uniform(0, SIZE)


def turf():
    t = Tile()
    ground(t, (0.030, 0.026, 0.014), (0.075, 0.062, 0.032), 0.8)
    fresh, pale, straw = (0.075, 0.130, 0.026), (0.150, 0.200, 0.050), (0.300, 0.255, 0.110)
    for i in range(15000):
        x, y = place()
        patch = wrap(x, y, 2.6, 2.0)
        thick = 0.5 + wrap(x, y, 6.0, 9.0) * 1.1
        if rng.random() > 0.42 + thick * 0.7:
            continue
        color = mix(fresh, pale, 0.45 + patch * 1.1 + rng.uniform(-0.3, 0.3))
        if rng.random() < 0.10:
            color = mix(color, straw, rng.uniform(0.5, 1.0))
        blade(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.045, 0.105) * (0.8 + 0.4 * thick), rng.uniform(0.0016, 0.0030), vary(color))
    for i in range(130):   # Klee und kleine Kräuter in Nestern
        x, y = place()
        if wrap(x, y, 3.4, 5.0) < 0.06:
            continue
        for k in range(9):
            px, py, a = x + rng.gauss(0, 0.035), y + rng.gauss(0, 0.035), rng.uniform(0, math.tau)
            for m in range(3):
                litter(t, px, py, a + m * math.tau / 3, 0.016, 0.008, vary((0.060, 0.125, 0.030)), 0.045)
    return t


def forest():
    t = Tile()
    ground(t, (0.022, 0.015, 0.009), (0.070, 0.046, 0.026), 1.3)
    for i in range(6500):   # Nadeln
        x, y = place()
        blade(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.02, 0.05), 0.0010, vary((0.170, 0.092, 0.040), 0.35), 0.008, 0.06)
    for i in range(1500):
        x, y = place()
        c = rng.choice([(0.150, 0.085, 0.038), (0.205, 0.130, 0.058), (0.105, 0.060, 0.030), (0.235, 0.165, 0.070), (0.085, 0.085, 0.030)])
        litter(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.045, 0.090), rng.uniform(0.013, 0.024), vary(c, 0.25), rng.uniform(0.005, 0.030))
    for i in range(7500):   # Moospolster
        x, y = place()
        m = wrap(x, y, 2.4, 4.0)
        if m > 0.10:
            blade(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.010, 0.022), 0.0024, vary(mix((0.050, 0.085, 0.018), (0.115, 0.150, 0.035), rng.random())), 0.012 + m * 0.06, 0.9)
    for i in range(34):
        x, y = place()
        twig(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.10, 0.42), rng.uniform(0.003, 0.0075), (0.115, 0.080, 0.052))
    for i in range(24):
        stone(t, *place(), rng.uniform(0.012, 0.035), vary((0.150, 0.140, 0.120)))
    return t


def soil():
    t = Tile()
    ground(t, (0.085, 0.058, 0.036), (0.215, 0.155, 0.098), 1.7, 360)
    for i in range(2600):   # Krümel
        stone(t, *place(), rng.uniform(0.004, 0.013), vary((0.150, 0.105, 0.066), 0.35), 0.2)
    for i in range(620):
        x, y = place()
        if wrap(x, y, 2.8, 6.0) > -0.12:
            stone(t, x, y, 0.011 + 0.034 * rng.random() ** 3, vary(rng.choice([(0.235, 0.215, 0.185), (0.170, 0.155, 0.140), (0.285, 0.235, 0.170)]), 0.25))
    for i in range(520):
        x, y = place()
        if wrap(x, y, 3.6, 1.0) > 0.12:
            blade(t, x, y, rng.uniform(0, math.tau), rng.uniform(0.04, 0.09), 0.0018, vary((0.270, 0.225, 0.105), 0.3), 0.0, 0.35)
    for i in range(9):
        twig(t, *place(), rng.uniform(0, math.tau), rng.uniform(0.08, 0.22), 0.003, (0.140, 0.100, 0.066))
    return t


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.use_denoising = False
scene.render.resolution_x = scene.render.resolution_y = PX
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
cam = bpy.data.cameras.new("Oben")
cam.type = "ORTHO"
cam.ortho_scale = SIZE
eye = bpy.data.objects.new("Oben", cam)
eye.location = (SIZE / 2, SIZE / 2, 3.0)
scene.collection.objects.link(eye)
scene.camera = eye

mat = bpy.data.materials.new("Boden")
nt = mat.node_tree
nt.nodes.clear()
node = nt.nodes.new
out, emit, attr = node("ShaderNodeOutputMaterial"), node("ShaderNodeEmission"), node("ShaderNodeAttribute")
attr.attribute_name = "Farbe"
ao, ramp, scale = node("ShaderNodeAmbientOcclusion"), node("ShaderNodeMapRange"), node("ShaderNodeVectorMath")
ao.inputs["Distance"].default_value = 0.05
ao.samples = 8
ramp.inputs["To Min"].default_value = 0.22
scale.operation = "SCALE"
geo, pack = node("ShaderNodeNewGeometry"), node("ShaderNodeVectorMath")
pack.operation = "MULTIPLY_ADD"
pack.inputs[1].default_value = pack.inputs[2].default_value = (0.5, 0.5, 0.5)
nt.links.new(ao.outputs["AO"], ramp.inputs["Value"])
nt.links.new(attr.outputs["Color"], scale.inputs[0])
nt.links.new(ramp.outputs["Result"], scale.inputs["Scale"])
nt.links.new(geo.outputs["Normal"], pack.inputs[0])
nt.links.new(emit.outputs[0], out.inputs["Surface"])

for name, build in (("gras", turf), ("wald", forest), ("erde", soil)):
    tile = build()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(tile.verts, [], tile.faces)
    layer = mesh.color_attributes.new("Farbe", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", [max(0.0, v) for c in tile.colors for v in (*c, 1.0)])
    mesh.shade_smooth()
    mesh.materials.append(mat)
    ob = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(ob)
    print(name, len(tile.verts))
    for kind, source, view, samples in (("albedo", scale, "Standard", 32), ("normal", pack, "Raw", 16)):
        nt.links.new(source.outputs[0], emit.inputs["Color"])
        scene.view_settings.view_transform = view
        scene.cycles.samples = samples
        scene.render.filepath = os.path.join(OUT, "boden_%s_%s.png" % (name, kind))
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob)
