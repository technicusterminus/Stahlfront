"""Oberflächenmuster für das Backen der Gebäude (Blender-Knoten).

Jedes Gebäudematerial bekommt nach seinem Namen ein Muster (Backstein, Schalbeton, Wellblech, Bretter, Plane,
Paneele, Sandsäcke, Boden …), das Farbe, Relief (Normalkarte), Rauheit und Schmutz prägt. Dazu für alle:
Spritzschmutz am Sockel, Staub auf waagrechten Flächen, große Flecken.
Maße bewusst etwas größer als in echt, damit sie aus der Spielkamera lesbar bleiben (Backstein 40 × 13 cm).

Einstieg: hook(key, node_tree, ctx) – wird von sf_common.bake(..., hook=...) je Material aufgerufen.
"""
import os


class NB:
    """Kleiner Knotenbaukasten: Eingänge dürfen Zahlen, Farben oder Ausgänge sein."""

    def __init__(self, nt):
        self.nt = nt

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def put(self, sock, v):
        if hasattr(v, "is_output"):
            self.nt.links.new(v, sock)
        else:
            sock.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.put(n.inputs[0], a)
        self.put(n.inputs[1], b)
        return n.outputs[0]

    def mul(self, a, b, clamp=False):
        return self.math("MULTIPLY", a, b, clamp)

    def add(self, a, b, clamp=False):
        return self.math("ADD", a, b, clamp)

    def sub(self, a, b, clamp=False):
        return self.math("SUBTRACT", a, b, clamp)

    def div(self, a, b):
        return self.math("DIVIDE", a, b)

    def gt(self, a, b):
        return self.math("GREATER_THAN", a, b)

    def lt(self, a, b):
        return self.math("LESS_THAN", a, b)

    def absf(self, a):
        return self.math("ABSOLUTE", a)

    def ramp(self, v, f0, f1, t0=0.0, t1=1.0, clamp=True):
        n = self.node("ShaderNodeMapRange", clamp=clamp)
        self.put(n.inputs["Value"], v)
        n.inputs["From Min"].default_value = f0
        n.inputs["From Max"].default_value = f1
        n.inputs["To Min"].default_value = t0
        n.inputs["To Max"].default_value = t1
        return n.outputs["Result"]

    def sep(self, v):
        n = self.node("ShaderNodeSeparateXYZ")
        self.put(n.inputs[0], v)
        return n.outputs[0], n.outputs[1], n.outputs[2]

    def vec(self, x, y, z=0.0):
        n = self.node("ShaderNodeCombineXYZ")
        self.put(n.inputs[0], x)
        self.put(n.inputs[1], y)
        self.put(n.inputs[2], z)
        return n.outputs[0]

    def _mixnode(self, kind, blend="MIX"):
        n = self.node("ShaderNodeMix", data_type=kind, blend_type=blend)
        ins = [sk for sk in n.inputs if sk.enabled]
        fac = ins[0]
        a = [sk for sk in ins if sk.name == "A"][0]
        b = [sk for sk in ins if sk.name == "B"][0]
        res = [sk for sk in n.outputs if sk.enabled][0]
        return fac, a, b, res

    def mix(self, fac, a, b, kind="RGBA"):
        f, sa, sb, res = self._mixnode(kind)
        self.put(f, fac)
        self.put(sa, a)
        self.put(sb, b)
        return res

    def scale_rgb(self, c, k):
        """Farbe c (Tupel oder Ausgang) mal Helligkeit k (Zahl oder Ausgang)."""
        f, sa, sb, res = self._mixnode("RGBA", "MULTIPLY")
        f.default_value = 1.0
        self.put(sa, c)
        g = self.node("ShaderNodeCombineColor")
        self.put(g.inputs[0], k)
        self.put(g.inputs[1], k)
        self.put(g.inputs[2], k)
        self.nt.links.new(g.outputs[0], sb)
        return res

    @staticmethod
    def rgb(c, k=1.0):
        return (min(1.0, c[0] * k), min(1.0, c[1] * k), min(1.0, c[2] * k), 1.0)

    def noise(self, v, scale, detail=4.0, rough=0.5, out="Fac"):
        n = self.node("ShaderNodeTexNoise")
        self.put(n.inputs["Vector"], v)
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        return n.outputs[out]

    def voronoi(self, v, scale, feature="F1", out="Distance"):
        n = self.node("ShaderNodeTexVoronoi", feature=feature)
        self.put(n.inputs["Vector"], v)
        n.inputs["Scale"].default_value = scale
        return n.outputs[out]

    def brick(self, v, w, h, mortar, c1, c2, mcol=(0, 0, 0, 1), offset=0.5, bias=0.0, smooth=0.1):
        """Verband (Backstein, Bretter, Paneele, Sandsäcke): Farbe je Stein zufällig zwischen c1 und c2; Fac = Fuge."""
        n = self.node("ShaderNodeTexBrick", offset=offset, offset_frequency=2)
        self.put(n.inputs["Vector"], v)
        n.inputs["Scale"].default_value = 1.0
        n.inputs["Brick Width"].default_value = w
        n.inputs["Row Height"].default_value = h
        n.inputs["Mortar Size"].default_value = mortar
        n.inputs["Mortar Smooth"].default_value = smooth
        n.inputs["Bias"].default_value = bias
        n.inputs["Color1"].default_value = c1
        n.inputs["Color2"].default_value = c2
        n.inputs["Mortar"].default_value = mcol
        return n.outputs["Color"], n.outputs["Fac"]

    def lines(self, coord, period, width):
        """1 auf schmalen Linien im Abstand period (Fugen, Nähte)."""
        f = self.math("FRACT", self.div(coord, period))
        d = self.mul(self.math("MINIMUM", f, self.sub(1.0, f)), period)
        return self.lt(d, width * 0.5)

    def grid_dots(self, u, v, du, dv, r):
        """1 in kleinen Punkten auf einem Raster (Anker, Nieten, Schraubenköpfe)."""
        fu = self.mul(self.sub(self.math("FRACT", self.div(u, du)), 0.5), du)
        fv = self.mul(self.sub(self.math("FRACT", self.div(v, dv)), 0.5), dv)
        d = self.math("SQRT", self.add(self.mul(fu, fu), self.mul(fv, fv)))
        return self.lt(d, r)


