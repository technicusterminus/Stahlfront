"""Truppentransporter (Blender): Radpanzer, Transporthubschrauber, Landungsboot.

blender -b -P tools/blender/make_transports.py -- <projektordner> <apc|heli_transport|landingcraft>
Ergebnis: models/units/<modell>.glb (vorne = -Y; Radpanzer und Heli stehen auf z 0 bzw. schweben um den Ursprung, Boot: Wasserlinie z 0).
Bewegliche Teile: Turret, Barrel, Muzzle, Wheel*, Rotor_A, Rotor_B, Spin.
"""
import math, os, sys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bpy
import sf_common as S
import sf_bld as B

which, P = B.setup(57)
m = B.mats()
DK, ST, YE, GLS, LR, LW, RB, WH = m.DK, m.ST, m.YE, m.GLS, m.LR, m.LW, m.RB, m.WH
TP = B.M("TeamPaint", (0.6, 0.62, 0.58), 0.35, 0.55, 0.5, 0.5)
TM = B.M("TeamMarking", (0.6, 0.62, 0.58), 0.1, 0.55, 0.4, 0.4)
HU = B.M("TransportHull", (0.33, 0.36, 0.3), 0.35, 0.62, 0.55, 0.6)
HU2 = B.M("TransportPlate", (0.24, 0.27, 0.23), 0.4, 0.6, 0.6, 0.6)
CV = B.M("Canvas", (0.42, 0.39, 0.28), 0.0, 0.95, 0.2, 0.6)
DECK = B.M("CargoDeck", (0.17, 0.18, 0.18), 0.4, 0.7, 0.7, 0.7)
LG = B.M("GlowGreen", (0.4, 1.0, 0.2), 0.0, 0.3, 0.0, 0.0, 3.0)
BORE = B.M("Bore", (0.01, 0.01, 0.01), 0.2, 0.9, 0.0, 0.0)
extras = []


def side(prof, half_w, mat, x=0.0, bevel=0.06, parts=None):
    """Seitenprofil [(vorwärts, hoch), ...] quer zur Fahrtrichtung ausgezogen."""
    o = S.prism_xz("Side", [(-f, u) for f, u in prof], half_w * 2.0, (x, 0, 0), mat, bevel, rot=(0, 0, math.pi / 2))
    (P if parts is None else parts).append(o)
    return o


def box(size, loc, mat, bevel=0.02, rot=(0, 0, 0), parts=None):
    o = S.box("Box", size, loc, mat, bevel, rot=rot)
    (P if parts is None else parts).append(o)
    return o


def cyl(r, depth, loc, mat, seg=14, rot=(0, 0, 0), r2=None, parts=None):
    o = S.cyl("Cyl", r, depth, loc, mat, seg, r2=r2, rot=rot)
    (P if parts is None else parts).append(o)
    return o


def ball(r, loc, mat, scale=(1, 1, 1), parts=None, segs=18, rings=10):
    o = S.sphere("Ball", r, loc, mat, scale=scale, segs=segs, rings=rings)
    (P if parts is None else parts).append(o)
    return o


AX = (0, math.pi / 2, 0)      # quer
AY = (math.pi / 2, 0, 0)      # längs


def finish(name, cam, tgt):
    hull = P[0]
    S.join_into(hull, P[1:])
    hull.name = "Hull"
    tex = B.tex_dir(name)
    S.bake(hull, 1024, tex)
    S.export(os.path.join(B.root_dir, "models", "units", "%s.glb" % name), [hull] + extras)
    S.preview(os.path.join(B.root_dir, "shots", "%s_preview.png" % name), target=tgt, cam_loc=cam, lens=48)
    print("TRANSPORT_OK", name)


