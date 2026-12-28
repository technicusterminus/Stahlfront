extends RefCounted
const Troops := preload("res://scripts/troops.gd")
const FX = preload("res://scripts/fx.gd")
## Truppentransporter: Infanterie steigt ein, fährt mit und steigt an einem Ziel wieder aus.
## Wer an Bord ist, fehlt in Game.units. Damit ist er weder Ziel noch Hindernis noch Sichtquelle, bleibt aber am Leben.
## Alles hier läuft im Simulationstakt und zieht keinen Zufall (Lockstep).

const LAND_TIME := 1.0       # so lange sinkt der Transportheli bis zum Boden
const DROP_EVERY := 0.35     # Abstand zwischen zwei Aussteigenden
const SHORE_REACH := 11.0    # vom Boot bis zur begehbaren Uferzelle
const BAIL_HP := 0.5         # Verlust derer, die aus einem zerstörten Fahrzeug springen

static func is_carrier(t) -> bool:
	return t != null and is_instance_valid(t) and t.is_unit and t.alive and int(t.def["transport"]) > 0

static func aboard(o) -> bool:
	return o != null and is_instance_valid(o) and o.is_unit and o.carrier != null

## Nur Fußtruppen fahren mit, auch Helden und Arbeiter.
static func can_ride(u) -> bool:
	return u.is_unit and u.alive and u.carrier == null and not u.is_vehicle

static func boarding(t) -> Array:
	return Game.units.filter(func(u): return u.alive and u.order == "board" and u.board_target == t)

static func free_seats(t) -> int:
	return int(t.def["transport"]) - t.passengers.size()

## Grund, warum jetzt niemand zusteigen kann ("" = geht).
static func why_not(t, pid: int) -> String:
	if not is_carrier(t) or t.owner_id != pid:
		return "Einsteigen geht nur in eigene Transporter."
	if free_seats(t) <= 0:
		return "%s ist voll besetzt." % t.def["name"]
	return ""

static func reach(t) -> float:
	return SHORE_REACH if t.naval else float(t.radius) + 2.4

## Verladebefehl: Fußtruppen laufen zum Transporter, Boot und Heli kommen ihnen entgegen.
static func load_units(t, us: Array) -> int:
	var seats := free_seats(t) - boarding(t).filter(func(u): return not us.has(u)).size()
	var riders: Array = us.filter(func(u): return can_ride(u))
	riders.sort_custom(func(a, b):
		var da: float = a.position.distance_squared_to(t.position)
		var db: float = b.position.distance_squared_to(t.position)
		return da < db if da != db else Game.nid(a) < Game.nid(b))
	riders = riders.slice(0, maxi(seats, 0))
	if riders.is_empty():
		return 0
	for u in riders:
		u.cmd_board(t)
	var nearest: Vector3 = riders[0].position
	if t.naval and Game.flat_dist(t.position, nearest) > SHORE_REACH:
		var quay := landing(t, nearest)
		if not quay.is_empty():
			t.cmd_move(quay["stop"])
	elif t.flying and Game.flat_dist(t.position, nearest) > 12.0:
		t.cmd_move(nearest)
	return riders.size()

## Anlegestelle für ein Ziel: Wasserzelle fürs Boot und begehbare Uferzelle daneben. Leer, wenn dort niemand an Land kann.
static func landing(t, goal: Vector3) -> Dictionary:
	if not t.naval:
		return {"stop": goal, "exit": goal}
	var sea_cell: Vector2i = Game.nearest_free(Game.world_to_cell(goal), 40, true)
	if not Game.is_free(sea_cell, true):
		return {}
	var route: Array = Game.find_path(t.position, Game.cell_center(sea_cell), true)
	if route.is_empty() and Game.flat_dist(t.position, Game.cell_center(sea_cell)) > 4.0:
		return {}
	var stop: Vector3 = Game.cell_center(sea_cell) if route.is_empty() else route.back()
	var exit = shore_cell(stop, goal)
	return {} if exit == null else {"stop": stop, "exit": exit}

## Begehbare Zelle in Reichweite des Bootes, möglichst nah am Ziel.
static func shore_cell(from: Vector3, goal: Vector3):
	var c: Vector2i = Game.world_to_cell(from)
	var span := int(ceil(SHORE_REACH / Game.CELL))
	var best = null
	var best_d := INF
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			var n := c + Vector2i(x, z)
			if not Game.is_free(n):
				continue
			var p: Vector3 = Game.cell_center(n)
			var d: float = Game.flat_dist(p, from)
			if d > SHORE_REACH:
				continue
			d += Game.flat_dist(p, goal) * 0.5
			if d < best_d:
				best_d = d
				best = p
	return best

static func board(u, t) -> void:
	u.enter_idx = -1
	u.waypoints.clear()
	u.path.clear()
	u.target = null
	u.burst_left = 0
	u.burst_target = null
	u.board_target = null
	u.ability_state = ""
	u.speed_now = 0.0
	u.order = "aboard"
	u.set_selected(false)
	stow(u, t)
	if t.visible:
		FX.dust(u.position + Vector3(0, 0.2, 0), 0.3)

