extends RefCounted
## Kartenbeschreibung: Regler (Spec) und daraus abgeleitete Lage von Startpunkten und Rohstoffvorkommen.
##   size       Weltgröße in Metern (160 … 336)
##   water      Wasseranteil 0 … 1 (Mittelsee, Kanäle, Buchten, natürliche Seen)
##   islands    Inselreichtum 0 … 1 (Inseln im Meer)
##   resources  Rohstoffreichtum 0 … 1 (Menge je Vorkommen und Zahl zusätzlicher Vorkommen)
##   hills      Geländeunruhe 0 … 1 (Höhenunterschiede, Grate)
##   forest     Waldanteil 0 … 1
##   layout     Kartenform nach LAYOUT_NAMES
##   seed       Zufallszahl der Karte
##   dry_core   Radius (m) um die Kartenmitte, der trocken bleibt (Pässe, Hochebenen im Zentrum); 0 = aus
##   causeway   halbe Breite (m) eines Damms/einer Brücke quer über den Mittelsee; 0 = aus
##   causeway_deg  Richtung des Damms in Grad (0 = entlang der x-Achse)
##   passes     Zugänge zu den Lagern und Schneisen im Wald mitplanen
##   biome      Landschaftsprägung (Pflanzen, Farben, Schneegrenze, Tiere), siehe scripts/biome.gd; "" = Standard
##   seats      8 = große Karte mit acht Startplätzen (fünf bis acht Parteien); fehlt sonst
##   sites      Orte der Karte (Städte, Ruinen, Kuppel, Masten ...), siehe scripts/settlement.gd

const SIZE_MIN := 256
const SIZE_MAX := 640
const SIZE_EIGHT := 448    # Mindestgröße für fünf bis acht Parteien

static func default_spec() -> Dictionary:
	return {"name": "Standardkarte", "size": 240, "water": 0.5, "islands": 0.3, "resources": 0.5, "hills": 0.5, "forest": 0.5, "layout": 0, "seed": 7, "dry_core": 0.0, "causeway": 0.0, "causeway_deg": 0.0, "biome": "", "sites": []}

const LAYOUT_NAMES := ["Kreuzsee", "Windungen", "Getrennte Seen", "Uferkanal",
	"Ringinsel", "Zwillingsfluss", "Fjordland", "Windrad", "Flussdelta", "Tafelberge"]
