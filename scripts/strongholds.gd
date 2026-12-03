extends Node
## Besetzbare Häuser. Infanterie geht hinein (Rechtsklick aufs Haus), schießt aus den Fenstern und ist gut geschützt.
## Feuer und Gift wirken im Haus stärker: das ist das Mittel dagegen. Ein Marschbefehl holt die Truppe heraus.
## Game.strongholds hält die Häuser: {pos, hx, hz, yaw, h}. Wer drin ist, steht an der Einheit (unit.garrison = Index).
## Dieser Knoten zeigt nur an: Fahne mit Belegung und Umriss unter der Maus. Er verändert das Spiel nicht.

const CAP := 6
const COVER := {"flame": 1.4, "toxin": 1.4, "artillery": 0.6, "bomb": 0.6, "demolition": 0.6}
const COVER_DEFAULT := 0.25
const RANGE_BONUS := 5.0   # aus dem Haus schießt man weiter, gemessen ab der Hausmitte

var _t := 0.0
var _flags := {}      # Index -> Label3D
var _ring: MeshInstance3D
var _ring_idx := -1

static func register(pos: Vector3, w: float, d: float, h: float, yaw: float) -> void:
	Game.strongholds.append({"pos": pos, "hx": w * 0.5, "hz": d * 0.5, "yaw": yaw, "h": h})

static func cover(wtype: String) -> float:
	return float(COVER.get(wtype, COVER_DEFAULT))

static func can_enter(u) -> bool:
	return not u.is_vehicle and u.weapon != null and u.def["role"] == "combat"

static func inside(idx: int) -> Array:
	return Game.units.filter(func(u): return is_instance_valid(u) and u.alive and u.garrison == idx)

## Darf dieser Spieler hinein? Leer = ja.
static func why_not(idx: int, pid: int) -> String:
	if idx < 0 or idx >= Game.strongholds.size():
		return "Kein Haus"
	var us := inside(idx)
	if not us.is_empty() and not Game.allied(us[0].owner_id, pid):
		return "Das Haus ist vom Gegner besetzt."
	return "Das Haus ist voll." if us.size() >= CAP else ""

static func reach(idx: int) -> float:
	var s: Dictionary = Game.strongholds[idx]
	return Vector2(s["hx"], s["hz"]).length() + 4.0

## Platz Nummer k an der Hauswand.
static func slot(idx: int, k: int) -> Vector3:
	var s: Dictionary = Game.strongholds[idx]
	var a := TAU * float(k) / float(CAP)
	var off := Vector3(cos(a) * float(s["hx"]) * 0.9, minf(float(s["h"]) * 0.6, 4.0), sin(a) * float(s["hz"]) * 0.9)
	return s["pos"] + Basis(Vector3.UP, float(s["yaw"])) * off

static func free_slot(idx: int) -> int:
	var used := inside(idx).map(func(u): return u.garrison_slot)
	for k in CAP:
		if not used.has(k):
			return k
	return 0

