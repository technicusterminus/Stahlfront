"""Automatischer Detail-Durchgang für Gebäude (mehr Gliederung, mehr Tiefe).

Läuft vor dem Zusammenführen über alle Teile eines Gebäudes und ergänzt an jedem quaderförmigen Baukörper
(Wandmaterial, steht am Boden, mindestens 1,4 × 1,4 × 1,0 m), was echte Gebäude gliedert – jeweils nur dort,
wo noch nichts anderes sitzt:
  • Sockel und Attika mit Abdeckung (West: Metallblende, Rot: Betonsockel und Brüstung),
  • Fenster: Sturz, seitliche Rahmen, Sprossen,
  • Fallrohre mit Schellen und Auslauf an den Ecken,
  • Dachaufbauten (Lüfter, Klimageräte, Luken, Oberlichter, Kamine, Fässer, Planenbündel …),
  • Wanddetails (Lüftungsgitter, Schaltkästen mit Leitung, Wandleuchten).
Die Schattenfront bekommt statt Sockel und Attika improvisierte Dinge (Fässer, Kisten, Planen, Seile).

Aufruf:  import sf_detail as D;  D.detail_pass(P, "red", seed="red_power")
"""
import bpy, math, os, random
from mathutils import Vector
import sf_common as S

WALL_KEYS = ("Brick", "Concrete", "Panel", "White", "Tin", "Wood", "Plank", "Bunker", "Hull")
SKIP_NAMES = ("cut", "Slab", "Yard", "Pad", "Apron", "Runway", "Plinth", "Crate", "Cont", "Pile", "Coal",
              "Rock", "Ground", "Road", "Water", "Pier", "Deck", "Tarp", "Tent", "Flag")


# ------------------------------------------------------------------ Materialien je Fraktion

def _mats(fac):
    M = S.material
    common = dict(
        dark=M("Dark", (0.03, 0.03, 0.035), 0.3, 0.7, 0.2, 0.3),
        steel=M("Steel", (0.42, 0.43, 0.46), 0.85, 0.35, 0.5, 0.4),
        glass=M("Glass", (0.07, 0.12, 0.17), 0.9, 0.05, 0.0, 0.15),
        lamp=M("LightWhite", (1.0, 0.95, 0.8), 0.0, 0.3, 0.0, 0.0, 8.0),
        rust=M("Rust", (0.4, 0.2, 0.09), 0.5, 0.75, 0.8, 0.8),
    )
    if fac == "west":
        common.update(
            plinth=M("PanelGrey", (0.36, 0.38, 0.42), 0.55, 0.38, 0.5, 0.4),
            cap=M("Steel", (0.42, 0.43, 0.46), 0.85, 0.35, 0.5, 0.4),
            unit=M("PanelWhite", (0.8, 0.82, 0.84), 0.2, 0.42, 0.45, 0.45),
            pipe=M("PanelGrey", (0.36, 0.38, 0.42), 0.55, 0.38, 0.5, 0.4),
            lintel=M("PanelGrey", (0.36, 0.38, 0.42), 0.55, 0.38, 0.5, 0.4),
            accent=M("LightCyan", (0.4, 0.85, 1.0), 0.0, 0.3, 0.0, 0.0, 4.0),
        )
    elif fac == "red":
        common.update(
            plinth=M("ConcreteDark", (0.3, 0.28, 0.26), 0.0, 0.9, 0.3, 0.8),
            cap=M("ConcreteDark", (0.3, 0.28, 0.26), 0.0, 0.9, 0.3, 0.8),
            unit=M("Steel", (0.42, 0.43, 0.46), 0.85, 0.35, 0.5, 0.4),
            pipe=M("SteelDark", (0.2, 0.2, 0.21), 0.8, 0.45, 0.6, 0.6),
            lintel=M("Concrete", (0.5, 0.47, 0.43), 0.0, 0.88, 0.35, 0.8),
            brick=M("Brick", (0.5, 0.27, 0.2), 0.0, 0.9, 0.4, 0.8),
            accent=M("LightRed", (1.0, 0.12, 0.06), 0.0, 0.3, 0.0, 0.0, 6.0),
        )
    else:
        common.update(
            plinth=None, cap=None,
            unit=M("Tin", (0.55, 0.52, 0.47), 0.7, 0.6, 0.6, 0.7),
            pipe=M("Rust", (0.4, 0.2, 0.09), 0.5, 0.75, 0.8, 0.8),
            lintel=M("WoodLight", (0.55, 0.42, 0.25), 0.0, 0.9, 0.3, 0.8),
            wood=M("Wood", (0.4, 0.28, 0.16), 0.0, 0.9, 0.3, 0.8),
            canvas=M("Canvas", (0.5, 0.45, 0.3), 0.0, 0.95, 0.2, 0.6),
            olive=M("OliveDrum", (0.28, 0.32, 0.2), 0.4, 0.7, 0.6, 0.7),
            rope=M("Rope", (0.55, 0.47, 0.32), 0.0, 0.95, 0.2, 0.5),
        )
    return common


# ------------------------------------------------------------------ Teile vermessen

class Box:
    __slots__ = ("mn", "mx", "ob")

    def __init__(self, mn, mx, ob=None):
        self.mn, self.mx, self.ob = Vector(mn), Vector(mx), ob

    def hits(self, o, pad=0.0):
        return (self.mn.x - pad < o.mx.x and self.mx.x + pad > o.mn.x and self.mn.y - pad < o.mx.y and
                self.mx.y + pad > o.mn.y and self.mn.z - pad < o.mx.z and self.mx.z + pad > o.mn.z)

    def xy_overlap(self, o):
        w = min(self.mx.x, o.mx.x) - max(self.mn.x, o.mn.x)
        d = min(self.mx.y, o.mx.y) - max(self.mn.y, o.mn.y)
        return max(0.0, w) * max(0.0, d)


def _bounds(ob):
    mw = ob.matrix_world
    cs = [mw @ Vector(c) for c in ob.bound_box]
    return Box((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)),
               (max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)), ob)


def _key(ob):
    if ob.type != "MESH" or not ob.data.materials or ob.data.materials[0] is None:
        return ""
    return ob.data.materials[0].name