const ROUTES := [
	"Vier Buchten münden in einen gemeinsamen See.",
	"Gewundene Kanäle verlängern die Wege am Ufer.",
	"Zwischen den Seen bleibt viel Platz für Landwege.",
	"Drei verbundene Ufer und eine offene Seite.",
	"Vier Landbrücken führen auf die zentrale Insel.",
	"Zwei Flussläufe trennen die Mitte von den Flanken.",
	"Vier tiefe Einschnitte führen vom Rand ins Landesinnere.",
	"Versetzte Buchten lassen gewundene Wege zur Mitte frei.",
	"Ein Strom teilt sich um eine lang gestreckte Insel.",
	"Zwischen vier Hochflächen kreuzen sich breite Täler."
]
# Name, Form, Landschaft, Größe, Wasser, Hügel, Wald, Rohstoffe, Seed
const REGIONS := [
	["Atoll der Gezeiten", 4, "tropical", 320, 0.64, 0.20, 0.56, 0.55, 4701],
	["Eisring", 4, "alpine", 400, 0.43, 0.62, 0.27, 0.43, 4702],
	["Zweistromland", 5, "marsh", 320, 0.52, 0.18, 0.38, 0.80, 4801],
	["Grenzkanäle", 5, "steppe", 384, 0.34, 0.33, 0.10, 0.38, 4802],
	["Wolfsfjord", 6, "boreal", 352, 0.47, 0.39, 0.45, 0.50, 4903],
	["Kap der Stürme", 6, "coast", 416, 0.69, 0.34, 0.25, 0.65, 4902],
	["Vier Winde", 7, "highland", 320, 0.39, 0.54, 0.31, 0.40, 5001],
	["Rosendorn", 7, "boreal", 384, 0.51, 0.25, 0.70, 0.62, 5103],
	["Smaragddelta", 8, "tropical", 352, 0.48, 0.22, 0.47, 0.75, 5505],
	["Schilfstrom", 8, "marsh", 416, 0.41, 0.15, 0.35, 0.44, 5102],
	["Rote Mesas", 9, "ashland", 320, 0.12, 0.43, 0.08, 0.53, 5302],
	["Himmelstreppe", 9, "alpine", 400, 0.18, 0.76, 0.46, 0.59, 5202],
]
const ARCH := [
	{"n": ["Kreuzsee", "Silberkreuz", "Morgenbucht", "Nordstern"], "l": 0, "w": 0.5, "i": 0.3, "r": 0.5, "h": 0.5, "f": 0.5, "passes": [3]},
	{"n": ["Windungen", "Schlangenbach", "Silberschleife", "Mäandertal"], "l": 1, "w": 0.55, "i": 0.35, "r": 0.5, "h": 0.4, "f": 0.6},
	{"n": ["Seenplatte", "Tausend Teiche", "Blaue Lagune", "Moorland"], "l": 2, "w": 0.75, "i": 0.5, "r": 0.5, "h": 0.3, "f": 0.5},
	{"n": ["Uferkanal", "Hafenring", "Küstenpass", "Kanalstadt"], "l": 3, "w": 0.6, "i": 0.2, "r": 0.5, "h": 0.5, "f": 0.4},
	{"n": ["Hochland", "Adlerhorst", "Felsplateau", "Nebelberge"], "l": 0, "w": 0.2, "i": 0.05, "r": 0.6, "h": 1.0, "f": 0.6, "passes": [0,1,2,3]},
	{"n": ["Inselmeer", "Korallenriff", "Archipel", "Perlenkette"], "l": 1, "w": 1.0, "i": 1.0, "r": 0.7, "h": 0.3, "f": 0.5},
	{"n": ["Waldwelt", "Schwarzwald", "Grünes Dach", "Jagdrevier"], "l": 2, "w": 0.3, "i": 0.1, "r": 0.5, "h": 0.5, "f": 1.0, "passes": [0,1,2,3]},
	{"n": ["Steppe", "Weites Land", "Goldene Ebene", "Staubfeld"], "l": 0, "w": 0.1, "i": 0.0, "r": 0.7, "h": 0.1, "f": 0.1},
	{"n": ["Schären", "Nordfjord", "Stürmische See", "Klippenküste"], "l": 3, "w": 0.85, "i": 0.9, "r": 0.4, "h": 0.6, "f": 0.4, "passes": [3]},
	{"n": ["Klamm", "Felsenschlucht", "Rotes Tal", "Eisenpass"], "l": 1, "w": 0.35, "i": 0.1, "r": 0.9, "h": 0.9, "f": 0.3},
]
const SIZES := [320, 400, 480, 560]
static var _presets: Array = []