def project(nb, geo):
    """Wandprojektion: Wände nach (waagrecht, z), Dächer und Böden nach (x, y). Liefert (uv, u, v, z, nz)."""
    px, py, pz = nb.sep(geo.outputs["Position"])
    nx, ny, nz = nb.sep(geo.outputs["Normal"])
    ax, ay, az = nb.absf(nx), nb.absf(ny), nb.absf(nz)
    mz = nb.mul(nb.gt(az, ax), nb.gt(az, ay))
    mx = nb.mul(nb.sub(1.0, mz), nb.gt(ax, ay))
    my = nb.sub(nb.sub(1.0, mz), mx, True)
    u = nb.add(nb.add(nb.mul(mx, py), nb.mul(my, px)), nb.mul(mz, px))
    v = nb.add(nb.add(nb.mul(mx, pz), nb.mul(my, pz)), nb.mul(mz, py))
    return nb.vec(u, v), u, v, pz, nz


PATTERNS = [   # (Namensanfang, Muster) – erste Übereinstimmung gilt
    ("TeamPaint", "seams"), ("RoofFelt", "felt"), ("RoofMembrane", "membrane"),
    ("Brick", "brick"), ("Concrete", "concrete"), ("Asphalt", "asphalt"),
    ("Tin", "corrugated"), ("Cont", "container"),
    ("PlankDark", "planks"), ("WoodLight", "planks"), ("Wood", "planks"), ("Crate", "planks"), ("Board", "planks"),
    ("AmmoBox", "planks"), ("Canvas", "canvas"), ("Cloth", "canvas"), ("CamoNet", "canvas"), ("Tarp", "canvas"),
    ("Sandbag", "sandbag"), ("Panel", "panels"), ("Ground", "ground"), ("Soil", "ground"), ("Gravel", "ground"),
    ("Hay", "ground"), ("Rock", "rock"), ("White", "plaster"), ("Rust", "rust"),
    ("Steel", "metal"), ("Dark", "metal"), ("Olive", "metal"), ("GenGreen", "metal"), ("Barrel", "metal"),
    ("ToxBarrel", "metal"), ("Tank", "metal"), ("RedPaint", "metal"), ("Orange", "metal"), ("Yellow", "metal"),
    ("Blue", "metal"), ("Bronze", "metal"), ("Missile", "metal"), ("GreenMissile", "metal"), ("TubeGreen", "metal"),
]
SKIP = ("Glass", "Light", "Glow", "Lantern", "Plasma", "Holo", "Fire", "Crystal", "Toxic", "Gold", "Coin",
        "Leaf", "Plant", "Weld", "Solar", "SawGlass", "Marking", "Rubber", "Rope", "Net", "Bark", "Flag",
        "BlackFlag", "RedBanner", "RedBand", "Float", "Dinghy", "Coal", "PileShadow")