def _boxlike(ob):
    """Quader (auch mit ausgeschnittenen Fenstern): fast alle Flächen achsparallel."""
    me = ob.data
    if len(me.polygons) == 0:
        return False
    rot = ob.matrix_world.to_3x3()
    tot = 0.0
    ok = 0.0
    for p in me.polygons:
        n = (rot @ p.normal).normalized()
        a = p.area
        tot += a
        if max(abs(n.x), abs(n.y), abs(n.z)) > 0.995:
            ok += a
    return tot > 0 and ok / tot > 0.93


# ------------------------------------------------------------------ Durchgang

class _Ctx:
    def __init__(self, P, fac, seed):
        self.P, self.fac = P, fac
        self.m = _mats(fac)
        self.rng = random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(seed or fac)))
        bpy.context.view_layer.update()
        self.boxes = [_bounds(o) for o in P if o.type == "MESH"]
        self.orig = {o.ob for o in self.boxes}
        self.added = 0

    def free(self, b, pad=0.03, ignore=None):
        for o in self.boxes:
            if o.ob is not None and o.ob is ignore:
                continue
            if b.hits(o, pad):
                return False
        return True

    def put(self, ob):
        self.P.append(ob)
        bpy.context.view_layer.update()
        self.boxes.append(_bounds(ob))
        self.added += 1
        return ob

    def box(self, name, size, loc, mat, bevel=0.015, rot=(0, 0, 0)):
        return self.put(S.box(name, size, loc, mat, bevel, rot=rot))

    def cyl(self, name, r, depth, loc, mat, verts=10, rot=(0, 0, 0), r2=None):
        return self.put(S.cyl(name, r, depth, loc, mat, verts, rot=rot, r2=r2))


def detail_pass(P, fac, seed=None, roof=True, walls=True, windows=True, pipes=True, base=True, half=None, dock=False):
    """Ergänzt Gliederung an allen erkannten Baukörpern. Gibt die Zahl neuer Teile zurück."""
    c = _Ctx(P, fac, seed)
    c.half = half     # halbe Baufläche in Metern: Hofkram bleibt innerhalb
    c.dock = dock     # Häfen: kein Hofkram, der Umriss reicht mit dem Steg über das Wasser
    bodies = []
    dbg = bool(os.environ.get("SF_DETAILDBG"))
    for b in list(c.boxes):
        ob = b.ob
        k = _key(ob)
        w, d, h = b.mx.x - b.mn.x, b.mx.y - b.mn.y, b.mx.z - b.mn.z
        if dbg and w * d > 2.0 and h > 0.8:
            print("DBG %-14s mat=%-14s %.1fx%.1fx%.1f z0=%.2f box=%s" % (ob.name[:14], k[:14], w, d, h, b.mn.z,
                                                                         _boxlike(ob)))
        if not k.startswith(WALL_KEYS) or ob.name.startswith(SKIP_NAMES):
            continue
        if w < 1.4 or d < 1.4 or h < 1.0 or b.mn.z > 0.8:
            continue
        if not _boxlike(ob):
            continue
        bodies.append(b)
    for b in bodies:
        roofed = _roof_parts(c, b)
        slab = _roof_slab(c, b) if roofed else None
        if base:
            _plinth(c, b)
            if not roofed:
                _parapet(c, b)
        if windows:
            _window_trims(c, b)
        if pipes and b.mx.z - b.mn.z >= 1.6:
            _downpipes(c, b)
        if walls:
            _wall_items(c, b)
            if b.mx.z - b.mn.z >= 2.0:
                _ladder(c, b, slab if slab is not None else b.mx.z)
            if c.fac != "shadow":
                _conduit(c, b)
            _sign(c, b)
        if roof and not roofed:
            _roof_items(c, b)
        elif roof and slab is not None:
            _roof_items(c, b, slab)
    if walls and not os.environ.get("SF_NORAY"):
        import sf_raydetail as RD
        RD.ray_pass(c, bodies)
    if walls:
        _yard_items(c)
    return c.added


def _roof_slab(c, b):
    """Flache, waagrechte Platte (Gesims, Dachplatte), die den Körper ganz bedeckt: ihre Oberkante ist das Dach."""
    area = (b.mx.x - b.mn.x) * (b.mx.y - b.mn.y)
    best = None
    for o in c.boxes:
        if o.ob is b.ob or o.ob is None:
            continue
        if not (b.mx.z - 0.35 <= o.mn.z <= b.mx.z + 0.3) or o.mx.z - o.mn.z > 0.45:
            continue
        r = o.ob.rotation_euler
        if abs(r.x) > 0.01 or abs(r.y) > 0.01:
            continue
        if b.xy_overlap(o) >= area * 0.9 and (best is None or o.mx.z > best):
            best = o.mx.z
    return best


def _roof_parts(c, b):
    """Liegt bereits ein Dach (geneigt, Gesims, Aufbau über die halbe Fläche) auf dem Körper?"""
    top = b.mx.z
    area = (b.mx.x - b.mn.x) * (b.mx.y - b.mn.y)
    cover = 0.0
    for o in c.boxes:
        if o.ob is b.ob:
            continue
        if top - 0.35 <= o.mn.z <= top + 0.9 and o.mx.z > top + 0.02:
            cover += b.xy_overlap(o)
    return cover > area * 0.45


def _plinth(c, b):
    mat = c.m["plinth"]
    if mat is None:
        return
    w, d = b.mx.x - b.mn.x, b.mx.y - b.mn.y
    area = w * d
    for o in c.boxes:   # vorhandener Sockel?
        if o.ob is b.ob:
            continue
        if o.mn.z <= b.mn.z + 0.25 and o.mx.z <= b.mn.z + 0.9 and b.xy_overlap(o) > area * 0.8 \
                and (o.mx.x - o.mn.x) >= w - 0.02 and (o.mx.y - o.mn.y) >= d - 0.02 and o.mx.z > b.mn.z + 0.05:
            return
    hgt = 0.34 if c.fac == "red" else 0.26
    z0 = max(b.mn.z, 0.0)
    c.box("Sockel", (w + 0.09, d + 0.09, hgt), ((b.mn.x + b.mx.x) / 2, (b.mn.y + b.mx.y) / 2, z0 + hgt / 2), mat, 0.02)


