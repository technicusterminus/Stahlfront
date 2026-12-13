extends Node
## Besetzbare Häuser. Infanterie geht hinein (Rechtsklick aufs Haus), schießt aus den Fenstern und ist gut geschützt.
## Feuer und Gift wirken im Haus stärker: das ist das Mittel dagegen. Ein Marschbefehl holt die Truppe heraus.
## Game.strongholds hält die Häuser: {pos, hx, hz, yaw, h, hp, max_hp, cells, node, …}. Wer drin ist, steht an der Einheit
## (unit.garrison = Index). Häuser gehen kaputt: Beschuss zieht Lebenspunkte ab, bei null stürzt das Haus ein, die Besatzung
## rettet sich angeschlagen ins Freie und die Felder werden begehbar.
## Dieser Knoten zeigt nur an: Fahne, Umriss unter der Maus, Schadensbild und Einsturz (house_ruin.gd).

const Ruin = preload("res://scripts/house_ruin.gd")

const CAP := 6
const BAIL_HP := 0.4       # so viel Leben bleibt der Besatzung höchstens nach dem Einsturz
const AI_MIN := 0.4        # die KI bezieht kein Haus darunter
const COVER := {"flame": 1.4, "toxin": 1.4, "artillery": 0.6, "bomb": 0.6, "demolition": 0.6}
const COVER_DEFAULT := 0.25
const RANGE_BONUS := 5.0   # aus dem Haus schießt man weiter, gemessen ab der Hausmitte

var _t := 0.0
var _flags := {}      # Index -> Label3D
var _ring: MeshInstance3D
var _ring_idx := -1

static func register(pos: Vector3, w: float, d: float, h: float, yaw: float) -> void:
	var hp := roundf(1500.0 + 15.0 * w * d)
	Game.strongholds.append({"pos": pos, "hx": w * 0.5, "hz": d * 0.5, "yaw": yaw, "h": h, "hp": hp, "max_hp": hp,
		"cells": [], "node": null, "top": h, "fires": [], "stage": 0, "ruin": null, "instant": false})

static func standing(idx: int) -> bool:
	return idx >= 0 and idx < Game.strongholds.size() and float(Game.strongholds[idx]["hp"]) > 0.0

static func hp_frac(idx: int) -> float:
	var s: Dictionary = Game.strongholds[idx]
	return float(s["hp"]) / float(s["max_hp"])

## Abstand eines Punkts zur Hauswand, 0 = innerhalb.
static func wall_dist(idx: int, p: Vector3) -> float:
	var s: Dictionary = Game.strongholds[idx]
	var l := Vector2(p.x - s["pos"].x, p.z - s["pos"].z).rotated(float(s["yaw"]))
	return Vector2(maxf(absf(l.x) - float(s["hx"]), 0.0), maxf(absf(l.y) - float(s["hz"]), 0.0)).length()

## Treffer auf ein Haus. Wer Verbündete darin hat, beschädigt es nicht (wie bei Einheiten und Gebäuden).
static func hit(idx: int, dmg: float, wtype: String, pid: int) -> void:
	if not standing(idx):
		return
	var us := inside(idx)
	if not us.is_empty() and pid >= 0 and not Game.enemies(pid, us[0].owner_id):
		return
	var s: Dictionary = Game.strongholds[idx]
	s["hp"] = maxf(0.0, float(s["hp"]) - dmg * float(Defs.DMG_MOD[wtype].get("bldg", 1.0)))
	if s["hp"] <= 0.0:
		fall(idx)

## Flächenschaden, gerufen aus Game.damage_area.
static func hit_area(pos: Vector3, r: float, dmg: float, wtype: String, pid: int) -> void:
	for i in Game.strongholds.size():
		if standing(i) and Game.flat_dist(pos, Game.strongholds[i]["pos"]) < r + 12.0:
			var d := wall_dist(i, pos)
			if d <= r:
				hit(i, dmg * clampf(1.0 - d / (r + 0.01) * 0.6, 0.4, 1.0), wtype, pid)