## Die Standardkarten und das Küstengefecht für zwei Spieler.
static func presets() -> Array:
	if not _presets.is_empty():
		return _presets
	for a in ARCH.size():
		var A: Dictionary = ARCH[a]
		for v in 4:
			var jit = [0.0, 0.12, -0.1, 0.06][v]
			var sp = {
				"name": A["n"][v], "layout": A["l"], "size": SIZES[(a + v) % 4],
				"water": clamp(float(A["w"]) + jit, 0.0, 1.0), "islands": clamp(float(A["i"]) - jit * 0.6, 0.0, 1.0),
				"resources": clamp(float(A["r"]) + [0.0, -0.1, 0.15, 0.05][v], 0.0, 1.0),
				"hills": clamp(float(A["h"]) - jit, 0.0, 1.0), "forest": clamp(float(A["f"]) + [0.0, 0.1, -0.1, 0.2][v], 0.0, 1.0),
				"seed": 1000 + a * 37 + v * 211,
			}
			if v in A.get("passes",[]):
				sp["passes"] = true
			_presets.append(clean(sp))
	_presets.append(clean({
		"name": "Goldbucht (1 gegen 1)", "size": 256, "water": 0.7, "islands": 0.0,
		"resources": 0.5, "hills": 0.22, "forest": 0.22, "layout": 0, "seed": 41,
		"shore_duel": true,
	}))
	_presets.append(clean({"name": "Mangrovenküste", "size": 288, "water": 0.58, "islands": 0.35,
		"resources": 0.55, "hills": 0.20, "forest": 0.82, "layout": 3, "seed": 9211, "biome": "tropical",
		"mist": [[0, 0, 66, 58, 0.022], [-38, 38, 30, 33, 0.017], [38, -38, 31, 33, 0.017]]}))
	_presets.append(clean({"name": "Basaltinsel", "size": 288, "water": 0.36, "islands": 0.40,
		"resources": 0.55, "hills": 0.22, "forest": 0.28, "layout": 0, "seed": 9237, "biome": "volcanic"}))
	for r in REGIONS:
		_presets.append(clean({"name":r[0], "layout":r[1], "biome":r[2], "size":r[3],
			"water":r[4], "hills":r[5], "forest":r[6], "resources":r[7], "seed":r[8], "islands":0.0}))
	for hand in load("res://scripts/handmaps.gd").maps():
		_presets.append(clean(hand))
	return _presets

static func preset(i: int) -> Dictionary:
	var all = presets()
	return all[clampi(i - 1, 0, all.size() - 1)].duplicate()
static func clean(sp: Dictionary) -> Dictionary:
	var d = default_spec()
	d.merge(sp, true)
	d["size"] = clampi(int(round(float(d["size"]) / 16.0)) * 16, SIZE_MIN, SIZE_MAX)
	for k in ["water", "islands", "resources", "hills", "forest"]:
		d[k] = clamp(float(d[k]), 0.0, 1.0)
	d["layout"] = clampi(int(d["layout"]), 0, LAYOUT_NAMES.size() - 1)
	d["dry_core"] = clamp(float(d["dry_core"]), 0.0, 80.0)
	d["causeway"] = clamp(float(d["causeway"]), 0.0, 20.0)
	d["causeway_deg"] = float(d["causeway_deg"])
	d["seed"] = int(d["seed"])
	if int(d.get("seats", 0)) > 4:
		d["seats"] = 8
		d["size"] = maxi(d["size"], SIZE_EIGHT)
	else:
		d.erase("seats")
	return d

## Kartenbeschreibung passend zur Zahl der Parteien.
static func for_players(sp: Dictionary, n: int) -> Dictionary:
	var out := sp.duplicate(true)
	if n > 4:
		out["seats"] = 8
	else:
		out.erase("seats")
	return clean(out)

## Alle Ortsangaben ["me"|"en"|"mid", x, z] einer Mission (Ziele, Spawns, Kamerapunkte). Der Geländebau hält sie
## von Bäumen frei, damit dichter Wald kein Ziel überdeckt oder einen Weg dorthin sperrt.
static func mission_spots(node, out: Array = [], top := true) -> Array:
	if node is Dictionary:
		for k in node.keys():
			if top and str(k) == "map":
				continue
			mission_spots(node[k], out, false)
	elif node is Array:
		if node.size() == 3 and node[0] is String and ["me", "en", "mid"].has(node[0]) and (node[1] is float or node[1] is int) and (node[2] is float or node[2] is int):
			out.append([node[0], float(node[1]), float(node[2])])
		else:
			for v in node:
				mission_spots(v, out, false)
	return out