def _parapet(c, b):
    mat = c.m["cap"]
    if mat is None:
        return
    w, d, top = b.mx.x - b.mn.x, b.mx.y - b.mn.y, b.mx.z
    cx, cy = (b.mn.x + b.mx.x) / 2, (b.mn.y + b.mx.y) / 2
    body_mat = b.ob.data.materials[0]
    ph = 0.32 if c.fac == "red" else 0.2
    t = 0.14
    probe = Box((b.mn.x + 0.05, b.mn.y + 0.05, top + 0.02), (b.mx.x - 0.05, b.mx.y - 0.05, top + ph))
    if not c.free(probe, 0.0, ignore=b.ob):
        # etwas sitzt schon am Dachrand: nur eine flache Abdeckung
        c.box("Abdeckung", (w + 0.1, d + 0.1, 0.07), (cx, cy, top + 0.035), mat, 0.01)
        return
    for (sx, sy, sw, sd) in ((cx, b.mn.y + t / 2, w, t), (cx, b.mx.y - t / 2, w, t),
                             (b.mn.x + t / 2, cy, t, d - 2 * t), (b.mx.x - t / 2, cy, t, d - 2 * t)):
        c.box("Attika", (sw, sd, ph), (sx, sy, top + ph / 2), body_mat, 0.01)
    c.box("Abdeckung", (w + 0.08, d + 0.08, 0.06), (cx, cy, top + ph + 0.03), mat, 0.008) if False else None
    for (sx, sy, sw, sd) in ((cx, b.mn.y + t / 2, w + 0.08, t + 0.08), (cx, b.mx.y - t / 2, w + 0.08, t + 0.08),
                             (b.mn.x + t / 2, cy, t + 0.08, d - 2 * t), (b.mx.x - t / 2, cy, t + 0.08, d - 2 * t)):
        c.box("Abdeckung", (sw, sd, 0.06), (sx, sy, top + ph + 0.03), mat, 0.008)
    # Dachhaut innerhalb der Brüstung etwas dunkler: Kiesbett / Dachbahn
    roofm = S.material("RoofFelt", (0.16, 0.16, 0.16), 0.0, 0.95, 0.2, 0.9) if c.fac == "red" else \
        S.material("RoofMembrane", (0.55, 0.57, 0.6), 0.1, 0.8, 0.3, 0.6)
    c.box("Dachhaut", (w - 2 * t, d - 2 * t, 0.03), (cx, cy, top + 0.015), roofm, 0.0)


def _faces(b):
    """(Name, Normale, Mitte der Fläche, Breite entlang, Achse entlang)."""
    cx, cy = (b.mn.x + b.mx.x) / 2, (b.mn.y + b.mx.y) / 2
    return [("-y", Vector((0, -1, 0)), Vector((cx, b.mn.y, 0)), b.mx.x - b.mn.x, "x"),
            ("+y", Vector((0, 1, 0)), Vector((cx, b.mx.y, 0)), b.mx.x - b.mn.x, "x"),
            ("-x", Vector((-1, 0, 0)), Vector((b.mn.x, cy, 0)), b.mx.y - b.mn.y, "y"),
            ("+x", Vector((1, 0, 0)), Vector((b.mx.x, cy, 0)), b.mx.y - b.mn.y, "y")]


def _window_trims(c, b):
    """Sturz, seitliche Rahmen und Sprossen an Fensterscheiben, die in dieser Wand sitzen."""
    lintel_m = c.m["lintel"]
    frame_m = c.m["steel"] if c.fac != "shadow" else c.m["lintel"]
    for o in list(c.boxes):
        ob = o.ob
        if ob is None or not ob.name.startswith("Pane"):
            continue
        if not (b.mn.x - 0.3 < (o.mn.x + o.mx.x) / 2 < b.mx.x + 0.3 and b.mn.y - 0.3 < (o.mn.y + o.mx.y) / 2 < b.mx.y + 0.3
                and b.mn.z < (o.mn.z + o.mx.z) / 2 < b.mx.z):
            continue
        px, py, pz = (o.mn.x + o.mx.x) / 2, (o.mn.y + o.mx.y) / 2, (o.mn.z + o.mx.z) / 2
        ph = o.mx.z - o.mn.z
        if (o.mx.x - o.mn.x) >= (o.mx.y - o.mn.y):     # Scheibe in x-Richtung: Wand vorne oder hinten
            pw = o.mx.x - o.mn.x
            face_y = b.mn.y if abs(py - b.mn.y) < abs(py - b.mx.y) else b.mx.y
            out = -1 if face_y == b.mn.y else 1
            if abs(py - face_y) > 0.45:
                continue
            ly = face_y + out * 0.05
            lint = Box((px - pw / 2 - 0.12, ly - 0.06, pz + ph / 2 + 0.03), (px + pw / 2 + 0.12, ly + 0.06, pz + ph / 2 + 0.2))
            if c.free(lint, 0.0, ignore=b.ob):
                c.box("Sturz", (pw + 0.24, 0.12, 0.15), (px, ly, pz + ph / 2 + 0.115), lintel_m, 0.01)
            for sx in (-1, 1):
                c.box("Rahmen", (0.05, 0.05, ph), (px + sx * (pw / 2 - 0.02), py + out * 0.02, pz), frame_m, 0.0)
            if pw > 0.75:
                c.box("Sprosse", (0.035, 0.035, ph), (px, py + out * 0.025, pz), frame_m, 0.0)
            if ph > 0.95:
                c.box("Sprosse", (pw, 0.035, 0.035), (px, py + out * 0.025, pz + ph * 0.12), frame_m, 0.0)
        else:
            pw = o.mx.y - o.mn.y
            face_x = b.mn.x if abs(px - b.mn.x) < abs(px - b.mx.x) else b.mx.x
            out = -1 if face_x == b.mn.x else 1
            if abs(px - face_x) > 0.45:
                continue
            lx = face_x + out * 0.05
            lint = Box((lx - 0.06, py - pw / 2 - 0.12, pz + ph / 2 + 0.03), (lx + 0.06, py + pw / 2 + 0.12, pz + ph / 2 + 0.2))
            if c.free(lint, 0.0, ignore=b.ob):
                c.box("Sturz", (0.12, pw + 0.24, 0.15), (lx, py, pz + ph / 2 + 0.115), lintel_m, 0.01)
            for sy in (-1, 1):
                c.box("Rahmen", (0.05, 0.05, ph), (px + out * 0.02, py + sy * (pw / 2 - 0.02), pz), frame_m, 0.0)
            if pw > 0.75:
                c.box("Sprosse", (0.035, 0.035, ph), (px + out * 0.025, py, pz), frame_m, 0.0)
            if ph > 0.95:
                c.box("Sprosse", (0.035, pw, 0.035), (px + out * 0.025, py, pz + ph * 0.12), frame_m, 0.0)