## Haus unter der Maus, -1 = keines.
static func pick(cam: Camera3D, mp: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for i in Game.strongholds.size():
		var s: Dictionary = Game.strongholds[i]
		var c: Vector3 = s["pos"] + Vector3(0, minf(float(s["h"]), 6.0) * 0.5, 0)
		if cam.is_position_behind(c) or not (Game.spectator or Game.is_explored(c)):
			continue
		var sp := cam.unproject_position(c)
		var r := sp.distance_to(cam.unproject_position(c + cam.global_basis.x * maxf(float(s["hx"]), float(s["hz"])))) * 1.15
		var d := sp.distance_to(mp)
		if d < r and d < bd:
			bd = d
			best = i
	return best

## Einzelne Häuser auf Gefechtskarten: viermal um die Mitte gedreht, damit jeder Startplatz gleich weit hat.
## Aufruf aus settlement.build, bevor das Wegenetz entsteht. make(p, w, d, h) stellt ein Haus auf.
static func scatter(t, sp: Dictionary, starts: Array, rng: RandomNumberGenerator, make: Callable) -> void:
	rng.seed = int(sp["seed"]) * 131 + 77
	var res: Array = load("res://scripts/maps.gd").layout(sp)["depots"]
	var half: float = Game.HALF
	var sets := 0
	var taken: Array = []
	for attempt in 400:
		if sets >= 3:
			break
		var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(half * 0.18, half * 0.8)
		# findet sich lange nichts, darf der Boden unebener sein
		var slope := 2.5 if attempt < 150 else 4.5
		var group: Array = []
		for k in 4:
			var q := _near_site(t, p.rotated(PI * 0.5 * k), starts, res, taken + group, slope)
			if q != Vector2.INF:
				group.append(q)
		# nur vollständige Vierergruppen
		if group.size() < 4 or p.distance_to(p.rotated(PI * 0.5)) < 18.0:
			continue
		var w := rng.randf_range(5.5, 7.0)
		var d := rng.randf_range(5.0, 6.5)
		var h := rng.randf_range(3.6, 4.6)
		for q in group:
			make.call(q, w, d, h)
			taken.append(q)
		sets += 1
	if OS.get_cmdline_user_args().has("--verbose"):
		print("HAEUSER %d auf %s" % [taken.size(), sp["name"]])

## Nächster brauchbarer Platz im Umkreis von 14 m um den Wunschort, sonst INF.
static func _near_site(t, want: Vector2, starts: Array, res: Array, taken: Array, slope: float) -> Vector2:
	for ring in [0.0, 4.0, 8.0, 11.0, 14.0]:
		for k in (1 if ring == 0.0 else 10):
			var q: Vector2 = want + Vector2.from_angle(TAU * k / 10.0) * ring
			if _site_ok(t, q, starts, res, taken, slope):
				return q
	return Vector2.INF

static func _site_ok(t, q: Vector2, starts: Array, res: Array, taken: Array, slope: float) -> bool:
	for s in starts:
		if q.distance_to(s) < 42.0 * minf(1.0, Game.HALF / 160.0):
			return false
	for r in res:
		if q.distance_to(r[0]) < 13.0:
			return false
	for o in taken:
		if q.distance_to(o) < 18.0:
			return false
	var lo := 1e9
	var hi := -1e9
	# ringsum 6 m frei und eben: das Haus darf keine Engstelle schließen
	for dx in range(-6, 7, 2):
		for dz in range(-6, 7, 2):
			var x := q.x + dx
			var z := q.y + dz
			var cx := int(floor((x + Game.HALF) / 2.0))
			var cz := int(floor((z + Game.HALF) / 2.0))
			if cx < 1 or cz < 1 or cx >= Game.GRID - 1 or cz >= Game.GRID - 1 or t.blocked[cz * Game.GRID + cx] == 1:
				return false
			var y: float = t.height_at(x, z)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return lo > t.WATER_Y + 0.6 and hi - lo < slope

# ---------------------------------------------------------------- Anzeige

func _process(delta: float) -> void:
	if not Game.running:
		return
	_show_hover()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.4
	var groups := {}
	for u in Game.units:
		if is_instance_valid(u) and u.alive and u.garrison >= 0:
			if not groups.has(u.garrison):
				groups[u.garrison] = []
			groups[u.garrison].append(u)
	for i in _flags.keys():
		if not groups.has(i):
			_flags[i].queue_free()
			_flags.erase(i)
	for i in groups:
		if not _flags.has(i):
			var lb := Label3D.new()
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.no_depth_test = true
			lb.font_size = 56
			lb.outline_size = 14
			lb.pixel_size = 0.014
			add_child(lb)
			lb.position = Game.strongholds[i]["pos"] + Vector3(0, float(Game.strongholds[i]["h"]) + 4.0, 0)
			_flags[i] = lb
		var us: Array = groups[i]
		_flags[i].text = "⚑ %d/%d" % [us.size(), CAP]
		_flags[i].modulate = Game.players[us[0].owner_id]["color"].lightened(0.35)
		_flags[i].visible = us[0].visible

func _show_hover() -> void:
	var idx: int = Game.ctrl.hover_house if Game.ctrl != null else -1
	if idx == _ring_idx:
		return
	_ring_idx = idx
	if _ring != null:
		_ring.queue_free()
		_ring = null
	if idx < 0:
		return
	var s: Dictionary = Game.strongholds[idx]
	_ring = SelRing.make(float(s["hx"]) + 1.0, Color(1.0, 0.85, 0.4), true, float(s["hz"]) + 1.0)
	_ring.visible = true
	add_child(_ring)
	_ring.position = s["pos"] + Vector3(0, 0.3, 0)
	_ring.rotation.y = float(s["yaw"])