def pattern_of(key):
    if key.startswith(SKIP) and not key.startswith(("Netting",)):
        return None
    for pre, pat in PATTERNS:
        if key.startswith(pre):
            return pat
    return "generic"


def hook(key, nt, ctx):
    pat = pattern_of(key)
    if pat is None:
        return None
    nb = NB(nt)
    geo = ctx["geo"]
    col = ctx["look"][0]
    uv, u, v, pz, nz = project(nb, geo)
    pos = geo.outputs["Position"]
    out = {}
    # ---- für alle: Spritzschmutz am Sockel, Staub auf waagrechten Flächen, große Flecken
    base = nb.mul(nb.ramp(pz, 0.05, 0.9, 1.0, 0.0), 0.5)
    top = nb.mul(nb.ramp(nz, 0.75, 1.0, 0.0, 1.0), nb.ramp(nb.noise(pos, 0.6, 3.0), 0.45, 0.7, 0.0, 0.35))
    blot = nb.ramp(nb.noise(pos, 0.35, 2.0), 0.55, 0.75, 0.0, 0.22)
    crease = nb.mul(nb.sub(1.0, ctx["ao"].outputs["AO"]), 0.45)   # Kontaktschatten in Ecken und unter Vorsprüngen
    out["dirt"] = nb.add(nb.add(nb.add(base, top), blot), crease)

    if pat == "brick":
        c, mortar = nb.brick(uv, 0.40, 0.13, 0.022, nb.rgb(col, 0.76), nb.rgb(col, 1.2), (0.6, 0.56, 0.5, 1), smooth=0.15)
        burnt = nb.ramp(nb.noise(uv, 9.0, 2.0), 0.6, 0.72, 0.0, 0.35)
        out["color"] = nb.mix(burnt, c, nb.rgb(col, 0.55))
        out["height"] = nb.sub(1.0, mortar)
        out["hstr"], out["hdist"] = 0.9, 0.012
        out["rough"] = nb.mul(mortar, 0.06)
    elif pat == "concrete":
        seam = nb.math("MAXIMUM", nb.lines(u, 2.0, 0.035), nb.lines(v, 1.0, 0.035))
        band = nb.math("MAXIMUM", nb.lines(u, 2.0, 0.16), nb.lines(v, 1.0, 0.16))     # weiche Abschattung neben der Fuge
        holes = nb.grid_dots(nb.add(u, 0.25), nb.add(v, 0.25), 0.5, 0.5, 0.03)
        stain = nb.ramp(nb.noise(pos, 1.2, 4.0), 0.35, 0.7, 0.82, 1.06)
        cell = nb.vec(nb.math("FLOOR", nb.div(u, 2.0)), nb.math("FLOOR", v), 0.0)
        panel = nb.ramp(nb.noise(cell, 3.0, 1.0), 0.3, 0.7, 0.92, 1.07)
        dark = nb.add(nb.add(nb.mul(seam, 0.34), nb.mul(band, 0.06)), nb.mul(holes, 0.5))
        shade = nb.mul(nb.mul(stain, panel), nb.sub(1.0, dark))
        out["color"] = nb.scale_rgb(NB.rgb(col), shade)
        out["height"] = nb.sub(1.0, nb.add(nb.mul(seam, 0.7), holes))
        out["hstr"], out["hdist"] = 0.7, 0.01
    elif pat == "asphalt":
        crack = nb.mul(nb.lt(nb.voronoi(pos, 0.6, "DISTANCE_TO_EDGE"), 0.012), nb.ramp(nb.noise(pos, 2.0), 0.5, 0.6))
        grit = nb.ramp(nb.noise(pos, 60.0, 2.0), 0.3, 0.7, 0.85, 1.12)
        out["color"] = nb.scale_rgb(NB.rgb(col), nb.mul(grit, nb.sub(1.0, nb.mul(crack, 0.6))))
        out["height"] = nb.sub(1.0, crack)
    elif pat in ("corrugated", "container"):
        per = 0.15 if pat == "corrugated" else 0.3
        wave = nb.math("SINE", nb.mul(u, 6.2832 / per))
        h = nb.add(nb.mul(wave, 0.5), 0.5) if pat == "corrugated" else nb.ramp(wave, -0.4, 0.4)
        streak = nb.noise(nb.vec(nb.mul(u, 3.0), nb.mul(v, 0.25), 0.0), 2.5, 3.0)
        rust = nb.mul(nb.ramp(streak, 0.55, 0.72), nb.ramp(nb.noise(pos, 1.5, 4.0), 0.4, 0.65))
        shade = nb.ramp(h, 0.0, 1.0, 0.86, 1.06)
        out["color"] = nb.mix(rust, nb.scale_rgb(NB.rgb(col), shade), (0.33, 0.16, 0.07, 1))
        out["height"] = h
        out["hstr"], out["hdist"] = 1.0, 0.02
        out["rough"] = nb.mul(rust, 0.25)
    elif pat == "planks":
        c, gap = nb.brick(uv, 2.4, 0.2, 0.014, nb.rgb(col, 0.78), nb.rgb(col, 1.2), nb.rgb(col, 0.3), offset=0.37, smooth=0.05)
        wv = nb.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="Y")
        nb.put(wv.inputs["Vector"], nb.vec(nb.mul(u, 0.15), v, 0.0))
        wv.inputs["Scale"].default_value = 18.0
        wv.inputs["Distortion"].default_value = 6.0
        wv.inputs["Detail"].default_value = 3.0
        grain = nb.ramp(wv.outputs["Fac"], 0.0, 1.0, 0.86, 1.06)
        knots = nb.mul(nb.ramp(nb.noise(uv, 7.0, 1.0), 0.72, 0.8), 0.25)
        weather = nb.ramp(nb.noise(pos, 1.0, 3.0), 0.4, 0.7, 0.0, 0.3)
        tone = nb.scale_rgb(c, nb.sub(grain, knots))
        out["color"] = nb.mix(weather, tone, (0.45, 0.43, 0.4, 1))
        out["height"] = nb.sub(1.0, nb.add(gap, nb.mul(nb.sub(1.0, grain), 0.5)))
        out["hstr"], out["hdist"] = 0.8, 0.012
        out["rough"] = nb.mul(weather, 0.1)
    elif pat == "canvas":
        folds = nb.noise(nb.vec(nb.mul(u, 0.6), nb.mul(v, 3.0), 0.0), 3.0, 3.0)
        stain = nb.ramp(nb.noise(pos, 0.9, 3.0), 0.45, 0.75, 0.0, 0.35)
        stitch = nb.lines(u, 1.3, 0.018)
        shade = nb.ramp(folds, 0.2, 0.8, 0.84, 1.08)
        body = nb.scale_rgb(NB.rgb(col), nb.mul(shade, nb.sub(1.0, nb.mul(stitch, 0.25))))
        out["color"] = nb.mix(stain, body, (0.24, 0.22, 0.18, 1))
        out["height"] = nb.add(folds, nb.mul(stitch, -0.4))
        out["hstr"], out["hdist"] = 0.7, 0.02
        out["rough"] = nb.mul(stain, 0.05)
    elif pat == "sandbag":
        # einzelne Säcke sind eigene, gerundete Körper: nur Falten, grobes Gewebe und Flecken, keine Fugen
        folds = nb.noise(pos, 9.0, 3.0)
        weave = nb.noise(pos, 80.0, 2.0)
        stain = nb.ramp(nb.noise(pos, 0.9, 3.0), 0.45, 0.75, 0.0, 0.35)
        tone = nb.mul(nb.ramp(folds, 0.3, 0.7, 0.86, 1.08), nb.ramp(nb.noise(pos, 2.2, 1.0), 0.3, 0.7, 0.93, 1.06))
        out["color"] = nb.mix(stain, nb.scale_rgb(NB.rgb(col), tone), (0.3, 0.26, 0.2, 1))
        out["height"] = nb.add(nb.mul(folds, 0.8), nb.mul(weave, 0.2))
        out["hstr"], out["hdist"] = 0.9, 0.02
    elif pat == "panels":
        c, seam = nb.brick(uv, 1.6, 0.8, 0.032, nb.rgb(col, 0.92), nb.rgb(col, 1.06), nb.rgb(col, 0.4), offset=0.0, smooth=0.0)
        bolts = nb.grid_dots(nb.add(u, 0.08), nb.add(v, 0.08), 0.8, 0.8, 0.022)
        out["color"] = nb.mix(nb.mul(bolts, 0.6), c, NB.rgb(col, 0.55))
        out["height"] = nb.add(nb.sub(1.0, seam), nb.mul(bolts, 0.5))
        out["hstr"], out["hdist"] = 0.8, 0.01
    elif pat == "seams":
        # Stehfalzblech: Rippe alle 55 cm mit Licht- und Schattenkante, Stoß alle 3 m, Ton je Bahn
        rib = nb.lines(u, 0.55, 0.05)
        shadow = nb.lines(nb.sub(u, 0.05), 0.55, 0.045)
        joint = nb.lines(v, 3.0, 0.035)
        lane = nb.vec(nb.math("FLOOR", nb.div(u, 0.55)), nb.math("FLOOR", nb.div(v, 3.0)), 0.0)
        tone = nb.ramp(nb.noise(lane, 5.0, 1.0), 0.3, 0.7, 0.93, 1.06)
        var = nb.ramp(nb.noise(pos, 0.8, 2.0), 0.3, 0.7, 0.92, 1.05)
        k = nb.mul(nb.mul(tone, var), nb.add(1.0, nb.sub(nb.mul(rib, 0.16), nb.add(nb.mul(shadow, 0.2), nb.mul(joint, 0.16)))))
        out["color"] = nb.scale_rgb(NB.rgb(col), k)
        out["height"] = nb.sub(nb.mul(rib, 1.0), nb.mul(joint, 0.3))
        out["hstr"], out["hdist"] = 0.8, 0.015
    elif pat == "felt":
        # Bitumenbahnen, 1 m breit, überlappende Nähte, eingestreuter Kies, ausgeblichene Flecken
        seam = nb.lines(u, 1.0, 0.05)
        lap = nb.lines(nb.sub(u, 0.06), 1.0, 0.06)
        grit = nb.lt(nb.voronoi(pos, 22.0), 0.22)
        fade = nb.ramp(nb.noise(pos, 0.7, 3.0), 0.4, 0.75, 0.0, 0.35)
        k = nb.mul(nb.add(1.0, nb.sub(nb.mul(seam, 0.35), nb.mul(lap, 0.15))), nb.add(1.0, nb.mul(grit, 0.55)))
        tone = nb.scale_rgb(NB.rgb(col), k)
        out["color"] = nb.mix(fade, tone, (0.34, 0.33, 0.31, 1))
        out["height"] = nb.add(nb.mul(seam, 0.8), nb.mul(grit, 0.3))
        out["hstr"], out["hdist"] = 0.8, 0.012
        out["rough"] = nb.mul(fade, 0.05)
    elif pat == "membrane":
        # geschweißte Dachbahn, 2 m breit, leicht erhabene Naht, Pfützenränder
        seam = nb.lines(u, 2.0, 0.06)
        puddle = nb.ramp(nb.noise(pos, 0.9, 2.0), 0.6, 0.64, 0.0, 1.0)
        rim = nb.mul(puddle, nb.sub(1.0, nb.ramp(nb.noise(pos, 0.9, 2.0), 0.64, 0.68, 0.0, 1.0)))
        k = nb.mul(nb.ramp(nb.noise(pos, 0.5, 2.0), 0.3, 0.7, 0.94, 1.04), nb.sub(1.0, nb.add(nb.mul(seam, 0.12), nb.mul(rim, 0.25))))
        out["color"] = nb.scale_rgb(NB.rgb(col), k)
        out["height"] = nb.mul(seam, 0.6)
        out["hstr"], out["hdist"] = 0.6, 0.01
        out["rough"] = nb.mul(puddle, -0.25)
    elif pat == "ground":
        pebble = nb.lt(nb.voronoi(pos, 9.0), 0.18)
        patch = nb.ramp(nb.noise(pos, 0.5, 3.0), 0.3, 0.7, 0.82, 1.1)
        out["color"] = nb.mix(nb.mul(pebble, 0.5), nb.scale_rgb(NB.rgb(col), patch), NB.rgb(col, 1.35))
        out["height"] = nb.add(nb.mul(pebble, 0.6), nb.mul(nb.noise(pos, 4.0, 4.0), 0.4))
        out["hstr"], out["hdist"] = 0.8, 0.02
    elif pat == "rock":
        crack = nb.ramp(nb.voronoi(pos, 1.6, "DISTANCE_TO_EDGE"), 0.0, 0.05, 1.0, 0.0)
        tone = nb.mul(nb.ramp(nb.noise(pos, 2.0, 6.0), 0.3, 0.7, 0.8, 1.15), nb.sub(1.0, nb.mul(crack, 0.4)))
        out["color"] = nb.scale_rgb(NB.rgb(col), tone)
        out["height"] = nb.add(nb.noise(pos, 2.5, 8.0), nb.mul(crack, -0.5))
        out["hstr"], out["hdist"] = 1.0, 0.05
    elif pat == "plaster":
        out["height"] = nb.noise(pos, 25.0, 6.0)
        out["hstr"], out["hdist"] = 0.3, 0.004
    elif pat == "rust":
        out["color"] = nb.scale_rgb(NB.rgb(col), nb.ramp(nb.noise(pos, 6.0, 6.0), 0.45, 0.7, 0.75, 1.15))
        out["height"] = nb.noise(pos, 6.0, 6.0)
        out["hstr"], out["hdist"] = 0.5, 0.006
    elif pat == "metal":
        px, py, pz2 = nb.sep(pos)
        sc = nb.noise(nb.vec(nb.mul(px, 12.0), nb.mul(py, 0.6), pz2), 6.0, 2.0)
        scratch = nb.mul(nb.ramp(sc, 0.7, 0.78), 0.4)
        out["color"] = nb.mix(scratch, NB.rgb(col), (0.55, 0.55, 0.55, 1))
        out["rough"] = nb.mul(scratch, -0.15)
    return out


def bake_opts():
    """Backeinstellungen für Gebäude: Muster, tiefe Kontaktschatten, gerundete Kanten.
    SF_SAMPLES und SF_TEX (Umgebungsvariablen) erlauben schnelle Proben."""
    return dict(samples=int(os.environ.get("SF_SAMPLES", "16")), hook=hook, ao_dist=1.1, bevel_normals=True)


def tex_size(size):
    return int(os.environ.get("SF_TEX", size))