def _downpipes(c, b):
    """Fallrohr an zwei Ecken (hinten links, vorne rechts), mit Schellen, Speier oben und Auslauf unten."""
    pm = c.m["pipe"]
    top, z0 = b.mx.z, max(b.mn.z, 0.0)
    r = 0.055
    corners = [(b.mn.x + 0.2, b.mx.y + r + 0.03, (0, 1)), (b.mx.x - 0.2, b.mn.y - r - 0.03, (0, -1)),
               (b.mx.x + r + 0.03, b.mx.y - 0.2, (1, 0)), (b.mn.x - r - 0.03, b.mn.y + 0.2, (-1, 0))]
    done = 0
    for (x, y, n) in corners:
        if done >= 2:
            break
        probe = Box((x - r - 0.02, y - r - 0.02, z0 + 0.12), (x + r + 0.02, y + r + 0.02, top - 0.05))
        if not c.free(probe, 0.0, ignore=b.ob):
            continue
        L = top - z0 - 0.2
        c.cyl("Fallrohr", r, L, (x, y, z0 + 0.2 + L / 2), pm, 10)
        # Speier oben, Bogen unten
        c.box("Speier", (0.16 if n[0] else 0.12, 0.16 if n[1] else 0.12, 0.1), (x - n[0] * 0.05, y - n[1] * 0.05, top - 0.06), pm, 0.01)
        c.cyl("Auslauf", r, 0.22, (x + n[0] * 0.08, y + n[1] * 0.08, z0 + 0.16), pm, 10,
              rot=(math.pi / 2 if n[1] else 0, math.pi / 2 if n[0] else 0, 0))
        k = 1
        while z0 + k * 0.9 < top - 0.3:
            c.box("Schelle", (0.15 if not n[0] else 0.06, 0.15 if not n[1] else 0.06, 0.04), (x, y, z0 + k * 0.9), c.m["dark"], 0.0)
            k += 1
        done += 1


def _wall_items(c, b):
    """Je Wand höchstens ein Detail: Lüftungsgitter, Schaltkasten mit Leitung oder Wandleuchte."""
    h = b.mx.z - b.mn.z
    z0 = max(b.mn.z, 0.0)
    for (name, n, mid, length, along) in _faces(b):
        if length < 1.6:
            continue
        kind = c.rng.choice(["grille", "box", "lamp", "grille", "box"] if c.fac != "shadow" else ["lamp", "rope", "tool", "box"])
        for attempt in range(6):
            t = c.rng.uniform(-0.38, 0.38) * length
            if kind == "grille":
                gw, gh, gz = 0.62, 0.42, z0 + min(h - 0.5, c.rng.uniform(1.4, 2.2))
                if _grille(c, b, n, mid, along, t, gw, gh, gz):
                    break
            elif kind == "box":
                if _elbox(c, b, n, mid, along, t, z0):
                    break
            elif kind == "lamp":
                if _walllamp(c, b, n, mid, along, t, z0 + min(h - 0.25, 2.2)):
                    break
            elif kind == "rope":
                if _hang(c, b, n, mid, along, t, z0 + min(h - 0.3, 1.7)):
                    break
            else:
                if _lean(c, b, n, mid, along, t, z0):
                    break


def _place(n, mid, along, t, off, z):
    x = mid.x + (t if along == "x" else 0.0) + n.x * off
    y = mid.y + (t if along == "y" else 0.0) + n.y * off
    return x, y, z


def _dims(n, w, dpt, hgt):
    return (w, dpt, hgt) if abs(n.y) > 0.5 else (dpt, w, hgt)


def _grille(c, b, n, mid, along, t, gw, gh, gz):
    dpt = 0.06
    x, y, z = _place(n, mid, along, t, dpt / 2, gz)
    sz = _dims(n, gw + 0.1, dpt + 0.04, gh + 0.1)
    probe = Box((x - sz[0] / 2, y - sz[1] / 2, z - sz[2] / 2), (x + sz[0] / 2, y + sz[1] / 2, z + sz[2] / 2))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    c.box("Gitterrahmen", _dims(n, gw, dpt, gh), (x, y, z), c.m["steel"] if c.fac != "shadow" else c.m["unit"], 0.01)
    k = 0
    while k < 5:
        zz = z - gh / 2 + 0.07 + k * (gh - 0.14) / 4
        sx, sy, _ = _place(n, mid, along, t, dpt + 0.01, zz)
        c.box("Lamelle", _dims(n, gw - 0.08, 0.05, 0.03), (sx, sy, zz), c.m["dark"], 0.0, rot=(0.6 * n.y, -0.6 * n.x, 0))
        k += 1
    return True


def _elbox(c, b, n, mid, along, t, z0):
    bw, bd, bh = 0.4, 0.16, 0.5
    bz = z0 + 1.05
    x, y, z = _place(n, mid, along, t, bd / 2, bz)
    sz = _dims(n, bw + 0.08, bd + 0.04, bh + 0.08)
    probe = Box((x - sz[0] / 2, y - sz[1] / 2, z0 + 0.1), (x + sz[0] / 2, y + sz[1] / 2, z + sz[2] / 2))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    mat = c.m["unit"] if c.fac != "red" else c.m["pipe"]
    c.box("Schaltkasten", _dims(n, bw, bd, bh), (x, y, z), mat, 0.012)
    hx, hy, _ = _place(n, mid, along, t + 0.1, bd + 0.01, bz)
    c.box("Griff", _dims(n, 0.03, 0.03, 0.12), (hx, hy, bz), c.m["dark"], 0.0)
    cx, cy, _ = _place(n, mid, along, t - 0.1, 0.05, 0)
    c.cyl("Leitung", 0.025, bz - bh / 2 - z0, (cx, cy, z0 + (bz - bh / 2 - z0) / 2), c.m["dark"], 6)
    if c.fac == "red":
        sx, sy, _ = _place(n, mid, along, t, bd + 0.005, bz + 0.12)
        c.box("Warnschild", _dims(n, 0.16, 0.01, 0.12), (sx, sy, bz + 0.12), S.material("Yellow", (0.95, 0.72, 0.08), 0.2, 0.5, 0.5, 0.4), 0.0)
    return True


