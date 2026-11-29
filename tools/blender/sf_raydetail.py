"""Detail-Durchgang für Rundbauten (Kapseln, Hangarbögen, Türme, Ringe, Kuppeln).

sf_detail gliedert quaderförmige Baukörper über ihre Hüllquader. Westbund-Gebäude sind aber oft rund; dort tasten
Strahlen die Oberfläche ab, und Wand- und Dachteile sitzen bündig auf der getroffenen Fläche, nach ihrer Normale
gedreht. Aufruf aus sf_detail.detail_pass:  RD.ray_pass(c, bodies)
"""
import bpy, math, os
from mathutils import Vector
import sf_common as S
import sf_detail as D


def ray_pass(c, bodies):
    body_obs = {b.ob for b in bodies}
    base_obs = getattr(c, "orig", None) or {o.ob for o in c.boxes if o.ob is not None}
    dbg = bool(os.environ.get("SF_DETAILDBG"))
    core = [o for o in c.boxes if o.ob is not None and not o.ob.name.startswith(D.SKIP_NAMES) and o.mx.z > 1.0]
    if not core:
        return
    mn = Vector((min(o.mn.x for o in core), min(o.mn.y for o in core), 0.0))
    mx = Vector((max(o.mx.x for o in core), max(o.mx.y for o in core), max(o.mx.z for o in core)))
    ctr = (mn + mx) / 2
    R = max(mx.x - mn.x, mx.y - mn.y) + 4.0
    scene = bpy.context.scene

    def cast(origin, direction, dist=80.0):
        bpy.context.view_layer.update()
        deps = bpy.context.evaluated_depsgraph_get()
        ok, loc, nrm, idx, ob, _ = scene.ray_cast(deps, origin, direction, distance=dist)
        if not ok or ob is None:
            return None
        k = ""
        try:
            me = ob.evaluated_get(deps).data
            mi = me.polygons[idx].material_index
            mats = ob.data.materials
            k = mats[mi].name if mi < len(mats) and mats[mi] is not None else ""
        except Exception:
            k = D._key(ob)
        return loc, nrm.normalized(), ob, k

    def good(h):
        return (h is not None and h[2] in base_obs and h[2] not in body_obs
                and not h[2].name.startswith(D.SKIP_NAMES) and h[3].startswith(D.WALL_KEYS + ("Steel",)))

    # ---- Wände: radial von außen zur Mitte
    cands = []
    for i in range(32):
        a = i * math.tau / 32 + c.rng.uniform(-0.05, 0.05)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        for z in (1.15, 1.8, 2.5, 3.3):
            if z > mx.z - 0.4:
                continue
            h = cast(Vector((ctr.x, ctr.y, z)) + d * R, -d)
            if not good(h):
                continue
            loc, n, ob, k = h
            if abs(n.z) > 0.3 or n.dot(d) < 0.55:
                continue
            cands.append((loc, Vector((n.x, n.y, 0.0)).normalized(), ob))
    c.rng.shuffle(cands)
    perim = 2 * ((mx.x - mn.x) + (mx.y - mn.y))
    want = max(2, min(9, int(perim / 3.5)))
    kinds = {"west": ["grille", "lamp", "strip", "box", "cam", "grille", "lamp"],
             "red": ["grille", "box", "lamp", "grille", "box"],
             "shadow": ["lamp", "box", "lamp"]}[c.fac]
    placed = []
    k = 0
    for (loc, n, ob) in cands:
        if len(placed) >= want:
            break
        if any((loc - p).length < 1.4 for p in placed):
            continue
        for q in range(len(kinds)):
            kind = kinds[(k + q) % len(kinds)]
            if _wall_item(c, cast, kind, loc, n, ob):
                placed.append(loc)
                k += q + 1
                break

    # ---- Dächer: von oben, waagrechte freie Flächen
    roofs = []
    step = 0.55
    nx, ny = int((mx.x - mn.x) / step) + 1, int((mx.y - mn.y) / step) + 1
    for i in range(nx):
        for j in range(ny):
            x, y = mn.x + (i + 0.5) * step, mn.y + (j + 0.5) * step
            h = cast(Vector((x, y, mx.z + 6.0)), Vector((0, 0, -1)))
            if not good(h):
                continue
            loc, n, ob, kk = h
            if n.z < 0.97 or loc.z < 1.2:
                continue
            roofs.append((loc, ob))
    if dbg:
        for (loc, ob) in roofs:
            print("ROOF %-16s z=%.2f (%.1f, %.1f)" % (ob.name[:16], loc.z, loc.x, loc.y))
    c.rng.shuffle(roofs)
    rkinds = {"west": ["ac", "antenna", "dish", "vent", "solar", "ac"],
              "red": ["vent", "antenna", "ac", "chimney", "vent"],
              "shadow": ["barrels", "crate", "tarp"]}[c.fac]
    rwant = max(1, min(6, len(roofs) // 10))
    done = []
    k = 0
    tries = 0
    while len(done) < rwant and tries < len(rkinds) * 3:
        kind = rkinds[k % len(rkinds)]
        k += 1
        tries += 1
        for (loc, ob) in roofs:
            if any((loc - p).length < 1.0 for p in done):
                continue
            if _roof_item(c, cast, kind, loc, ob):
                done.append(loc)
                break
    print("RAYDETAIL %s: %d Wand, %d Dach (Kandidaten %d/%d)" % (c.fac, len(placed), len(done), len(cands), len(roofs)))


def _obox(ctr, w, dpt, h, n):
    """Achsparallele Hülle eines nach der Normale n gedrehten Quaders (w quer, dpt entlang n)."""
    t = Vector((-n.y, n.x, 0.0))
    hx = abs(t.x) * w / 2 + abs(n.x) * dpt / 2
    hy = abs(t.y) * w / 2 + abs(n.y) * dpt / 2
    return D.Box((ctr.x - hx, ctr.y - hy, ctr.z - h / 2), (ctr.x + hx, ctr.y + hy, ctr.z + h / 2))


def _flush(cast, loc, n, w, z):
    """Liegt ein w breites Teil hier an der (evtl. gekrümmten) Wand an? Beide Enden prüfen."""
    t = Vector((-n.y, n.x, 0.0))
    for s in (-1, 1):
        o = Vector((loc.x, loc.y, z)) + t * (s * w / 2) + n * 0.6
        h = cast(o, -n, 1.2)
        if h is None or abs((h[0] - o).length - 0.6) > 0.07:
            return False
    return True


def _wall_item(c, cast, kind, loc, n, ob):
    rz = math.atan2(n.x, -n.y)
    t = Vector((-n.y, n.x, 0.0))
    m = c.m
    fl = cast(Vector((loc.x, loc.y, loc.z)) + n * 0.45, Vector((0, 0, -1)), 6.0)
    floor = fl[0].z if fl is not None else 0.0
    if kind == "grille":
        gw, gh, dpt = 0.62, 0.42, 0.06
        z = loc.z
        if not _flush(cast, loc, n, gw, z):
            return False
        cc = Vector((loc.x, loc.y, z)) + n * (dpt / 2 - 0.01)
        if not c.free(_obox(cc, gw + 0.1, dpt + 0.04, gh + 0.1, n), 0.0, ignore=ob):
            return False
        c.box("Gitterrahmen", (gw, dpt, gh), cc, m["steel"] if c.fac != "shadow" else m["unit"], 0.01, rot=(0, 0, rz))
        for q in range(4):
            zz = z - gh / 2 + 0.08 + q * (gh - 0.16) / 3
            c.box("Lamelle", (gw - 0.08, 0.05, 0.03), Vector((loc.x, loc.y, zz)) + n * (dpt + 0.005), m["dark"], 0.0,
                  rot=(0.6, 0, rz))
        return True
    if kind == "box":
        bw, bd, bh = 0.4, 0.16, 0.5
        z = floor + 1.05
        if z + bh / 2 > loc.z + 0.6 or not _flush(cast, loc, n, bw, z):
            return False
        cc = Vector((loc.x, loc.y, z)) + n * (bd / 2 - 0.01)
        pr = _obox(cc, bw + 0.08, bd + 0.04, bh + 0.08, n)
        pr.mn.z = floor + 0.1
        if not c.free(pr, 0.0, ignore=ob):
            return False
        c.box("Schaltkasten", (bw, bd, bh), cc, m["unit"] if c.fac != "red" else m["pipe"], 0.012, rot=(0, 0, rz))
        c.box("Griff", (0.03, 0.03, 0.12), cc + n * (bd / 2 + 0.01) + t * 0.12, m["dark"], 0.0, rot=(0, 0, rz))
        lc = Vector((loc.x, loc.y, 0)) + n * 0.05 - t * 0.1
        L = z - bh / 2 - floor
        if L > 0.05:
            c.cyl("Leitung", 0.025, L, (lc.x, lc.y, floor + L / 2), m["dark"], 6)
        return True
    if kind == "lamp":
        z = min(loc.z + 0.6, floor + 2.6)
        if not _flush(cast, loc, n, 0.12, z):
            return False
        cc = Vector((loc.x, loc.y, z)) + n * 0.16
        if not c.free(D.Box((cc.x - 0.2, cc.y - 0.2, z - 0.25), (cc.x + 0.2, cc.y + 0.2, z + 0.15)), 0.0, ignore=ob):
            return False
        c.box("Lampenarm", (0.04, 0.16, 0.04), Vector((loc.x, loc.y, z + 0.08)) + n * 0.08, m["dark"], 0.0, rot=(0, 0, rz))
        c.box("Lampenschirm", (0.2, 0.2, 0.06), (cc.x, cc.y, z + 0.04), m["unit"] if c.fac == "west" else m["dark"], 0.01,
              rot=(0, 0, rz))
        c.box("Lampe", (0.14, 0.14, 0.04), (cc.x, cc.y, z), m["lamp"], 0.0, rot=(0, 0, rz))
        return True
    if kind == "strip":
        L = 1.1
        z = loc.z + 0.35
        if not _flush(cast, loc, n, L, z):
            return False
        cc = Vector((loc.x, loc.y, z)) + n * 0.015
        if not c.free(_obox(cc, L + 0.1, 0.06, 0.12, n), 0.0, ignore=ob):
            return False
        c.box("Leuchtbandfassung", (L + 0.06, 0.03, 0.1), cc - n * 0.005, m["steel"], 0.0, rot=(0, 0, rz))
        c.box("Leuchtband", (L, 0.04, 0.06), cc, m["accent"], 0.0, rot=(0, 0, rz))
        return True
    if kind == "cam":
        z = min(loc.z + 0.8, floor + 2.9)
        if not _flush(cast, loc, n, 0.1, z):
            return False
        cc = Vector((loc.x, loc.y, z)) + n * 0.2
        if not c.free(D.Box((cc.x - 0.25, cc.y - 0.25, z - 0.2), (cc.x + 0.25, cc.y + 0.25, z + 0.15)), 0.0, ignore=ob):
            return False
        c.box("Kamerahalter", (0.05, 0.22, 0.05), Vector((loc.x, loc.y, z)) + n * 0.1, m["dark"], 0.0, rot=(0, 0, rz))
        c.box("Kamera", (0.12, 0.26, 0.12), cc + n * 0.04 + Vector((0, 0, -0.06)), m["unit"], 0.02, rot=(-0.35, 0, rz))
        c.box("Kameralinse", (0.07, 0.02, 0.07), cc + n * 0.18 + Vector((0, 0, -0.1)), m["glass"], 0.0, rot=(-0.35, 0, rz))
        return True
    return False


def _roof_item(c, cast, kind, loc, ob):
    sizes = {"ac": (0.9, 0.65, 0.5), "vent": (0.4, 0.4, 0.6), "dish": (0.7, 0.7, 0.9), "chimney": (0.5, 0.5, 1.0),
             "barrels": (0.9, 0.5, 0.9), "crate": (0.7, 0.6, 0.55), "tarp": (1.0, 0.7, 0.35),
             "antenna": (0.5, 0.5, 2.3), "solar": (1.3, 0.9, 0.5)}
    sw, sd, sh = sizes[kind]
    x, y, top = loc.x, loc.y, loc.z
    zs = []
    for (dx, dy) in ((-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)):   # Auflage unter der ganzen Grundfläche?
        h = cast(Vector((x + dx * (sw / 2 + 0.05), y + dy * (sd / 2 + 0.05), top + 3.0)), Vector((0, 0, -1)), 3.6)
        if h is None or h[0].z < top - 0.45 or h[0].z > top + 0.05:
            if os.environ.get("SF_DETAILDBG"):
                print("ROOFFAIL %s %s Ecke %s" % (kind, ob.name, None if h is None else (h[2].name, round(h[0].z, 2))))
            return False
        zs.append(h[0].z)
    lo, hi = min(zs), max(zs)
    if hi - lo > 0.06:
        # gewölbtes Dach: Montagerahmen gleicht die Wölbung aus, das Gerät steht waagrecht darauf
        frame = D.Box((x - sw / 2 - 0.08, y - sd / 2 - 0.08, hi + 0.02), (x + sw / 2 + 0.08, y + sd / 2 + 0.08, hi + sh + 0.25))
        if not c.free(frame, 0.0, ignore=ob):
            return False
        fh = hi - lo + 0.08
        c.box("Montagerahmen", (sw + 0.1, sd + 0.1, 0.06), (x, y, hi + 0.05), c.m["dark"], 0.005)
        for (dx, dy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            c.box("Rahmenfuss", (0.06, 0.06, fh), (x + dx * sw / 2, y + dy * sd / 2, hi + 0.05 - fh / 2), c.m["dark"], 0.0)
        top = hi + 0.08
    if kind not in ("antenna", "solar"):
        fake = D.Box((x - sw / 2 - 0.3, y - sd / 2 - 0.3, top - 1.0), (x + sw / 2 + 0.3, y + sd / 2 + 0.3, top), ob)
        return D._roof_item(c, fake, kind, x, y, top)
    probe = D.Box((x - sw / 2 - 0.1, y - sd / 2 - 0.1, top + 0.05), (x + sw / 2 + 0.1, y + sd / 2 + 0.1, top + sh + 0.2))
    if not c.free(probe, 0.0, ignore=ob):
        return False
    m = c.m
    z = top + 0.02
    if kind == "antenna":
        red = S.material("LightRed", (1.0, 0.12, 0.06), 0.0, 0.3, 0.0, 0.0, 6.0)
        c.box("Antennenfuss", (0.36, 0.36, 0.06), (x, y, z + 0.03), m["dark"], 0.005)
        c.cyl("Antennenmast", 0.035, sh - 0.1, (x, y, z + (sh - 0.1) / 2), m["steel"], 8)
        for q, zz in enumerate((0.9, 1.5)):
            c.box("Antennenquerstab", (0.5 - q * 0.14, 0.025, 0.025), (x, y, z + zz), m["steel"], 0.0)
        c.cyl("Antennenspitze", 0.05, 0.08, (x, y, z + sh - 0.05), red, 8)
        for (dx, dy) in ((-1, 0), (1, 0), (0, 1)):
            c.cyl("Abspannung", 0.008, 1.1, (x + dx * 0.16, y + dy * 0.16, z + 0.5), m["dark"], 4, rot=(-dy * 0.28, dx * 0.28, 0))
    else:
        cell = S.material("SolarCell", (0.03, 0.06, 0.14), 0.6, 0.2, 0.0, 0.1)
        for q in range(2):
            c.box("Solarstuetze", (0.05, 0.05, 0.3 + q * 0.25), (x, y - sd / 2 + 0.1 + q * (sd - 0.2), z + 0.15 + q * 0.12),
                  m["dark"], 0.0)
        c.box("Solarrahmen", (sw, sd, 0.05), (x, y, z + 0.42), m["steel"], 0.005, rot=(-0.35, 0, 0))
        c.box("Solarzellen", (sw - 0.08, sd - 0.08, 0.02), (x, y, z + 0.455), cell, 0.0, rot=(-0.35, 0, 0))
    return True
