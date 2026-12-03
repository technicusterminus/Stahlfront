extends Node
## Neutrale Anlagen im freien Gefecht (auch im Mehrspieler): mit Infanterie einnehmen, der Nutzen bleibt, bis sie ein
## anderer einnimmt. Jede Partei hat eine Ölpumpe auf halbem Weg zur Kartenmitte, die übrigen Anlagen liegen in der Mitte.
##   Ölpumpe       100 Credits alle 10 s
##   Feldlazarett  eigene Infanterie auf der ganzen Karte heilt langsam (5 s nach dem letzten Treffer)
##   Reparaturhof  eigene Fahrzeuge im Umkreis von 14 m werden repariert
##   Funkturm      Sicht im Umkreis von 45 m
## Einnehmen: 8 s lang Infanterie im Umkreis von 7 m, kein Gegner daneben. Die Spiellogik läuft im Takt und ohne Zufall
## (Lockstep), gezeichnet wird in _process. Abschalten: --nooutposts

const Models = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const R := 7.0
const NEED := 8.0
const KINDS := {
	"oil": {"name": "Ölpumpe", "use": "+100 Credits alle 10 s"},
	"hospital": {"name": "Feldlazarett", "use": "heilt deine Infanterie überall"},
	"repair": {"name": "Reparaturhof", "use": "repariert Fahrzeuge in der Nähe"},
	"radio": {"name": "Funkturm", "use": "gibt weite Sicht"},
}

var sites: Array = []      # {kind, pos, owner, by, t, node, label, flag, arm}
var _tick := 0
var _anim := 0.0

func setup() -> bool:
	var starts: Array = []
	for p in Game.players:
		if not p.get("neutral", false):
			starts.append(p["start"])
	if starts.size() < 2:
		return false
	var hub := _hub(starts)
	if hub == Vector3.INF:
		return false
	for s in starts:
		_add("oil", _along(s, hub, 0.5))
	_add("hospital", hub + Vector3(-11, 0, 4))
	_add("repair", hub + Vector3(11, 0, 4))
	_add("radio", hub + Vector3(0, 0, -11))
	return true

## Von allen Startpunkten erreichbarer Ort mit möglichst gleichen Wegen.
func _hub(starts: Array) -> Vector3:
	var best := Vector3.INF
	var bs := 1e18
	for gx in range(-8, 9):
		for gz in range(-8, 9):
			var c: Vector2i = Game.world_to_cell(Vector3(gx, 0, gz) * Game.HALF * 0.07)
			if not Game.in_grid(c) or not Game.is_free(c):
				continue
			var ds: Array = starts.map(func(s): return Game.flat_dist(s, Game.cell_center(c)))
			var score: float = (ds.max() - ds.min()) * 2.0 + ds.max()
			if score < bs and starts.all(func(s): return _reach(s, c)):
				bs = score
				best = Game.cell_center(c)
	return best

func _reach(from: Vector3, c: Vector2i) -> bool:
	var ids: Array = Game.astar.get_id_path(Game.nearest_free(Game.world_to_cell(from), 14), c, true)
	return not ids.is_empty() and ids[-1] == c

func _along(a: Vector3, b: Vector3, k: float) -> Vector3:
	var pts: Array = [a] + Game.find_path(a, b)
	var total := 0.0
	for i in range(1, pts.size()):
		total += Game.flat_dist(pts[i - 1], pts[i])
	var left := total * k
	for i in range(1, pts.size()):
		var d: float = Game.flat_dist(pts[i - 1], pts[i])
		if left <= d:
			return (pts[i - 1] as Vector3).lerp(pts[i], left / maxf(d, 0.01))
		left -= d
	return b