## Lage der Bucht vor einer Startbasis: halber Weg zur Kartenmitte.
static func bay_center(start: Vector2) -> Vector2:
	return start * 0.5

static func volcano_center(size: float) -> Vector2:
	return Vector2(0.0, -size * 0.25)

static func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var t: float = clamp((p - a).dot(ab) / max(ab.dot(ab), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Vorberechnete Gewässerform (Mittelsee, Kanäle, Buchten) für schnelle Abstandsabfragen.
static func sea_ctx(sp: Dictionary, starts: Array) -> Dictionary:
	var k = float(sp["size"]) / 240.0
	if sp.has("hand"):
		# Handkarte: kein Meer, Buchten oder Kanäle aus dem Zufallsbaukasten; Wasser kommt aus der Karte selbst.
		return {"R": -2000.0, "chw": 0.0, "bayr": 0.0, "layout": 0, "segs": [], "bays": [], "dry": 1.0, "cw": 0.0,
			"axis": Vector2.RIGHT, "scale": k}
	var water: float = sp["water"]
	var ctx = {"R": sea_radius(sp), "chw": lerp(3.2, 6.5, water) * (0.8 + 0.2 * k), "bayr": lerp(6.0, 9.0, water) * (0.5 + 0.5 * k),
		"layout": int(sp.get("layout", 0)), "segs": [], "bays": [],
		"dry": float(sp.get("dry_core", 0.0)) * k, "cw": float(sp.get("causeway", 0.0)) * (0.6 + 0.4 * k),   # Dammbreite wächst mit der Karte wie die Ufer
		"axis": Vector2(cos(deg_to_rad(float(sp.get("causeway_deg", 0.0)))), sin(deg_to_rad(float(sp.get("causeway_deg", 0.0)))))}
	var order = [0, 2, 1, 3]
	ctx["scale"] = k
	# Buchten und Kanäle nur vor den vier Ecken; die Seitenplätze 5 bis 8 liegen dazwischen auf dem Land
	for i in mini(starts.size(), 4):
		var b = bay_center(starts[i])
		ctx["bays"].append(b)
		match ctx["layout"]:
			0:
				ctx["segs"].append([b, Vector2.ZERO])
			1:
				var side = Vector2(-b.y, b.x).normalized() * (0.3 * b.length()) * (1.0 if i % 2 == 0 else -1.0)
				var bend = b * 0.5 + side
				ctx["segs"].append([b, bend])
				ctx["segs"].append([bend, Vector2.ZERO])
			3:
				if i < 3:
					ctx["segs"].append([bay_center(starts[order[i]]), bay_center(starts[order[i + 1]])])
	return ctx

# Normierte Koordinaten. Die vier Hafenbuchten liegen bei (±41, ±41).
static func _region_dist(p: Vector2, ctx: Dictionary) -> float:
	var k: float = ctx.scale
	var q := p / k
	var x := absf(q.x)
	var y := absf(q.y)
	var w: float = ctx.chw
	match ctx.layout:
		4:
			return maxf(absf(q.length() - 56.0) * k - w * 1.7, (14.0 - minf(x,y)) * k + 5.0)
		5:
			return Vector2(x - 41.0, y - clampf(y, 16.0, 56.0)).length() * k - w
		6:
			var reach := x if q.x * q.y > 0.0 else y
			var across := y if q.x * q.y > 0.0 else x
			var offset := across - clampf(41.0 - (reach - 41.0) * 0.18, 25.0, 41.0)
			return Vector2(offset, minf(0.0, reach - 26.0)).length() * k - w * clampf(reach / 46.0, 0.7, 1.65)
		7:
			if q.x < 0.0:
				q = -q
			if q.y < 0.0:
				q = Vector2(-q.y, q.x)
			return minf(_seg_d(q, Vector2(41,41),Vector2(15,41)),
				_seg_d(q, Vector2(15,41),Vector2(15,16))) * k - w
		8:
			var arm := 41.0 * sin(PI * minf(y / 81.0, 1.0))
			return maxf(absf(x - arm) * k * 0.82 - w, (12.0 - minf(y, absf(y - 81.0))) * k + 5.0)
	return INF

## Abstand zum Wasser: negativ im Wasser.
static func sea_dist(p: Vector2, ctx: Dictionary) -> float:
	var best: float = _region_dist(p, ctx) if ctx.layout >= 4 else p.length() - ctx["R"]
	for b in ctx["bays"]:
		best = min(best, p.distance_to(b) - ctx["bayr"])
	for s in ctx["segs"]:
		best = min(best, _seg_d(p, s[0], s[1]) - ctx["chw"])
	# Trockener Kern (Pass, Plateau) und Damm quer über den See: überstimmen das Wasser
	if ctx["dry"] > 0.0:
		best = max(best, (ctx["dry"] - p.length()) + 6.0)
	if ctx["cw"] > 0.0:
		var ax: Vector2 = ctx["axis"]
		if absf(p.dot(ax)) < ctx["R"] + 14.0:
			best = max(best, (ctx["cw"] - absf(p.x * ax.y - p.y * ax.x)) + 6.0)
	return best
static func sea_radius(sp: Dictionary) -> float:
	return lerp(7.0, 30.0, float(sp["water"])) * float(sp["size"]) / 240.0

static func resource_factor(sp: Dictionary) -> float:
	return lerp(0.5, 1.8, float(sp["resources"]))

## Lage aller Startpunkte und Vorkommen: {starts, depots: [[Vector2, Art, Menge]]}
static func layout(sp: Dictionary) -> Dictionary:
	if sp.has("hand"):
		var sh: Dictionary = load("res://scripts/handmaps.gd").shape(sp)
		return {"starts": sh["starts"], "depots": sh["depots"]}
	var size: float = float(sp["size"])
	var H = size * 0.5
	var k = size / 240.0
	var e = H * 0.683
	var starts = [Vector2(-e, e), Vector2(e, -e), Vector2(e, e), Vector2(-e, -e)]
	var eight := int(sp.get("seats", 0)) > 4
	if eight:
		starts.append_array([Vector2(0, -e), Vector2(0, e), Vector2(-e, 0), Vector2(e, 0)])
	var rf = resource_factor(sp)
	var R = sea_radius(sp)
	var ctx = sea_ctx(sp, starts)
	var depots = []
	for s in starts:
		# Gleicher Abstand zur Basis für Eck- und Seitenplätze.
		var dd: Vector2 = s - s.normalized() * (e * 0.28) if eight else s * 0.72
		var perp = Vector2(-dd.y, dd.x).normalized()
		depots.append([dd, "supply", 45000.0 * rf])
		depots.append([dd + perp * 21.0 * (0.8 + 0.2 * k), "wood", 20000.0 * rf])
		depots.append([dd - perp * 21.0 * (0.8 + 0.2 * k), "iron", 20000.0 * rf])
		depots.append([dd * 1.18, "oil", 16000.0 * rf])
	var shore_duel: bool = sp.get("shore_duel", false)
	if shore_duel:
		for sign in [-1.0, 1.0]:
			depots.append([Vector2(sign * (R + 12.0), 0), "gold", 9000.0 * rf])
			depots.append([Vector2(0, sign * (R + 19.0)), "supply", 50000.0 * rf])
	else:
		var m = H * 0.65
		# auf der Achter-Karte stehen dort Basen
		for p in ([] if eight else [Vector2(0, -m), Vector2(0, m), Vector2(-m, 0), Vector2(m, 0)]):
			depots.append([p, "supply", 50000.0 * rf])
		depots.append([Vector2(0, R + 10.0 * k), "supply", 80000.0 * rf])
		var gd = min(R + 24.0 * k, H * 0.62) if int(sp.get("layout", 0)) != 3 else R + 14.0 * k
		for g in [Vector2(gd, 0), Vector2(-gd, 0), Vector2(0, gd), Vector2(0, -gd)]:
			depots.append([g, "gold", 9000.0 * rf])
	# zusätzliche Vorkommen auf einem Ring zwischen Basen und Mitte, abseits der Kanäle
	var rng = RandomNumberGenerator.new()
	rng.seed = int(sp["seed"]) + 991
	var extra = 0 if shore_duel else int(round(float(sp["resources"]) * 8.0))
	var kinds = ["iron", "wood", "oil", "gold", "supply", "iron", "wood", "oil"]
	var tries = 0
	var placed = 0
	while placed < extra and tries < 200:
		tries += 1
		var ang = rng.randf() * TAU
		var diag = abs(sin(ang * 2.0))   # 1 auf den Diagonalen: dort liegen die Kanäle
		if diag > 0.8 and rng.randf() < 0.9:
			continue
		var r = rng.randf_range(0.34, 0.6) * H
		var p = Vector2(cos(ang), sin(ang)) * r
		if p.length() < R + 14.0 * k:
			continue
		var ok = true
		for d in depots:
			if p.distance_to(d[0]) < 16.0:
				ok = false
				break
		for s in starts:
			if p.distance_to(s) < 40.0:
				ok = false
		if not ok:
			continue
		var kind: String = kinds[placed % kinds.size()]
		depots.append([p, kind, (6000.0 if kind == "gold" else 12000.0) * rf])
		placed += 1
	# Vorkommen, die im oder am Wasser liegen, wandern nach außen
	for d in depots:
		var q: Vector2 = d[0]
		var guard = 0
		var shore_clearance := 11.0 if shore_duel and d[1] == "gold" else 15.0
		# An langen Küsten führt der Weg vom Zentrum nach außen oft weiter
		# ins Wasser. Den nächstgelegenen freien Uferplatz rundum suchen.
		if ctx.layout >= 4 and sea_dist(q,ctx) < shore_clearance:
			var found := false
			for radius in range(3, 64, 3):
				for turn in 16:
					var point := q + Vector2.from_angle(q.angle() + turn * TAU / 16.0) * radius
					if absf(point.x) > H - 15.0:
						continue
					if absf(point.y) > H - 15.0 or sea_dist(point,ctx) < shore_clearance:
						continue
					if depots.any(func(other): return other != d and point.distance_to(other[0]) < 13.0):
						continue
					d[0] = point
					found = true
					break
				if found:
					break
			if found:
				continue
		while sea_dist(q, ctx) < shore_clearance and guard < 14:
			q += (q.normalized() if q.length() > 1.0 else Vector2(1, 0)) * 3.0
			guard += 1
		d[0] = q
	if sp.get("biome") == "volcanic":
		var crater := volcano_center(size)
		for depot_index in depots.size():
			var d = depots[depot_index]
			var point: Vector2 = d[0]
			if point.distance_to(crater) >= 45.0:
				continue
			var away := (point - crater).angle()
			var best = null
			var best_distance := INF
			for turn in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6]:
				var candidate := crater + Vector2.from_angle(away + float(turn) * PI / 12.0) * 47.0
				if maxf(absf(candidate.x), absf(candidate.y)) > H - 14.0 or sea_dist(candidate, ctx) < 15.0:
					continue
				var overlaps := false
				for other in depots:
					if other != d and candidate.distance_to(other[0]) < 14.0:
						overlaps = true
						break
				if not overlaps:
					if eight and depot_index < starts.size() * 4 and depot_index % 4 == 0:
						var start: Vector2 = starts[depot_index / 4]
						var deviation: float = absf(candidate.distance_to(start) - e * 0.28)
						if deviation < best_distance:
							best = candidate
							best_distance = deviation
					else:
						best = candidate
						break
			if best != null:
				d[0] = best
	return {"starts": starts, "depots": depots}