## Waffen ohne Flächenwirkung: Wer auf die Besatzung schießt, trifft auch das Haus. Ein Schuss ohne lebendes Ziel trifft,
## was an der Stelle steht.
static func hit_direct(target, tpos: Vector3, dmg: float, wtype: String, pid: int) -> void:
	if target != null and is_instance_valid(target) and target.alive:
		if target.is_unit and target.garrison >= 0:
			hit(target.garrison, dmg, wtype, pid)
		return
	for i in Game.strongholds.size():
		if standing(i) and wall_dist(i, tpos) < 1.0:
			hit(i, dmg, wtype, pid)
			return

static func fall(idx: int) -> void:
	var s: Dictionary = Game.strongholds[idx]
	s["hp"] = 0.0
	var us := inside(idx)
	free_cells(s)
	if OS.get_cmdline_user_args().has("--verbose"):
		print("HAUS %d eingestürzt t=%d, Besatzung %d" % [idx, int(Game.time), us.size()])
	for u in us:
		u.target = null
		u._leave_house()
		u.guard_pos = u.position
		u.hp = minf(u.hp, u.max_hp * BAIL_HP)
	if not us.is_empty() and us[0].owner_id == Game.human:
		Game.notify("Das Haus ist eingestürzt! %s." % ("Ein Mann rettet sich verwundet ins Freie" if us.size() == 1 else "%d Mann retten sich verwundet ins Freie" % us.size()), Color(1, 0.55, 0.4))

static func free_cells(s: Dictionary) -> void:
	var open := []
	for c in s["cells"]:
		if load("res://scripts/settlement.gd").release(Game.terrain, c):
			open.append(c)
	s["cells"] = []
	Game.set_cells(open, false)

## Spielstand: Lebenspunkte der Reihe nach.
static func state() -> Array:
	return Game.strongholds.map(func(s): return s["hp"])

static func restore(values: Array) -> void:
	if values.size() != Game.strongholds.size():
		return
	for i in values.size():
		var s: Dictionary = Game.strongholds[i]
		s["hp"] = float(values[i])
		if s["hp"] <= 0.0:
			s["instant"] = true
			free_cells(s)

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
	if not standing(idx):
		return "Das Haus ist zerstört."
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
		if not standing(i):
			continue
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
	_show_damage()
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
			lb.render_priority = 21   # vor Rauch und Feuer
			lb.outline_render_priority = 20
			lb.font_size = 56
			lb.outline_size = 14
			lb.pixel_size = 0.014
			add_child(lb)
			lb.position = Game.strongholds[i]["pos"] + Vector3(0, float(Game.strongholds[i]["h"]) + 4.0, 0)
			_flags[i] = lb
		var us: Array = groups[i]
		var left := hp_frac(i)
		_flags[i].text = "⚑ %d/%d" % [us.size(), CAP] + ("" if left >= 1.0 else " · Haus %d %%" % maxi(1, roundi(left * 100.0)))
		_flags[i].modulate = Game.players[us[0].owner_id]["color"].lightened(0.35)
		_flags[i].visible = us[0].visible

func _show_damage() -> void:
	for i in Game.strongholds.size():
		var s: Dictionary = Game.strongholds[i]
		var seen: bool = Game.spectator or Game.is_visible_cell(s["pos"])
		for f in s["fires"]:
			if is_instance_valid(f):
				f.visible = seen
		if s["hp"] <= 0.0:
			if s["ruin"] == null:
				Ruin.collapse(s, s["instant"] or not seen)
			elif is_instance_valid(s["ruin"]):
				# auf der freien Fläche wurde gebaut
				s["ruin"].visible = not Game.astar.is_point_solid(Game.world_to_cell(s["pos"]))
			continue
		var st: int = Ruin.Wreck.stage(hp_frac(i))
		if st != s["stage"]:
			s["stage"] = st
			Ruin.show_damage(s, hp_frac(i))
			if seen:
				Ruin.FX.dust(s["pos"] + Vector3(0, float(s["top"]) * 0.6, 0), 1.8)

func _show_hover() -> void:
	var idx: int = Game.ctrl.hover_house if Game.ctrl != null else -1
	if not standing(idx):
		idx = -1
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