func _add(kind: String, near: Vector3) -> void:
	# freier, ebener Platz für vier Zellen, nicht auf einem Depot
	var c0: Vector2i = Game.world_to_cell(near)
	for ring in range(0, 10):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var c := c0 + Vector2i(dx, dz)
				var ok := true
				for f in Game.footprint(c, 4):
					if not Game.in_grid(f) or not Game.is_free(f):
						ok = false
						break
				if not ok:
					continue
				var p: Vector3 = Game.footprint_center(c, 2)
				if Game.depots.any(func(d): return Game.flat_dist(d.position, p) < 9.0) or sites.any(func(s): return Game.flat_dist(s["pos"], p) < 9.0):
					continue
				p.y = Game.terrain.ground_y(p.x, p.z)
				Game.set_cells(Game.footprint(c, 2), true)
				Game.set_occ(Game.footprint(c, 3), true)
				var s := {"kind": kind, "pos": p, "owner": -1, "by": -1, "t": 0.0}
				_build(s)
				sites.append(s)
				return

# ---------------------------------------------------------------- Spiellogik (im Takt)

func _physics_process(delta: float) -> void:
	if not Game.running or Game.game_over:
		return
	_tick += 1
	if _tick % 6 != 0:
		return
	var dt := delta * 6.0
	for s in sites:
		_capture(s, dt)
	if _tick % 60 == 0:
		_benefit(1.0)
	if _tick % 300 == 0 and Game.time > 75.0:
		_ai_send()

func _capture(s: Dictionary, dt: float) -> void:
	var inf := {}
	var others := {}
	for u in Game.units_near(s["pos"], R):
		if u.flying or u.owner_id < 0 or Game.players[u.owner_id].get("neutral", false) or u.def["role"] != "combat":
			continue
		others[u.owner_id] = true
		if not u.is_vehicle:
			inf[u.owner_id] = true
	var pid := -1
	if not inf.is_empty():
		pid = int(s.by) if inf.has(s.by) else int(inf.keys()[0])
		if others.keys().any(func(other): return Game.enemies(pid, other)):
			pid = -1
	var owner := int(s.owner)
	if pid < 0 or (Game.allied(pid, owner) and Game.players[owner].alive):
		s["t"] = maxf(0.0, float(s["t"]) - dt)
		if float(s["t"]) <= 0.0:
			s["by"] = -1
		return
	if pid != int(s["by"]):
		if not Game.allied(pid, int(s["by"])):
			s["t"] = 0.0
		s["by"] = pid
	s["t"] = float(s["t"]) + dt
	if float(s["t"]) < NEED:
		return
	var old := int(s["owner"])
	s["owner"] = pid
	s["t"] = 0.0
	s["by"] = -1
	print("ANLAGE %s P%d t=%d" % [s["kind"], pid, int(Game.time)])
	var k: Dictionary = KINDS[s["kind"]]
	Game.notify_player(pid, "%s eingenommen: %s." % [k["name"], k["use"]], Color(0.7, 1.0, 0.6))
	if old >= 0:
		Game.notify_player(old, "%s verloren!" % k["name"], Color(1.0, 0.5, 0.35))
	FX.sparkle(s["pos"] + Vector3(0, 3, 0), Color(1, 0.85, 0.3))

func _benefit(sec: float) -> void:
	for s in sites:
		var o := int(s["owner"])
		if o < 0 or not Game.players[o]["alive"]:
			continue
		match String(s["kind"]):
			"oil":
				Game.players[o]["credits"] += 10.0 * sec
				Game.players[o]["income"] += 10.0 * sec
			"hospital":
				for u in Game.units:
					if u.alive and Game.allied(u.owner_id, o) and not u.is_vehicle and u.hp < u.max_hp and Game.time - float(u.last_hit_t) > 5.0:
						u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.02 * sec)
			"repair":
				for u in Game.units_near(s["pos"], 14.0):
					if Game.allied(u.owner_id, o) and u.is_vehicle and not u.flying and u.hp < u.max_hp and Game.time - float(u.last_hit_t) > 3.0:
						u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.05 * sec)

