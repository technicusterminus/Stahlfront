extends RefCounted
## Von Hand entworfene Karten. Statt Zufallsrauschen liegen Basen, Vorkommen, Wasser, Hügel, Felsgrate und
## Wälder fest. Alle Formen stehen in einem Kartenraster (u, v): u läuft von Startplatz 1 zu Startplatz 2,
## v steht quer dazu. Eine Form wird nur einmal beschrieben und dann gedreht (Drehung um 180 Grad bei
## zwei Parteien, um 90 Grad bei vier): Beide Seiten haben so zwangsläufig dasselbe Gelände.
##
## Formen (alle Maße in Metern):
##   hills    [u, v, Radius, Höhe]            sanfte Kuppe
##   ridges   [[u1, v1, u2, v2], Breite, Höhe] steiler Felsgrat, Seiten nicht passierbar
##   waters   [[u1, v1, u2, v2], Breite]       Wasserlauf (Breite = halbe Breite); Lücken zwischen Läufen sind Furten
##   forests  [u, v, Radius, Dichte]           Waldstück
##   depots   [u, v, Art, Menge]               zusätzliche Vorkommen (Menge vor dem Reichtumsfaktor)

const EX := Vector2(0.70710678, -0.70710678)
const EY := Vector2(0.70710678, 0.70710678)

static func maps() -> Array:
	return [
		{"name": "Hohlweg", "kind": "Handkarte · 1 gegen 1", "size": 320, "seed": 7301, "biome": "boreal",
			"info": "Ein Felsgrat trennt die Basen. Durch die Mitte führt ein schmaler Hohlweg, zwei breitere Pässe im Wald liegen weiter außen.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 2, "turns": 2, "base": 141.0,
				"ridges": [[[0, 14, 0, 80], 4.0, 11.0], [[0, 112, 0, 190], 4.0, 11.0]],
				"hills": [[-46, 40, 22, 5.0], [-46, -40, 22, 5.0], [-70, 0, 14, 2.0]],
				"forests": [[0, 96, 13, 0.85], [-62, 62, 20, 0.6], [-62, -62, 20, 0.6], [-108, 56, 16, 0.5]],
				"depots": [[-34, 0, "supply", 70000.0], [-22, 62, "gold", 9000.0], [-22, -62, "gold", 9000.0],
					[-78, 70, "iron", 14000.0], [-78, -70, "oil", 12000.0]]}},
		{"name": "Zwei Furten", "kind": "Handkarte · 1 gegen 1", "size": 320, "seed": 7302, "biome": "marsh",
			"info": "Ein Fluss teilt die Karte. Nur zwei Furten führen hinüber, auf beiden Ufern liegen Hügel zum Überwachen.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 2, "turns": 2, "base": 141.0,
				"waters": [[[0, -210, 0, -66], 9.0], [[0, -34, 0, 34], 9.0], [[0, 66, 0, 210], 9.0]],
				"hills": [[-46, 52, 20, 5.0], [-46, -52, 20, 5.0]],
				"forests": [[-58, 100, 22, 0.7], [-58, -100, 22, 0.7], [-84, 28, 16, 0.55], [-84, -28, 16, 0.55]],
				"depots": [[-22, 50, "supply", 60000.0], [-22, -50, "supply", 60000.0], [-70, 78, "gold", 9000.0],
					[-70, -78, "gold", 9000.0], [-90, 0, "iron", 14000.0]]}},
		{"name": "Kreuzpass", "kind": "Handkarte · bis 4 Parteien", "size": 400, "seed": 7303, "biome": "highland",
			"info": "Vier Basen in den Ecken, in der Mitte ein Ring aus Felsen mit vier Toren. Wer die Mitte hält, hält den Nachschub.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 4, "turns": 4, "base": 175.0,
				"ridges": [[[62, 22, 56, 40], 4.0, 10.0], [[56, 40, 44, 54], 4.0, 10.0], [[44, 54, 28, 62], 4.0, 10.0]],
				"hills": [[84, 84, 24, 5.5]],
				"forests": [[104, 56, 16, 0.6], [56, 104, 16, 0.6], [110, 110, 14, 0.7]],
				"depots": [[0, 0, "supply", 110000.0], [30, 30, "gold", 9000.0], [92, 56, "iron", 14000.0], [56, 92, "oil", 12000.0]]}},
		{"name": "Binnensee", "kind": "Handkarte · 1 gegen 1 · Schiffe", "size": 320, "seed": 7304, "biome": "boreal",
			"info": "Ein großer See liegt zwischen den Basen, je eine Bucht reicht fast bis ans Lager. Zu Land geht es nur um die beiden Enden des Sees. Wer die Schiffe beherrscht, hält die Mitte.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 2, "turns": 2, "base": 141.0,
				"waters": [[[0, -52, 0, 52], 52.0], [[-52, 0, -92, 0], 13.0]],
				"hills": [[-60, 112, 22, 5.0], [-30, 150, 18, 3.0]],
				"forests": [[-40, 130, 22, 0.7], [-100, 60, 18, 0.55], [-100, -60, 18, 0.55]],
				"depots": [[-8, 128, "supply", 60000.0], [-70, 100, "gold", 9000.0], [-100, 30, "iron", 14000.0]]}},
		{"name": "Dünenkessel", "kind": "Handkarte · bis 4 Parteien", "size": 400, "seed": 7305, "biome": "steppe",
			"info": "Vier Basen in den Ecken, dazwischen ein offener Kessel mit Dünenhügeln und dem Hauptnachschub in der Mitte. Es gibt kaum Deckung, schnelle Einheiten sind im Vorteil.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 4, "turns": 4, "base": 175.0,
				"hills": [[70, 70, 36, 4.5], [0, 90, 30, 4.0]],
				"forests": [[120, 20, 12, 0.3], [20, 120, 12, 0.3]],
				"depots": [[0, 0, "supply", 110000.0], [60, 20, "gold", 9000.0], [100, 90, "iron", 14000.0], [90, 100, "oil", 12000.0]]}},
		{"name": "Meerenge", "kind": "Handkarte · 1 gegen 1", "size": 320, "seed": 7306, "biome": "alpine",
			"info": "Zwei breite Meeresarme schneiden die Karte ein. Nur eine schmale Landbrücke in der Mitte verbindet die Hälften, die Basen liegen auf festem Land. Wer die Brücke hält, hält die Karte.",
			"water": 0.0, "islands": 0.0, "resources": 0.5, "hills": 0.2, "forest": 0.0,
			"hand": {"players": 2, "turns": 2, "base": 141.0,
				"waters": [[[0, -215, 0, -62], 40.0], [[0, 62, 0, 215], 40.0]],
				"hills": [[-60, 60, 20, 5.0], [-60, -60, 20, 5.0]],
				"forests": [[-100, 70, 18, 0.55], [-100, -70, 18, 0.55]],
				"depots": [[-8, 0, "supply", 60000.0], [-70, 40, "gold", 9000.0], [-100, 0, "iron", 14000.0]]}},
	]