def _walllamp(c, b, n, mid, along, t, z):
    x, y, _ = _place(n, mid, along, t, 0.16, z)
    probe = Box((x - 0.2, y - 0.2, z - 0.25), (x + 0.2, y + 0.2, z + 0.15))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    ax, ay, _ = _place(n, mid, along, t, 0.08, z + 0.08)
    c.box("Lampenarm", _dims(n, 0.04, 0.16, 0.04), (ax, ay, z + 0.08), c.m["dark"], 0.0)
    c.box("Lampenschirm", (0.2, 0.2, 0.06), (x, y, z + 0.04), c.m["dark"] if c.fac != "west" else c.m["unit"], 0.01)
    c.box("Lampe", (0.14, 0.14, 0.04), (x, y, z), c.m["lamp"], 0.0)
    return True


def _hang(c, b, n, mid, along, t, z):
    """Schattenfront: Seilrolle und Werkzeug am Nagel."""
    x, y, _ = _place(n, mid, along, t, 0.08, z)
    probe = Box((x - 0.3, y - 0.2, z - 0.4), (x + 0.3, y + 0.2, z + 0.2))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    c.cyl("Seilrolle", 0.18, 0.08, (x, y, z), c.m["rope"], 12, rot=(math.pi / 2 if abs(n.y) > 0.5 else 0, 0 if abs(n.y) > 0.5 else math.pi / 2, 0))
    c.box("Nagel", _dims(n, 0.03, 0.1, 0.03), (x, y, z + 0.16), c.m["dark"], 0.0)
    return True


def _lean(c, b, n, mid, along, t, z0):
    """Schattenfront: angelehnte Bretter oder ein Fass an der Wand."""
    x, y, _ = _place(n, mid, along, t, 0.35, 0)
    probe = Box((x - 0.4, y - 0.4, z0 + 0.05), (x + 0.4, y + 0.4, z0 + 1.6))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    if c.rng.random() < 0.5:
        c.cyl("Fass", 0.27, 0.85, (x, y, z0 + 0.43), c.m["rust"] if c.rng.random() < 0.5 else c.m["olive"], 12)
        c.cyl("Fassring", 0.28, 0.04, (x, y, z0 + 0.62), c.m["dark"], 12)
    else:
        for k in range(3):
            bx, by, _ = _place(n, mid, along, t + (k - 1) * 0.2, 0.22, 0)
            c.box("Brett", _dims(n, 0.16, 0.04, 1.5), (bx, by, z0 + 0.72), c.m["wood"], 0.005,
                  rot=(-0.22 * n.y, 0.22 * n.x, 0))
    return True


def _roof_items(c, b, top=None):
    """Dachaufbauten auf freien Flachdächern, gleichmäßig verteilt, ohne andere Teile zu berühren."""
    w, d = b.mx.x - b.mn.x, b.mx.y - b.mn.y
    top = b.mx.z if top is None else top
    area = w * d
    want = max(1, min(5, int(area / 5.0)))
    kinds = {"west": ["ac", "vent", "skylight", "ac", "dish", "hatch"],
             "red": ["vent", "chimney", "ac", "hatch", "vent", "tank"],
             "shadow": ["barrels", "crate", "tarp", "tank", "barrels"]}[c.fac]
    spots = []
    m = 0.45
    nx, ny = max(1, int((w - 2 * m) / 0.45)), max(1, int((d - 2 * m) / 0.45))
    for i in range(nx + 1):
        for j in range(ny + 1):
            spots.append((b.mn.x + m + i * (w - 2 * m) / max(1, nx), b.mn.y + m + j * (d - 2 * m) / max(1, ny)))
    c.rng.shuffle(spots)
    placed = 0
    tries = 0
    k = 0
    while placed < want and tries < len(kinds) * 2:
        kind = kinds[k % len(kinds)]
        k += 1
        tries += 1
        for (x, y) in spots:
            if _roof_item(c, b, kind, x, y, top):
                placed += 1
                break