## Computergegner: bis zu drei untätige Infanteristen nehmen die nächste freie oder gegnerische Anlage ein.
func _ai_send() -> void:
	for p in Game.players:
		if not p["ai"] or not p["alive"] or p.get("neutral", false):
			continue
		var pid: int = p["id"]
		var goal = null
		var bd := 1e9
		for s in sites:
			var d: float = Game.flat_dist(s["pos"], p["start"])
			if (not Game.allied(pid, s.owner) or not Game.players[s.owner].alive) and d < bd:
				bd = d
				goal = s
		if goal == null:
			continue
		var men: Array = Game.units.filter(func(u):
			return (u.alive and u.owner_id == pid and not u.is_vehicle and u.def["role"] == "combat"
				and not u.def["hero"] and u.order == "idle" and u.garrison < 0 and u.weapon != null))
		men.sort_custom(func(a, b): return Game.flat_dist(a.position, goal["pos"]) < Game.flat_dist(b.position, goal["pos"]))
		for i in mini(3, men.size()):
			men[i].cmd_move((goal["pos"] as Vector3) + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 4.5, true)

# ---------------------------------------------------------------- Darstellung

func _process(delta: float) -> void:
	_anim += delta
	for s in sites:
		var seen: bool = Game.spectator or Game.lockstep.replaying or Game.is_explored(s["pos"])
		(s["node"] as Node3D).visible = seen
		if not seen:
			continue
		var o := int(s["owner"])
		var lb: Label3D = s["label"]
		if int(s["by"]) >= 0:
			lb.text = "%s\n%d %%" % [KINDS[s["kind"]]["name"], int(100.0 * float(s["t"]) / NEED)]
			lb.modulate = Game.players[int(s["by"])]["color"].lightened(0.35)
		else:
			lb.text = "%s\n%s" % [KINDS[s["kind"]]["name"], "frei" if o < 0 else Game.players[o]["name"]]
			lb.modulate = Color(1, 1, 1, 0.85) if o < 0 else Game.players[o]["color"].lightened(0.35)
		(s["flag_mat"] as StandardMaterial3D).albedo_color = Color(0.8, 0.8, 0.78) if o < 0 else Game.players[o]["color"]
		if s.has("arm") and o >= 0:
			(s["arm"] as Node3D).rotation.x = sin(_anim * 1.5) * 0.22
		if s["kind"] == "radio" and Game.allied(o, Game.human) and Game.players[o].alive and not Game.spectator:
			s["see"] = float(s.get("see", 0.0)) - delta
			if float(s["see"]) <= 0.0:
				s["see"] = 1.0
				Game.reveals.append({"pos": s["pos"], "radius": 45.0, "until": Game.time + 1.5, "pid": o})