## Spielerzahl der Karte (0 = frei, das Gelände entsteht aus Reglern).
static func players(sp: Dictionary) -> int:
	return int(sp.get("hand", {}).get("players", 0))

static func world(q: Vector2) -> Vector2:
	return EX * q.x + EY * q.y

static func _turn(q: Vector2, k: int) -> Vector2:
	for i in k:
		q = Vector2(-q.y, q.x)
	return q

static var _cache := {}

## Aufbereitete Formen im Weltraum: Starts, Vorkommen, Hügel, Grate, Gewässer, Wälder.
static func shape(sp: Dictionary) -> Dictionary:
	var key := str(sp.get("name", "")) + str(sp.get("seed", 0))
	if _cache.has(key):
		return _cache[key]
	var hd: Dictionary = sp["hand"]
	var turns: int = int(hd.get("turns", 2))
	var ks: Array = [0, 2] if turns == 2 else [0, 2, 3, 1]
	var out := {"starts": [], "depots": [], "hills": [], "ridges": [], "waters": [], "forests": [], "players": int(hd.get("players", 2))}
	var rf := lerpf(0.5, 1.8, float(sp["resources"]))
	var s := float(hd["base"])
	for k in ks:
		out["starts"].append(world(_turn(Vector2(-s, 0), k)))
	for i in (out["starts"] as Array).size():
		var k: int = ks[i]
		# Grundausstattung wie bei den Zufallskarten: Nachschub und Rohstoffe vor der Basis, Öl dahinter.
		var base := [[28.0, 0.0, "supply", 45000.0], [28.0, 21.0, "wood", 20000.0], [28.0, -21.0, "iron", 20000.0], [-24.0, 0.0, "oil", 16000.0]]
		for b in base:
			out["depots"].append([world(_turn(Vector2(-s + b[0], b[1]), k)), b[2], float(b[3]) * rf])
	for k in ks:
		for d in hd.get("depots", []):
			out["depots"].append([world(_turn(Vector2(d[0], d[1]), k)), d[2], float(d[3]) * rf])
		for h in hd.get("hills", []):
			out["hills"].append([world(_turn(Vector2(h[0], h[1]), k)), float(h[2]), float(h[3])])
		for f in hd.get("forests", []):
			out["forests"].append([world(_turn(Vector2(f[0], f[1]), k)), float(f[2]), float(f[3])])
		for r in hd.get("ridges", []):
			var seg: Array = r[0]
			out["ridges"].append([world(_turn(Vector2(seg[0], seg[1]), k)), world(_turn(Vector2(seg[2], seg[3]), k)), float(r[1]), float(r[2])])
		for w in hd.get("waters", []):
			var seg: Array = w[0]
			out["waters"].append([world(_turn(Vector2(seg[0], seg[1]), k)), world(_turn(Vector2(seg[2], seg[3]), k)), float(w[1])])
	_cache[key] = out
	return out