def _roof_item(c, b, kind, x, y, top):
    sizes = {"ac": (0.9, 0.65, 0.5), "vent": (0.4, 0.4, 0.6), "skylight": (1.0, 0.8, 0.3), "dish": (0.7, 0.7, 0.9),
             "hatch": (0.7, 0.7, 0.25), "chimney": (0.5, 0.5, 1.0), "tank": (0.9, 0.9, 1.2),
             "barrels": (0.9, 0.5, 0.9), "crate": (0.7, 0.6, 0.55), "tarp": (1.0, 0.7, 0.35)}
    sw, sd, sh = sizes[kind]
    if x - sw / 2 < b.mn.x + 0.25 or x + sw / 2 > b.mx.x - 0.25 or y - sd / 2 < b.mn.y + 0.25 or y + sd / 2 > b.mx.y - 0.25:
        return False
    probe = Box((x - sw / 2 - 0.12, y - sd / 2 - 0.12, top + 0.05), (x + sw / 2 + 0.12, y + sd / 2 + 0.12, top + sh + 0.2))
    if not c.free(probe, 0.0, ignore=b.ob):
        return False
    m = c.m
    z = top + 0.03
    if kind == "ac":
        c.box("Klimageraet", (sw, sd, sh * 0.8), (x, y, z + sh * 0.4), m["unit"], 0.03)
        c.cyl("Luefterkranz", 0.24, 0.05, (x - 0.15, y, z + sh * 0.8 + 0.02), m["dark"], 16)
        c.cyl("Luefter", 0.2, 0.03, (x - 0.15, y, z + sh * 0.8 + 0.04), m["steel"], 6)
        c.box("Kuehlrippen", (0.04, sd - 0.1, sh * 0.55), (x + sw / 2 + 0.005, y, z + sh * 0.4), m["dark"], 0.0)
        c.cyl("Kuehlleitung", 0.03, 0.4, (x + 0.2, y + sd / 2 + 0.05, z + 0.1), m["steel"], 6, rot=(math.pi / 2, 0, 0))
    elif kind == "vent":
        c.cyl("Entlueftung", 0.12, sh * 0.8, (x, y, z + sh * 0.4), m["steel"], 12)
        c.cyl("Entlueftungshut", 0.22, 0.12, (x, y, z + sh * 0.85), m["steel"] if c.fac != "red" else m["pipe"], 12, r2=0.05)
        c.cyl("Flansch", 0.2, 0.05, (x, y, z + 0.025), m["dark"], 12)
    elif kind == "skylight":
        c.box("Oberlichtrahmen", (sw, sd, 0.12), (x, y, z + 0.06), m["unit"], 0.015)
        c.box("Oberlicht", (sw - 0.12, sd - 0.12, 0.16), (x, y, z + 0.14), m["glass"], 0.02, rot=(0.12, 0, 0))
        c.box("Oberlichtsteg", (0.04, sd - 0.1, 0.04), (x, y, z + 0.22), m["steel"], 0.0)
    elif kind == "dish":
        c.cyl("Schuesselmast", 0.04, 0.5, (x, y, z + 0.25), m["steel"], 8)
        dish = S.sphere("Schuessel", 0.34, (x, y + 0.05, z + 0.62), m["unit"], scale=(1, 0.35, 1), segs=16, rings=8)
        dish.rotation_euler = (math.radians(-35), 0, c.rng.uniform(-0.8, 0.8))
        c.put(dish)
        c.box("Schuesselfuss", (0.3, 0.3, 0.05), (x, y, z + 0.025), m["dark"], 0.0)
    elif kind == "hatch":
        c.box("Lukenrand", (sw, sd, 0.16), (x, y, z + 0.08), m["cap"] or m["unit"], 0.015)
        c.box("Luke", (sw - 0.12, sd - 0.12, 0.06), (x, y, z + 0.18), m["steel"], 0.01, rot=(0.05, 0, 0))
        c.box("Lukengriff", (0.16, 0.03, 0.04), (x, y - sd / 2 + 0.14, z + 0.23), m["dark"], 0.0)
    elif kind == "chimney":
        c.box("Kamin", (sw, sd, sh), (x, y, z + sh / 2), m.get("brick", m["unit"]), 0.02)
        c.box("Kaminkopf", (sw + 0.1, sd + 0.1, 0.1), (x, y, z + sh + 0.05), m["cap"] or m["dark"], 0.01)
        c.box("Kaminloch", (sw - 0.2, sd - 0.2, 0.03), (x, y, z + sh + 0.1), m["dark"], 0.0)
    elif kind == "tank":
        r = sw / 2 - 0.05
        for (lx, ly) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            c.box("Tankbein", (0.06, 0.06, 0.45), (x + lx * r * 0.6, y + ly * r * 0.6, z + 0.22), m["dark"], 0.0)
        c.cyl("Tank", r, sh - 0.5, (x, y, z + 0.45 + (sh - 0.5) / 2), m["unit"] if c.fac != "red" else m["steel"], 16)
        c.cyl("Tankdeckel", r * 1.04, 0.06, (x, y, z + sh - 0.02), m["dark"], 16, r2=r * 0.4)
    elif kind == "barrels":
        for k in range(2):
            c.cyl("Fass", 0.22, 0.7, (x - 0.22 + k * 0.45, y, z + 0.35), m["rust"] if k == 0 else m["olive"], 12)
    elif kind == "crate":
        c.box("Kiste", (sw, sd, sh), (x, y, z + sh / 2), m["wood"], 0.02, rot=(0, 0, c.rng.uniform(-0.3, 0.3)))
        c.box("Kistenleiste", (sw + 0.02, 0.06, sh + 0.02), (x, y, z + sh / 2), m["lintel"], 0.0, rot=(0, 0, c.rng.uniform(-0.3, 0.3)))
    elif kind == "tarp":
        t = c.box("Planenbuendel", (sw, sd, sh), (x, y, z + sh / 2), m["canvas"], 0.12)
        for k in (-1, 1):
            c.box("Spanngurt", (0.05, sd + 0.04, sh + 0.03), (x + k * sw * 0.25, y, z + sh / 2), m["rope"], 0.0)
    return True


def _ladder(c, b, top):
    """Steigleiter zum Dach an einer freien Wandstelle; ab 3 m mit Rückenschutz (Schattenfront: angelehnte Holzleiter)."""
    z0 = max(b.mn.z, 0.0)
    H = top - z0 + 0.9
    faces = _faces(b)
    c.rng.shuffle(faces)
    for (name, n, mid, length, along) in faces:
        if length < 2.0:
            continue
        for attempt in range(5):
            t = c.rng.uniform(-0.4, 0.4) * length
            x, y, _ = _place(n, mid, along, t, 0.27, 0)
            sz = _dims(n, 0.62, 0.42, H)
            probe = Box((x - sz[0] / 2, y - sz[1] / 2, z0 + 0.05), (x + sz[0] / 2, y + sz[1] / 2, top - 0.3))
            if not c.free(probe, 0.0, ignore=b.ob):
                continue
            wood = c.fac == "shadow"
            mat = c.m["lintel"] if wood else c.m["steel"]
            lean = 0.0 if not wood else 0.12
            for side in (-1, 1):
                rx, ry, _ = _place(n, mid, along, t + side * 0.22, 0.14 + (0.2 if wood else 0.0), 0)
                c.box("Holm", _dims(n, 0.05, 0.05, H), (rx, ry, z0 + H / 2), mat, 0.0, rot=(-lean * n.y, lean * n.x, 0))
            k = 1
            while k * 0.3 < H - 0.2:
                rx, ry, _ = _place(n, mid, along, t, 0.14 + (0.2 - k * 0.3 * lean if wood else 0.0), 0)
                c.box("Sprosse", _dims(n, 0.44, 0.035, 0.035), (rx, ry, z0 + k * 0.3), mat, 0.0)
                k += 1
            if not wood and H > 3.0:
                kz = z0 + 2.2
                while kz < z0 + H - 0.1:
                    hx, hy, _ = _place(n, mid, along, t, 0.34, 0)
                    c.box("Rueckenbuegel", _dims(n, 0.62, 0.04, 0.04), (hx, hy, kz), mat, 0.0)
                    for side in (-1, 1):
                        sx, sy, _ = _place(n, mid, along, t + side * 0.3, 0.25, 0)
                        c.box("Rueckenbuegel", _dims(n, 0.04, 0.2, 0.04), (sx, sy, kz), mat, 0.0)
                    kz += 0.6
            return True
    return False