if which == "apc":
    # Achträdriger Schützenpanzer: gekantete Wanne, hoher Kampfraum, Heckrampe, kleiner MG-Turm
    side([(2.75, 0.85), (2.35, 1.45), (1.35, 1.86), (-2.55, 1.9), (-2.75, 1.7), (-2.65, 0.75), (1.95, 0.6)], 0.98, TP, bevel=0.07)
    # überstehende Seitenwände oberhalb der Räder
    for sx in (-1, 1):
        side([(2.2, 1.18), (1.35, 1.78), (-2.5, 1.82), (-2.62, 1.2)], 0.17, TP, x=sx * 1.12, bevel=0.06)
        box((0.05, 1.15, 0.42), (sx * 1.31, 0.75, 1.5), HU, 0.015)
        box((0.05, 1.0, 0.42), (sx * 1.31, -0.42, 1.5), HU2, 0.015)
        box((0.05, 0.62, 0.42), (sx * 1.31, 1.75, 1.5), HU2, 0.015)
        for y in (0.2, 0.75, 1.3):
            cyl(0.06, 0.05, (sx * 1.35, y, 1.6), DK, 10, AX)          # Schießluken
        box((0.1, 4.3, 0.07), (sx * 1.22, 0.25, 1.17), DK, 0.01)       # Kotflügelkante
        cyl(0.05, 1.5, (sx * 1.36, 1.0, 1.27), ST, 8, AY)              # Abschleppstange
        box((0.16, 0.4, 0.3), (sx * 0.8, 2.78, 1.45), HU2, 0.03)
        ball(0.06, (sx * 0.82, 2.99, 1.45), LR, segs=8, rings=5)
        ball(0.11, (sx * 0.72, -2.56, 1.28), LW, segs=10, rings=6)
        box((0.26, 0.06, 0.2), (sx * 0.72, -2.6, 1.28), DK, 0.01)
        cyl(0.07, 0.3, (sx * 0.85, -1.9, 1.75), ST, 8, (0.5, 0, 0))
        for k in range(3):
            cyl(0.055, 0.26, (sx * (0.72 + k * 0.13), -0.95, 2.02), DK, 8, (0.7, 0, sx * 0.5))   # Nebelwerfer
    # Bug: Wellenbrecher, Winde, Fahrerluke mit Winkelspiegeln
    box((1.7, 0.06, 0.5), (0, -2.36, 1.62), HU2, 0.02, rot=(-0.95, 0, 0))
    box((0.5, 0.12, 0.2), (0, -2.72, 0.98), DK, 0.03)
    cyl(0.28, 0.1, (-0.45, -1.2, 1.9), HU2, 18)
    for k in (-1, 0, 1):
        box((0.16, 0.07, 0.1), (-0.45 + k * 0.2, -1.52 + abs(k) * 0.05, 1.88), GLS, 0.01, rot=(0, 0, -k * 0.35))
    # Heckrampe mit Scharnieren, Tür und Griffen
    box((1.5, 0.08, 1.05), (0, 2.76, 1.22), HU2, 0.02)
    box((0.62, 0.06, 0.82), (0, 2.82, 1.2), TP, 0.02)
    box((0.05, 0.06, 0.22), (0.2, 2.87, 1.25), ST, 0.0)
    for sx in (-0.6, 0.6):
        cyl(0.07, 0.24, (sx, 2.82, 0.72), ST, 10, AX)
    # Dach: zwei Truppenluken, Gepäckkörbe, Planen, Antennen
    for sx in (-0.48, 0.48):
        box((0.78, 1.05, 0.06), (sx, 1.75, 1.95), HU2, 0.02)
        box((0.5, 0.05, 0.05), (sx, 1.35, 2.0), ST, 0.0)
        cyl(0.16, 1.0, (sx * 1.75, 0.65, 2.02), CV, 12, AY)
    box((0.45, 0.55, 0.28), (0.62, 2.5, 2.02), CV, 0.05)
    box((0.4, 0.42, 0.24), (-0.1, 2.52, 2.0), HU2, 0.03)
    cyl(0.014, 1.9, (-0.85, 2.3, 2.85), DK, 6)
    cyl(0.014, 1.4, (0.9, 2.2, 2.6), DK, 6)
    cyl(0.1, 1.3, (1.1, -0.5, 1.95), ST, 10, AY)
    cyl(0.12, 0.45, (1.1, -0.35, 1.95), DK, 10, AY)
    for y in (-1.85, -0.62, 0.85, 2.05):
        cyl(0.09, 2.0, (0, y, 0.52), DK, 8, AX)
    # Räder als eigene Teile, damit sie rollen
    n = 0
    for y in (-1.85, -0.62, 0.85, 2.05):
        for sx in (-1, 1):
            W = []
            c = (sx * 1.1, y, 0.52)
            W.append(S.cyl("Tire", 0.52, 0.36, c, RB, 22, bevel=0.05, rot=AX))
            for k in range(14):
                a = math.tau * k / 14
                W.append(S.box("Lug", (0.38, 0.07, 0.07), (c[0], c[1] + math.cos(a) * 0.52, c[2] + math.sin(a) * 0.52), RB, 0.0, rot=(a, 0, 0)))
            W.append(S.cyl("Rim", 0.3, 0.38, c, HU2, 14, rot=AX))
            W.append(S.cyl("Hub", 0.12, 0.44, c, ST, 10, rot=AX))
            for k in range(6):
                a = math.tau * k / 6
                W.append(S.cyl("Bolt", 0.025, 0.41, (c[0], c[1] + math.cos(a) * 0.2, c[2] + math.sin(a) * 0.2), ST, 6, rot=AX))
            extras.append(B.part("Wheel%d" % n, W, c))
            n += 1
    # Turm
    T, BR = [], []
    cyl(0.56, 0.16, (0, -0.25, 1.96), HU2, 24, parts=T)
    T.append(S.cast_body("TBody", 0.5, 0.62, 0.5, 0.42, (0, -0.25, 2.02), TM, top=0.78))
    box((0.26, 0.3, 0.22), (0.4, -0.05, 2.45), DK, 0.03, parts=T)
    box((0.18, 0.03, 0.12), (0.4, -0.21, 2.46), GLS, 0.0, parts=T)
    box((0.3, 0.5, 0.24), (-0.5, -0.1, 2.2), HU2, 0.03, parts=T)
    cyl(0.2, 0.05, (-0.08, 0.05, 2.47), HU2, 14, parts=T)
    cyl(0.045, 1.25, (0, -1.25, 2.26), ST, 12, AY, parts=BR)
    cyl(0.075, 0.5, (0, -0.95, 2.26), DK, 12, AY, parts=BR)
    cyl(0.07, 0.2, (0, -1.86, 2.26), DK, 12, AY, parts=BR)
    cyl(0.03, 0.03, (0, -1.965, 2.26), BORE, 10, AY, parts=BR)
    turret = B.part("Turret", T, (0, -0.25, 1.9))
    barrel = B.part("Barrel", BR, (0, -0.75, 2.26), turret)
    mz = S.empty("Muzzle", (0, -2.05, 2.26), turret)
    extras.extend([turret, barrel, mz])
    finish("apc", (-7.5, -8.5, 5.2), (0, 0, 1.1))