## Platz an Bord einnehmen; auch beim Laden eines Spielstands.
static func stow(u, t) -> void:
	# Erst versetzen: Der Sprung verwirft das Raster, in dem die Einheit in diesem Takt noch steht.
	u.position = t.position
	u.carrier = t
	if not t.passengers.has(u):
		t.passengers.append(u)
	u.visible = false
	Game.units.erase(u)

## Mitfahren: im geschlossenen Fahrzeug unsichtbar, im offenen Landungsboot in Zweierreihen auf dem Ladedeck.
static func ride(u) -> void:
	var t = u.carrier
	if not t.naval:
		u.position = t.position
		return
	var k: int = t.passengers.find(u)
	var seat := Vector3(-0.75 + 0.75 * float(k % 3), 0.75 + t.body.position.y, 3.1 - 0.95 * float(k / 3)) * float(t.def["scale"])
	u.position = t.transform * seat
	u.transform.basis = t.transform.basis
	u.visible = t.visible

static func put_out(u, p: Vector3) -> void:
	var t = u.carrier
	u.carrier = null
	if t != null and is_instance_valid(t):
		t.passengers.erase(u)
	u.position = Vector3(p.x, Game.terrain.ground_y(p.x, p.z), p.z)
	u.order = "idle"
	u.guard_pos = u.position
	u.dest = u.position
	u.last_hit_t = Game.time if t == null else t.last_hit_t
	Game.units.append(u)
	# Gleiche Reihenfolge im Baum wie in der Einheitenliste, sonst läuft ein geladener Spielstand anders weiter.
	Troops.reorder(u)
	u.visible = u.owner_id == Game.human or Game.spectator or Game.is_visible_cell(u.position)

## Ein Platz je Aussteigendem, im Halbkreis um die Absetzstelle in Richtung Ziel.
static func _spread(k: int, from: Vector3, goal: Vector3) -> Vector3:
	var dir := Vector3(goal.x - from.x, 0, goal.z - from.z)
	dir = dir.normalized() if dir.length() > 0.5 else Vector3(0, 0, 1)
	var angle := (float(k % 5) - 2.0) * 0.5
	return from + dir.rotated(Vector3.UP, angle) * (3.5 + 2.2 * float(k / 5))

## Den nächsten Mitfahrer absetzen. false, wenn hier niemand aussteigen kann.
static func drop_next(t) -> bool:
	if t.passengers.is_empty():
		return false
	var exit = null
	if t.naval:
		exit = shore_cell(t.position, t.unload_goal)
	else:
		# hinter dem Fahrzeug hinaus, der Heli setzt sie neben sich ab
		var back: Vector3 = t.position - Vector3(sin(t.heading), 0, cos(t.heading)) * (float(t.radius) + 0.8)
		var cell: Vector2i = Game.nearest_free(Game.world_to_cell(back), 4)
		if Game.is_free(cell):
			exit = back if Game.is_free(Game.world_to_cell(back)) else Game.cell_center(cell)
	if exit == null:
		return false
	var u = t.passengers[0]
	put_out(u, exit)
	var away: Vector3 = t.unload_goal if Game.flat_dist(t.unload_goal, exit) > 1.0 else exit - (t.position - exit)
	u.cmd_move(Game.cell_center(Game.nearest_free(Game.world_to_cell(_spread(t.drop_count, exit, away)), 4)), true)
	t.drop_count += 1
	return true

## Das Fahrzeug ist zerstört. Vom Boden springt die Truppe angeschlagen ab, aus Luft und Wasser rettet sich niemand.
static func on_carrier_lost(t, killer_pid: int, killer) -> void:
	if t.passengers.is_empty():
		return
	var names: int = t.passengers.size()
	var lost: bool = t.flying or t.naval
	var k := 0
	for u in t.passengers.duplicate():
		if lost:
			u.last_hit_type = ""
			u.die(killer_pid, killer)
			continue
		var a := TAU * float(k) / float(names)
		var p: Vector3 = t.position + Vector3(cos(a), 0, sin(a)) * (float(t.radius) + 1.0)
		put_out(u, Game.cell_center(Game.nearest_free(Game.world_to_cell(p), 6)))
		u.hp = maxf(1.0, minf(u.hp, u.max_hp * BAIL_HP))
		u.last_hit_t = Game.time
		k += 1
	t.passengers.clear()
	if t.owner_id == Game.human:
		Game.notify(("%d Mann mit %s verloren." if lost else "%d Mann retten sich aus %s.") % [names, t.def["name"]], Color(1, 0.5, 0.35) if lost else Color(1, 0.8, 0.4))

## Beim Seitenwechsel oder Aufgeben: alle unverletzt hinaus.
static func evacuate(t) -> void:
	for u in t.passengers.duplicate():
		put_out(u, Game.cell_center(Game.nearest_free(Game.world_to_cell(t.position), 8)))

static func cargo_text(t) -> String:
	var counts := {}
	for u in t.passengers:
		var n: String = u.def["name"]
		counts[n] = counts.get(n, 0) + 1
	var parts: Array = []
	for n in counts:
		parts.append("%d× %s" % [counts[n], n])
	var head := "An Bord %d/%d" % [t.passengers.size(), int(t.def["transport"])]
	return head if parts.is_empty() else head + ": " + ", ".join(parts)