def _conduit(c, b):
    """Kabelkanal oder Rohr waagrecht entlang einer langen Wand, mit Schellen, am Ende senkrecht in den Boden."""
    z0 = max(b.mn.z, 0.0)
    h = b.mx.z - z0
    faces = [f for f in _faces(b) if f[3] >= 3.0]
    c.rng.shuffle(faces)
    for (name, n, mid, length, along) in faces:
        for zz in (z0 + h * 0.78, z0 + h * 0.62, z0 + 0.6):
            L = length * c.rng.uniform(0.45, 0.7)
            t0 = c.rng.uniform(-0.48, 0.48 - 0.0) * length
            t0 = max(-length * 0.48, min(length * 0.48 - L, t0))
            px_, py_, _ = _place(n, mid, along, t0 + L / 2, 0.12, zz)
            sz = _dims(n, L, 0.14, 0.16)
            probe = Box((px_ - sz[0] / 2, py_ - sz[1] / 2, zz - 0.09), (px_ + sz[0] / 2, py_ + sz[1] / 2, zz + 0.09))
            cx, cy, _ = _place(n, mid, along, t0 + L / 2, 0.09, zz)
            ex, ey, _ = _place(n, mid, along, t0, 0.09, 0)
            qx, qy, _ = _place(n, mid, along, t0, 0.12, 0)
            drop = Box((qx - 0.07, qy - 0.07, z0 + 0.42), (qx + 0.07, qy + 0.07, zz))
            if not (c.free(probe, 0.0, ignore=b.ob) and c.free(drop, 0.0, ignore=b.ob)):
                continue
            mat = c.m["pipe"]
            rot = (0, math.pi / 2, 0) if along == "x" else (math.pi / 2, 0, 0)
            c.cyl("Rohrleitung", 0.06, L, (cx, cy, zz), mat, 10, rot=rot)
            c.cyl("Rohrfall", 0.06, zz - z0 - 0.05, (ex, ey, z0 + (zz - z0) / 2 + 0.03), mat, 10)
            c.cyl("Rohrbogen", 0.075, 0.12, (ex, ey, zz), c.m["dark"], 10)
            k = 0
            while k * 0.9 < L:
                bx, by, _ = _place(n, mid, along, t0 + 0.2 + k * 0.9, 0.05, zz)
                if k * 0.9 + 0.2 < L:
                    c.box("Rohrschelle", _dims(n, 0.05, 0.12, 0.17), (bx, by, zz), c.m["dark"], 0.0)
                k += 1
            return True
    return False


def _sign(c, b):
    """Fraktionszeichen an einer freien Wand: Rot Propagandatafel mit Stern, West Leuchtband."""
    if c.fac == "shadow":
        return False
    z0 = max(b.mn.z, 0.0)
    h = b.mx.z - z0
    if h < 1.8:
        return False
    faces = [f for f in _faces(b) if f[3] >= 2.2]
    c.rng.shuffle(faces)
    for (name, n, mid, length, along) in faces:
        for attempt in range(5):
            t = c.rng.uniform(-0.35, 0.35) * length
            if c.fac == "red":
                pw, ph = 0.8, 1.1
                pz = z0 + min(h - ph / 2 - 0.25, 1.5)
                x, y, _ = _place(n, mid, along, t, 0.03, pz)
                sz = _dims(n, pw + 0.1, 0.08, ph + 0.1)
                probe = Box((x - sz[0] / 2, y - sz[1] / 2, pz - sz[2] / 2), (x + sz[0] / 2, y + sz[1] / 2, pz + sz[2] / 2))
                if not c.free(probe, 0.0, ignore=b.ob):
                    continue
                red = S.material("PosterRed", (0.62, 0.07, 0.05), 0.0, 0.85, 0.3, 0.7)
                gold = S.material("PosterGold", (0.95, 0.72, 0.12), 0.0, 0.6, 0.3, 0.6)
                c.box("Plakat", _dims(n, pw, 0.03, ph), (x, y, pz), red, 0.0)
                sx, sy, _ = _place(n, mid, along, t, 0.05, pz + 0.15)
                star = S.prism_xz("PlakatStern", [(math.cos(math.pi / 2 + i * math.tau / 10) * (0.26 if i % 2 == 0 else 0.11),
                                                    math.sin(math.pi / 2 + i * math.tau / 10) * (0.26 if i % 2 == 0 else 0.11)) for i in range(10)],
                                  0.02, (sx, sy, pz + 0.15), gold, 0.0)
                star.rotation_euler = (0, 0, 0 if abs(n.y) > 0.5 else math.pi / 2)
                c.put(star)
                bx, by, _ = _place(n, mid, along, t, 0.05, pz - 0.35)
                c.box("Plakatband", _dims(n, pw - 0.16, 0.02, 0.12), (bx, by, pz - 0.35), gold, 0.0)
                return True
            else:
                L = length * 0.7
                lz = b.mx.z - 0.22
                x, y, _ = _place(n, mid, along, 0.0, 0.03, lz)
                sz = _dims(n, L, 0.08, 0.1)
                probe = Box((x - sz[0] / 2, y - sz[1] / 2, lz - 0.05), (x + sz[0] / 2, y + sz[1] / 2, lz + 0.05))
                if not c.free(probe, 0.0, ignore=b.ob):
                    break
                c.box("Leuchtband", _dims(n, L, 0.04, 0.06), (x, y, lz), c.m["accent"], 0.0)
                return True
    return False


def _yard_items(c):
    """Kleinkram auf dem Hof am Rand der Bodenplatte: Schattenfront reichlich (Reifen, Kanister, Kisten, Schrott,
    Sandsackhaufen), Rote Allianz und Westbund sparsam (Kisten, Fässer auf Paletten, Poller)."""
    if c.fac != "shadow" or c.dock:
        return
    yard = None
    for o in c.boxes:
        ob = o.ob
        if ob is None or not ob.name.startswith(("Slab", "Yard", "Pad", "Apron", "Ground")):
            continue
        if o.mx.z > 0.35:
            continue
        a = (o.mx.x - o.mn.x) * (o.mx.y - o.mn.y)
        if a > 12.0 and (yard is None or a > (yard.mx.x - yard.mn.x) * (yard.mx.y - yard.mn.y)):
            yard = o
    if yard is None:
        # keine Bodenplatte (Höhlenversteck, Zeltlager): Kleinkram auf dem Boden innerhalb des Gesamtumrisses
        obs = [o for o in c.boxes if o.ob is not None and o.ob in getattr(c, "orig", set())]
        if not obs:
            return
        h = c.half if c.half is not None else 99.0
        yard = Box((max(-h, min(o.mn.x for o in obs) + 0.3), max(-h, min(o.mn.y for o in obs) + 0.3), -0.1),
                   (min(h, max(o.mx.x for o in obs) - 0.3), min(h, max(o.mx.y for o in obs) - 0.3), 0.0))
    want = {"shadow": 7, "red": 3, "west": 3}[c.fac]
    kinds = {"shadow": ["tires", "jerry", "crate", "scrap", "bags", "barrel", "tires", "jerry"],
             "red": ["crates", "pallet", "barrel"],
             "west": ["bollards", "crates", "pallet"]}[c.fac]
    z = yard.mx.z
    spots = []
    m = 0.45
    for i in range(14):
        t = (i + 0.5) / 14.0
        spots += [(yard.mn.x + m + t * (yard.mx.x - yard.mn.x - 2 * m), yard.mn.y + m),
                  (yard.mn.x + m + t * (yard.mx.x - yard.mn.x - 2 * m), yard.mx.y - m),
                  (yard.mn.x + m, yard.mn.y + m + t * (yard.mx.y - yard.mn.y - 2 * m)),
                  (yard.mx.x - m, yard.mn.y + m + t * (yard.mx.y - yard.mn.y - 2 * m))]
    c.rng.shuffle(spots)
    placed = 0
    for kind in kinds * 2:
        if placed >= want:
            break
        for (x, y) in spots:
            if _yard_item(c, kind, x, y, z):
                placed += 1
                break