static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.dot(ab), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Geländehöhe an einem Punkt: Grundhöhe h plus alle festen Formen.
static func height(sp: Dictionary, p: Vector2, h: float) -> float:
	var sh := shape(sp)
	for hill in sh["hills"]:
		h += hill[2] * smoothstep(hill[1], 0.0, p.distance_to(hill[0]))
	for r in sh["ridges"]:
		h += r[3] * smoothstep(r[2] + 4.0, r[2] - 1.0, _seg(p, r[0], r[1]))
	var wd := INF
	for w in sh["waters"]:
		wd = minf(wd, _seg(p, w[0], w[1]) - w[2])
	if wd < 14.0:
		h = lerpf(h, 1.4, smoothstep(14.0, 6.0, wd))
		if wd < 4.0:
			h = lerpf(h, -2.8, smoothstep(4.0, 1.0, wd))
	return h

## Baumwahrscheinlichkeit an einem Punkt (Waldstücke plus wenige Einzelbäume).
static func forest(sp: Dictionary, p: Vector2) -> float:
	var best := 0.004
	for f in shape(sp)["forests"]:
		best = maxf(best, f[2] * smoothstep(f[1], f[1] * 0.45, p.distance_to(f[0])))
	return best

static func _quarter(p: Vector2, k: int) -> Vector2:
	for i in k:
		p = Vector2(-p.y, p.x)
	return p

static func _ks(sp: Dictionary) -> Array:
	return [0, 2] if int(sp["hand"].get("turns", 2)) == 2 else [0, 1, 2, 3]

## Ruhiges Grundland, über alle Drehungen der Karte gemittelt: Beide Seiten bekommen dasselbe Gelände.
static func ground(sp: Dictionary, n1: FastNoiseLite, n2: FastNoiseLite, p: Vector2) -> float:
	var sum := 0.0
	var ks := _ks(sp)
	for k in ks:
		var q := _quarter(p, k)
		sum += n1.get_noise_2d(q.x, q.y) * 2.2 + n2.get_noise_2d(q.x, q.y) * 0.5
	return sum / ks.size() + 2.2

## Zufallswert 0 … 1 je Rasterzelle, für alle gedrehten Zellen derselbe (gleiche Bäume auf beiden Seiten).
static func tree_roll(sp: Dictionary, cx: int, cz: int, grid: int) -> float:
	var best := cz * grid + cx
	for k in _ks(sp):
		var c := Vector2i(cx, cz)
		for i in k:
			c = Vector2i(grid - 1 - c.y, c.x)
		best = mini(best, c.y * grid + c.x)
	var r := RandomNumberGenerator.new()
	r.seed = best * 7919 + int(sp["seed"])
	return r.randf()