elif which == "heli_transport":
    # Tandemrotor-Hubschrauber: langer Laderaum, zwei Pylone, Heckrampe, Seitentanks, vier Räder
    side([(3.35, -0.35), (3.1, 0.28), (2.5, 0.72), (-2.7, 0.78), (-3.35, 0.7), (-3.2, 0.1), (-2.2, -0.85), (2.6, -0.85)], 0.9, TP, bevel=0.26)
    ball(0.95, (0, -2.6, -0.05), TP, (0.94, 1.05, 0.82))
    # Kanzelverglasung mit Rahmen
    ball(0.93, (0, -2.75, 0.06), GLS, (0.9, 1.05, 0.76))
    box((0.07, 1.5, 1.5), (0, -2.8, 0.1), HU2, 0.02)
    for sx in (-1, 1):
        box((0.06, 0.07, 1.1), (sx * 0.62, -3.15, 0.1), HU2, 0.01, rot=(0, 0, sx * 0.5))
        side([(1.9, -0.75), (1.7, -0.2), (-2.3, -0.2), (-2.6, -0.75)], 0.2, HU, x=sx * 1.02, bevel=0.12)   # Seitentanks
        for k in range(6):
            cyl(0.15, 0.06, (sx * 0.91, -1.55 + k * 0.68, 0.28), GLS, 14, AX)
            cyl(0.185, 0.04, (sx * 0.9, -1.55 + k * 0.68, 0.28), HU2, 14, AX)
        box((0.05, 0.85, 1.05), (sx * 0.905, -1.95, -0.05), HU2, 0.02)                      # Bordtür
        box((0.04, 2.6, 0.12), (sx * 0.915, 0.3, 0.0), WH, 0.0)
        cyl(0.27, 1.5, (sx * 0.72, 2.35, 1.12), HU2, 16, AY)                                 # Triebwerke
        cyl(0.2, 0.18, (sx * 0.72, 3.14, 1.12), DK, 14, AY)
        cyl(0.28, 0.2, (sx * 0.72, 1.55, 1.12), DK, 16, AY)
        for y, r in ((-1.55, 0.3), (1.85, 0.3)):
            cyl(r, 0.2, (sx * 1.15, y, -1.0), RB, 16, AX)
            cyl(r * 0.5, 0.23, (sx * 1.15, y, -1.0), ST, 12, AX)
            cyl(0.06, 0.5, (sx * 1.0, y, -0.85), ST, 8, (0, sx * 0.5, 0))
        ball(0.06, (sx * 1.24, 0.2, -0.45), LR if sx < 0 else LG, segs=8, rings=5)
    # Pylone für die beiden Rotoren, der hintere steht höher
    side([(2.65, 0.55), (2.3, 1.25), (1.55, 1.3), (0.85, 0.7)], 0.3, TP, bevel=0.14)
    side([(-1.35, 0.65), (-2.0, 1.75), (-2.95, 1.9), (-3.45, 0.75), (-3.3, 0.5)], 0.32, TP, bevel=0.14)
    box((0.42, 3.0, 0.2), (0, 0.4, 0.86), HU2, 0.07)                                         # Antriebswelle
    box((0.5, 0.05, 0.35), (0, 3.4, 1.35), YE, 0.0, rot=(-0.12, 0, 0))
    # Heckrampe
    box((1.5, 1.25, 0.1), (0, 2.78, -0.42), HU2, 0.02, rot=(0.72, 0, 0))
    for sx in (-0.45, 0, 0.45):
        box((0.06, 1.1, 0.05), (sx, 2.82, -0.49), DK, 0.0, rot=(0.72, 0, 0))
    cyl(0.09, 0.5, (0.35, -3.35, -0.55), DK, 8, AY)
    ball(0.14, (0, -3.15, -0.72), DK, segs=12, rings=8)
    ball(0.08, (0, 0.9, 1.02), LR, segs=8, rings=5)
    cyl(0.012, 0.8, (0, -0.4, 1.2), DK, 6)
    for nm, y, z, twist in (("Rotor_A", -2.0, 1.48, 0.0), ("Rotor_B", 2.6, 2.08, math.pi / 3)):
        cyl(0.11, 0.34, (0, y, z - 0.16), DK, 10)
        R = [S.cyl("Hub", 0.2, 0.18, (0, y, z), DK, 14)]
        for k in range(3):
            a = twist + k * math.tau / 3
            for r0, ln, mat in ((0.45, 0.6, ST), (1.85, 2.4, DK), (3.2, 0.32, YE)):
                R.append(S.box("Blade", (0.1 if mat is ST else 0.26, ln, 0.045), (-math.sin(a) * r0, y + math.cos(a) * r0, z + 0.03), mat, 0.0, rot=(0, 0, a)))
        extras.append(B.part(nm, R, (0, y, z)))
    extras.append(S.empty("Muzzle", (0, -3.4, -0.5), None))
    finish("heli_transport", (-8.5, -9.5, 5.5), (0, 0, 0.4))