def _yard_item(c, kind, x, y, z):
    sizes = {"tires": (0.8, 0.8, 0.7), "jerry": (0.7, 0.4, 0.42), "crate": (0.7, 0.6, 0.6), "scrap": (0.9, 0.7, 0.5),
             "bags": (1.0, 0.6, 0.5), "barrel": (0.6, 0.6, 0.9), "crates": (0.9, 0.7, 0.9), "pallet": (1.0, 0.8, 0.9),
             "bollards": (1.2, 0.3, 0.8)}
    sw, sd, sh = sizes[kind]
    probe = Box((x - sw / 2 - 0.08, y - sd / 2 - 0.08, z + 0.02), (x + sw / 2 + 0.08, y + sd / 2 + 0.08, z + sh + 0.1))
    if c.half is not None and max(abs(probe.mn.x), abs(probe.mx.x), abs(probe.mn.y), abs(probe.mx.y)) > c.half - 0.05:
        return False
    if not c.free(probe, 0.0):
        return False
    m = c.m
    rot = c.rng.uniform(-0.5, 0.5)
    if kind == "tires":
        n = c.rng.randint(2, 4)
        for k in range(n):
            c.cyl("Reifen", 0.32, 0.17, (x + c.rng.uniform(-0.04, 0.04), y + c.rng.uniform(-0.04, 0.04), z + 0.09 + k * 0.17),
                  S.material("Rubber", (0.04, 0.04, 0.04), 0.0, 0.9, 0.2, 0.5), 14)
            c.cyl("Felge", 0.15, 0.18, (x, y, z + 0.09 + k * 0.17), m["dark"], 10)
    elif kind == "jerry":
        for k in range(c.rng.randint(2, 3)):
            c.box("Kanister", (0.3, 0.15, 0.4), (x - 0.2 + k * 0.2, y + c.rng.uniform(-0.05, 0.05), z + 0.2),
                  m["olive"] if k % 2 == 0 else m["rust"], 0.03, rot=(0, 0, rot))
    elif kind == "crate":
        c.box("Kiste", (0.6, 0.5, 0.5), (x, y, z + 0.25), m["wood"], 0.02, rot=(0, 0, rot))
        c.box("Kiste", (0.45, 0.4, 0.35), (x + 0.05, y, z + 0.68), m["lintel"], 0.02, rot=(0, 0, rot + 0.4))
    elif kind == "scrap":
        for k in range(5):
            c.box("Schrott", (c.rng.uniform(0.2, 0.6), c.rng.uniform(0.1, 0.4), c.rng.uniform(0.05, 0.3)),
                  (x + c.rng.uniform(-0.3, 0.3), y + c.rng.uniform(-0.2, 0.2), z + 0.1 + k * 0.05),
                  m["rust"] if k % 2 else m["unit"], 0.01, rot=(c.rng.uniform(-0.4, 0.4), c.rng.uniform(-0.4, 0.4), c.rng.uniform(0, 3)))
    elif kind == "bags":
        bag = S.material("Sandbag", (0.55, 0.47, 0.32), 0.0, 1.0, 0.1, 0.9)
        for r in range(2):
            for k in range(3 - r):
                c.box("Sack", (0.32, 0.5, 0.18), (x - 0.33 + k * 0.33 + r * 0.16, y, z + 0.09 + r * 0.17), bag, 0.07, rot=(0, 0, rot * 0.3))
    elif kind == "barrel":
        c.cyl("Fass", 0.27, 0.85, (x, y, z + 0.43), m["rust"] if c.rng.random() < 0.5 else m.get("olive", m["pipe"]), 12)
        c.cyl("Fassring", 0.28, 0.04, (x, y, z + 0.6), m["dark"], 12)
    elif kind == "crates":
        mat = m["unit"] if c.fac == "west" else S.material("WoodLight", (0.55, 0.42, 0.25), 0.0, 0.9, 0.3, 0.8)
        c.box("Kiste", (0.8, 0.6, 0.45), (x, y, z + 0.225), mat, 0.02, rot=(0, 0, rot * 0.3))
        c.box("Kiste", (0.55, 0.5, 0.4), (x - 0.08, y, z + 0.65), mat, 0.02, rot=(0, 0, rot * 0.3 + 0.2))
    elif kind == "pallet":
        wood = S.material("WoodLight", (0.55, 0.42, 0.25), 0.0, 0.9, 0.3, 0.8)
        c.box("Palette", (0.95, 0.75, 0.12), (x, y, z + 0.06), wood, 0.005, rot=(0, 0, rot * 0.2))
        for k in range(2):
            for j in range(2):
                c.cyl("Fass", 0.2, 0.7, (x - 0.22 + k * 0.44, y - 0.17 + j * 0.34, z + 0.47),
                      m["steel"] if c.fac == "west" else (m["rust"] if (k + j) % 2 else S.material("SteelDark", (0.2, 0.2, 0.21), 0.8, 0.45, 0.6, 0.6)), 12)
    elif kind == "bollards":
        yel = S.material("Yellow", (0.95, 0.72, 0.08), 0.2, 0.5, 0.5, 0.4)
        for k in range(3):
            c.cyl("Poller", 0.09, 0.75, (x - 0.45 + k * 0.45, y, z + 0.375), yel, 12)
            c.cyl("Pollerkappe", 0.1, 0.06, (x - 0.45 + k * 0.45, y, z + 0.78), m["dark"], 12)
    return True