func _build(s: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = s["pos"]
	var concrete := Models.mat(Color(0.5, 0.49, 0.46), 0.0, 0.95)
	var steel := Models.mat(Color(0.36, 0.38, 0.4), 0.6, 0.5)
	var dark := Models.mat(Color(0.12, 0.12, 0.13), 0.4, 0.6)
	var rust := Models.mat(Color(0.45, 0.25, 0.14), 0.3, 0.85)
	Models.box(root, Vector3(4.4, 0.16, 4.4), Vector3(0, 0.06, 0), concrete)
	match String(s["kind"]):
		"oil":
			for x in [-0.45, 0.45]:
				Models.box(root, Vector3(0.14, 2.9, 0.14), Vector3(x, 1.5, -0.35), rust, Vector3(0.2, 0, 0))
				Models.box(root, Vector3(0.14, 2.9, 0.14), Vector3(x, 1.5, 0.35), rust, Vector3(-0.2, 0, 0))
			var arm := Node3D.new()
			arm.position = Vector3(0, 2.95, 0)
			root.add_child(arm)
			Models.box(arm, Vector3(0.3, 0.34, 4.0), Vector3(0, 0.15, 0), rust)
			Models.box(arm, Vector3(0.36, 1.0, 0.5), Vector3(0, -0.1, 2.0), dark)
			Models.box(arm, Vector3(0.7, 0.8, 0.6), Vector3(0, 0.0, -1.8), steel)
			Models.cyl(root, 0.05, 0.05, 2.2, Vector3(0, 1.2, 1.95), dark)
			Models.box(root, Vector3(1.0, 0.8, 0.9), Vector3(0, 0.5, -1.6), steel)
			Models.cyl(root, 0.65, 0.65, 1.4, Vector3(1.55, 0.8, -1.2), rust)
			s["arm"] = arm
		"hospital":
			var cloth := Models.mat(Color(0.78, 0.77, 0.7), 0.0, 0.95)
			var red := Models.mat(Color(0.75, 0.1, 0.1), 0.0, 0.7)
			Models.box(root, Vector3(3.4, 1.4, 3.6), Vector3(0, 0.8, 0), cloth)
			for x in [-1.0, 1.0]:
				Models.box(root, Vector3(2.3, 0.12, 3.9), Vector3(x * 0.92, 1.95, 0), cloth, Vector3(0, 0, -x * 0.55))
			Models.box(root, Vector3(0.9, 0.26, 0.06), Vector3(0, 1.2, 1.83), red)
			Models.box(root, Vector3(0.26, 0.9, 0.06), Vector3(0, 1.2, 1.83), red)
			Models.box(root, Vector3(0.8, 0.5, 0.6), Vector3(-1.9, 0.35, 1.7), concrete)
		"repair":
			for x in [-1.7, 1.7]:
				for z in [-1.7, 1.7]:
					Models.box(root, Vector3(0.22, 2.7, 0.22), Vector3(x, 1.4, z), steel)
			Models.box(root, Vector3(4.0, 0.18, 4.0), Vector3(0, 2.8, 0), Models.mat(Color(0.75, 0.55, 0.12), 0.2, 0.7))
			Models.box(root, Vector3(0.3, 0.3, 3.6), Vector3(0, 2.5, 0), dark)
			Models.cyl(root, 0.04, 0.04, 1.1, Vector3(0, 1.9, 0.4), dark)
			Models.box(root, Vector3(1.3, 0.9, 0.6), Vector3(-1.1, 0.55, -1.4), rust)
			Models.cyl(root, 0.3, 0.3, 0.9, Vector3(1.3, 0.55, -1.4), steel)
		_:
			for x in [-0.7, 0.7]:
				for z in [-0.7, 0.7]:
					Models.box(root, Vector3(0.12, 6.4, 0.12), Vector3(x * 0.65, 3.2, z * 0.65), steel, Vector3(-z * 0.1, 0, x * 0.1))
			for y in [1.4, 2.8, 4.2, 5.4]:
				var w: float = 1.15 - y * 0.12
				Models.box(root, Vector3(w, 0.07, w), Vector3(0, y, 0), steel)
			Models.cyl(root, 0.75, 0.1, 0.4, Vector3(0.4, 5.0, 0.5), concrete, Vector3(1.2, 0.4, 0))
			Models.cyl(root, 0.06, 0.06, 1.6, Vector3(0, 7.1, 0), Models.mat(Color(1, 0.15, 0.1), 0.0, 0.4, 2.0))
			Models.box(root, Vector3(1.2, 1.2, 1.0), Vector3(1.4, 0.7, -1.3), concrete)
	Models.cyl(root, 0.05, 0.05, 3.6, Vector3(-2.0, 1.9, -2.0), steel)
	var flag := Models.mat(Color(0.8, 0.8, 0.78), 0.0, 0.8).duplicate()
	Models.box(root, Vector3(0.04, 0.7, 1.1), Vector3(-2.0, 3.3, -1.45), flag)
	s["flag_mat"] = flag
	var lb := Label3D.new()
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.font_size = 40
	lb.outline_size = 10
	lb.pixel_size = 0.018
	lb.position = Vector3(0, 8.2 if s["kind"] == "radio" else 4.9, 0)
	root.add_child(lb)
	s["label"] = lb
	s["node"] = root