elif which == "landingcraft":
    # Landungsboot: flacher Kasten, offener Laderaum, hohe Bordwände, Bugrampe, Steuerstand achtern
    side([(4.0, 0.55), (3.5, -0.35), (-3.9, -0.45), (-4.1, 0.1), (-4.1, 0.7), (3.95, 0.7)], 1.62, HU, bevel=0.08)
    box((2.5, 5.6, 0.06), (0, -0.95, 0.72), DECK, 0.0)
    for k in range(9):
        box((2.4, 0.05, 0.03), (0, -3.4 + k * 0.6, 0.76), ST, 0.0)
    for sx in (-1, 1):
        side([(4.15, 0.45), (4.05, 1.5), (3.2, 1.75), (-4.05, 1.75), (-4.1, 0.2)], 0.17, TP, x=sx * 1.5, bevel=0.05)
        box((0.05, 5.6, 0.5), (sx * 1.69, -0.4, 1.28), HU, 0.02)
        box((0.46, 7.0, 0.07), (sx * 1.5, 0.45, 1.79), HU2, 0.02)
        for k in range(8):
            box((0.09, 0.1, 1.15), (sx * 1.7, -3.2 + k * 0.95, 0.95), HU2, 0.01)      # Spanten
        for k in range(4):
            cyl(0.24, 0.16, (sx * 1.8, -2.6 + k * 1.5, 0.75), RB, 16, AX)               # Reifenfender
            cyl(0.12, 0.18, (sx * 1.8, -2.6 + k * 1.5, 0.75), DK, 12, AX)
        box((0.34, 2.9, 0.1), (sx * 1.1, -0.5, 1.12), CV, 0.02)                         # Sitzbänke
        cyl(0.05, 1.7, (sx * 1.35, -3.65, 1.75), ST, 8, (0.75, 0, 0))                   # Rampenheber
        cyl(0.08, 0.25, (sx * 1.5, -3.5, 1.95), DK, 10)
        cyl(0.14, 0.6, (sx * 1.05, 3.9, 0.2), DK, 12, AY)
        for y in (-2.9, 3.6):
            cyl(0.07, 0.22, (sx * 1.5, y, 1.92), DK, 8)
            cyl(0.07, 0.22, (sx * 1.5, y + 0.3, 1.92), DK, 8)
        ball(0.07, (sx * 1.5, 1.7, 1.95), LR if sx > 0 else LG, segs=8, rings=5)
    # Bugrampe, leicht nach vorn geneigt, mit Trittleisten
    box((2.62, 0.14, 1.55), (0, -4.18, 1.02), HU2, 0.03, rot=(0.16, 0, 0))
    for k in range(5):
        box((2.3, 0.06, 0.05), (0, -4.27 + k * 0.045, 0.5 + k * 0.27), ST, 0.0)
    box((1.3, 0.04, 0.5), (0, -4.3, 1.12), WH, 0.01, rot=(0.16, 0, 0))
    # Steuerstand mit Fenstern rundum, Maschinenraum, Schornstein, Mast
    box((2.9, 1.5, 0.5), (0, 3.1, 1.0), HU, 0.06)
    side([(-2.1, 1.2), (-2.25, 2.95), (-3.7, 2.95), (-3.75, 1.2)], 0.78, HU2, x=-0.35, bevel=0.07)
    box((1.4, 0.05, 0.5), (-0.35, 2.13, 2.5), GLS, 0.0, rot=(0.08, 0, 0))
    for sx in (-1, 1):
        box((0.05, 1.05, 0.45), (-0.35 + sx * 0.79, 2.85, 2.5), GLS, 0.0)
        box((0.05, 0.06, 0.5), (-0.35 + sx * 0.8, 2.85, 2.5), HU2, 0.0)
    for x in (-0.82, -0.35, 0.12):
        box((0.05, 0.06, 0.52), (x, 2.11, 2.5), HU2, 0.0, rot=(0.08, 0, 0))
    box((1.85, 1.85, 0.1), (-0.35, 2.95, 3.0), TP, 0.03)
    cyl(0.17, 1.0, (0.95, 3.2, 1.7), DK, 14)
    cyl(0.2, 0.15, (0.95, 3.2, 2.2), HU2, 14)
    cyl(0.04, 1.4, (-0.35, 3.45, 3.7), ST, 8)
    ball(0.07, (-0.35, 3.45, 4.42), LW, segs=8, rings=5)
    ball(0.14, (0.35, 2.3, 3.15), LW, segs=10, rings=6)
    for k in range(3):
        box((0.45, 0.5, 0.4), (1.0 - (k % 2) * 0.05, 2.55 - k * 0.02, 1.45 + k * 0.0), CV, 0.04, rot=(0, 0, 0.1 * k))
    R = [S.cyl("RBase", 0.05, 0.2, (-0.35, 2.9, 3.15), ST, 8), S.box("RBar", (0.95, 0.12, 0.12), (-0.35, 2.9, 3.28), DK, 0.02)]
    extras.append(B.part("Spin", R, (-0.35, 2.9, 3.05)))
    extras.append(S.empty("Muzzle", (0, -3.0, 1.9), None))
    finish("landingcraft", (-8.5, -10, 6.5), (0, 0, 1.1))
else:
    raise SystemExit("unbekanntes Modell: %s" % which)
