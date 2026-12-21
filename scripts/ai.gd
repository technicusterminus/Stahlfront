extends Node
const Strongholds = preload("res://scripts/strongholds.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Heroes = preload("res://scripts/heroes.gd")
const Transport = preload("res://scripts/transport.gd")
const Capture = preload("res://scripts/capture.gd")
## Computergegner: Basisbau, Wirtschaft, Produktion, Angriffswellen, Fähigkeiten, Superwaffe.

var pid = 0
var faction = ""
var order_list: Array = []
var think_t = 1.0
var wave = 0
## Offensive Generalsfähigkeiten der KI warten auf Leicht und Mittel die Aufbauphase des Menschen ab (Sekunden ab Gefechtsbeginn).
## Grundlage: Nachschubzentrum 15 s Bauzeit + erster Lkw 8 s + Lesen der Hinweise und Platzieren ca. 45 s + erste Fahrt zum Depot ca. 40 s
## + Puffer = 180 s. Auf Schwer (Stufe 2) gilt keine Sperre. Aufklärung und wirtschaftliche Fähigkeiten sind nie gesperrt.
const OFFENSIVE_POWER_GRACE_S := 180.0
const NON_OFFENSIVE_POWERS := ["cash", "heal_all", "reveal", "repair_field", "frenzy"]
const COASTAL_PATROL_SIZE := 3
const OPENING_TRAINING := {
	"west_hq": ["west_drone"],
	"west_factory": ["west_dunebuggy", "west_tank"],
	"red_barracks": ["red_inf", "red_inf", "red_at"],
	"shadow_factory": ["shadow_bike", "shadow_bike"],
}
const WEST_ANTI_INFANTRY_OPENING := ["west_dunebuggy", "west_dunebuggy", "west_tank"]
const FIELD_ROLES := {"west": "relay", "red": "aid", "shadow": "reclaim"}
const RECENT_HIT_WINDOW := 14.0
var convoy_minimum_threats := 2
const LOGISTICS_RESPONSE_RADIUS := 75.0
var _t_start := 0.0
var _log_economy := OS.get_cmdline_user_args().has("--economy-log")
var _next_report := 60.0
var next_attack = 0.0
var attackers: Array = []
var base_guards: Array = []
var event_squad: Array = []   # Trupp, der gerade ein Gefechtsereignis sichert
var raiders: Array = []      # Plänkler auf Beutezug (Kradräuber, Sandviper)
var returning_bikes: Array = []
var first_bike_raid := false
var shadow_midgame := false
var _counter_deadline := 0.0
var _rebuild_fund := false
var expansion_site = null
var maintain_extra_pickup := false
var next_expansion_check := 0.0
var next_raid = 0.0
var rng = RandomNumberGenerator.new()
var hq_pos = Vector3.ZERO
var target_pid = -1
var shore_duel := false
var free_match := true
var opening_training := {}
var opening_rally = null
var west_facing_red := false
var shadow_facing_west := false
var west_land_skirmish := false
var logistics_guards: Array = []
var loading_guards: Array = []
var _red_interceptors: Array = []
var use_loading_posts := true
var _logistics_response_at := -99.0
var _next_field_attempt := 0.0
var _next_scout_depot := 0

func setup(p: int, test_seed = null, skirmish := true) -> void:
	pid = p
	_t_start = Game.time
	faction = Game.faction_of(p)
	if Game.lockstep.online or (Game.lockstep.replaying and test_seed == null):
		rng.seed = Game.rng.seed * 7919 + pid * 104729   # Mehrspieler: alle Rechner würfeln gleich
	elif test_seed != null:
		rng.seed = int(test_seed) * 7919 + ["west", "red", "shadow"].find(faction) * 104729 + pid
	else:
		rng.randomize()
	var base = ["supply", "power", "barracks", "power", "factory", "defense", "power", "airfield", "dock", "tech", "power", "defense", "supply", "power", "super", "defense", "power", "defense"]
	if Game.faction_openings:
		match faction:
			"west":
				base = ["supply", "power", "factory", "barracks", "power"] + base.slice(5)
			"red":
				base = ["barracks", "supply", "power", "factory", "power"] + base.slice(5)
			"shadow":
				base = ["supply", "factory", "barracks"] + base.slice(5)
	free_match = skirmish
	shore_duel = (Game.map_spec.get("shore_duel", false) or Game.coastal_control != null) and Game.players.size() == 2
	west_land_skirmish = free_match and Game.faction_openings and faction == "west" and not shore_duel
	if shore_duel:
		base.erase("dock")
		base.insert(base.find("factory") + 1, "dock")
	for r in base:
		var id: String = faction + "_" + r
		if Defs.buildings.has(id):
			if west_land_skirmish and r == "power" and "power" in order_list:
				continue
			order_list.append(r)
	if Game.difficulty == 0:
		order_list.erase("super")
	next_attack = [420.0, 300.0, 220.0][Game.difficulty]
	next_raid = [360.0, 260.0, 180.0][Game.difficulty]
	hq_pos = Game.players[p]["start"]
	if Game.faction_openings:
		opening_rally = _find_opening_rally()
		shadow_facing_west = (free_match and faction == "shadow" and Game.players.size() == 2
			and Game.coastal_control == null
			and Game.players.any(func(other): return other.faction == "west" and Game.enemies(pid, other.id)))
		if shadow_facing_west and shore_duel:
			next_fleet = 180.0
		west_facing_red = faction == "west" and Game.players.any(func(other): return other["faction"] == "red")
		if faction == "shadow":
			first_bike_raid = true
			next_raid = 240.0 if Game.difficulty == 0 else 0.0

func _physics_process(delta: float) -> void:
	if not Game.running or Game.game_over:
		return
	var p: Dictionary = Game.players[pid]
	if not p["alive"]:
		return
	think_t -= delta
	if think_t > 0.0:
		return
	think_t = 1.0 + rng.randf() * 0.3
	var hq = _first_building("hq")
	if hq != null:
		hq_pos = hq.position
	shadow_midgame = Game.faction_openings and faction == "shadow" and not first_bike_raid and Game.time >= 300.0
	if shadow_midgame and Game.time >= next_expansion_check:
		next_expansion_check = Game.time + 10.0
		expansion_site = _shadow_expansion_site() if _count_role("supply") == 1 else null
	_economy()
	_construction()
	_production()
	_research()
	_garrison()
	_military()
	_capture()
	if Game.faction_openings and faction == "west":
		_support_west_armor()
	for u in _army():
		if u.def["hero"]:
			Heroes.ai_use(u)
	_raids()
	_naval()
	if shadow_facing_west:
		_shadow_fire_control()
	_transports()
	_powers()
	_superweapon()
	if _log_economy and Game.time >= _next_report:
		var trucks := _mine_units().filter(func(u): return u.def.role == "harvester")
		print("WIRTSCHAFT ",faction," t=",int(Game.time)," Geld=",int(p.credits)," Einkommen=",int(p.income),
			" Fahrer=",trucks.size()," Frachtarten=",trucks.map(func(u): return u.h_kind),
			" Lager=",_count_role("supply",false)," Land=",_army().size()," Flotte=",_fleet().size(),
			" Verluste=",p.losses," Ressourcen=",p.res," Arbeiter=",_mine_units().filter(func(u): return u.def.role == "dozer").size(),
			" Zentralen=",_count_role("hq",false)," Lagerorte=",_mine_buildings().filter(func(b): return b.def.role == "supply" and b.complete).map(func(b): return Game.world_to_cell(b.position)))
		_next_report += 60.0

# ---------------------------------------------------------------- Hilfen

func _mine_units() -> Array:
	return Game.units.filter(func(u): return u.owner_id == pid and u.alive)

func _mine_buildings() -> Array:
	return Game.buildings.filter(func(b): return b.owner_id == pid and b.alive)

func _first_building(role: String):
	for b in Game.buildings:
		if b.owner_id == pid and b.alive and b.complete and b.def["role"] == role and b.def["faction"] == faction:
			return b
	return null

## Nur Gebäude der eigenen Fraktion: ein erbeutetes Werk ersetzt das eigene im Bauplan nicht.
func _count_role(role: String, include_incomplete := true) -> int:
	var n = 0
	for b in Game.buildings:
		if b.owner_id == pid and b.alive and b.def["role"] == role and b.def["faction"] == faction and (include_incomplete or b.complete):
			n += 1
	return n

func _credits() -> float:
	return Game.players[pid]["credits"]

func _support_west_armor() -> void:
	var lead = null
	var distance := -1.0
	for u in attackers + event_squad + logistics_guards:
		if not is_instance_valid(u) or not u.alive or u.max_shield <= 0.0 or u.flying or u.naval:
			continue
		var advance := Game.flat_dist(u.position, hq_pos)
		if advance > distance:
			lead = u
			distance = advance
	var goal = opening_rally
	if lead != null:
		var position: Vector3 = lead.position
		goal = position + (hq_pos - position).normalized() * minf(12.0, distance)
	if goal == null:
		return
	for scout in _mine_units():
		if scout.def["id"] != "west_drone" or Game.flat_dist(scout.position, goal) <= 8.0:
			continue
		if scout.order == "idle" or Game.flat_dist(scout.dest, goal) > 9.0:
			scout.cmd_move(goal)

func _find_opening_rally():
	var best = null
	var distance := INF
	for depot in Game.depots:
		if depot.kind != "supply" or Game.players.any(func(p): return Game.flat_dist(p["start"], depot.position) < 50.0):
			continue
		var d := Game.flat_dist(hq_pos, depot.position)
		if d < distance:
			var outside: Vector3 = depot.position.lerp(hq_pos, minf(8.0 / d, 1.0))
			var cell := Game.nearest_free(Game.world_to_cell(outside))
			if Game.is_free(cell):
				best = Game.cell_center(cell)
				distance = d
	return best

# ---------------------------------------------------------------- Wirtschaft

func _economy() -> void:
	var harv = 0
	var contacts = null
	var supply = _first_building("supply") if free_match and Game.faction_openings and faction == "west" else null
	var market = _first_building("tech") if free_match and faction == "shadow" else null
	for u in _mine_units():
		if u.def["role"] == "harvester":
			var kind = _harvest_kind(harv)
			harv += 1
			if supply != null and u.cargo == 0.0 and u.h_kind == kind and is_instance_valid(u.h_depot) and u.h_depot.supply > 0:
				var home = u.h_home if is_instance_valid(u.h_home) and u.h_home.alive else u.nearest_supply_center()
				if Game.flat_dist(home.position, u.h_depot.position) > home.def.sight:
					if contacts == null:
						contacts = _spotted_units(true)
					if contacts.size() >= convoy_minimum_threats and _shelter_convoy(u, home, contacts):
						continue
			if u.order == "idle":
				u.cmd_harvest(null, kind)
			elif u.order == "harvest" and u.cargo == 0.0 and u.h_state == "to_depot" and u.h_kind != kind:
				u.cmd_harvest(null, kind)
			if market != null and u.order == "harvest" and u.cargo == 0.0 and u.h_state == "to_depot" and is_instance_valid(u.h_depot) and u.h_depot.supply > 0.0:
				if contacts == null:
					contacts = _spotted_units(true)
				_choose_shadow_unload(u, market, contacts)
	var supplies = _count_role("supply", false)
	var per_supply := 4 if free_match or Game.difficulty == 2 else 3
	var want: int = mini(supplies * per_supply, 8)
	# Einen zusätzlichen Nachschubfahrer erst finanzieren, danach Verluste am Stammlager ersetzen.
	if shadow_midgame and supplies == 1 and _count_role("supply") == 1 and _defer_shadow_expansion():
		if harv > want:
			maintain_extra_pickup = true
		if maintain_extra_pickup or (harv == want and _can_add_shadow_pickup()):
			want += 1
	else:
		maintain_extra_pickup = false
	if harv < want:
		for building in _mine_buildings():
			if building.complete and building.def["role"] == "supply" and building.queue.is_empty():
				var p: Dictionary = Game.players[pid]
				if shadow_midgame and Game.time - float(p.get("logistics_hit_at", -99.0)) < RECENT_HIT_WINDOW:
					if Game.flat_dist(building.position, p["logistics_hit_pos"]) < 30.0:
						# Bei nur einem verbliebenen Fahrer die sichere Produktion wieder aufnehmen,
						# auch wenn der Überfall noch keine 14 Sekunden zurückliegt.
						if harv > 1 or not free_match or (harv == 0 and not (_rebuild_fund or _multiple_fronts())) or _spotted_units(true).any(func(e):
								return Game.flat_dist(e.position,building.position) < e.weapon.range + building.radius + 5.0):
							continue
				if harv >= 2 and _credits() < _economic_floor() + Defs.units[Defs.harv_of(faction)].cost:
					break
				building.queue_unit(Defs.harv_of(faction))
				break
	if use_loading_posts and free_match and Game.faction_openings and faction == "red":
		_staff_red_loading_post()

func _staff_red_loading_post() -> void:
	var reserves := _army().filter(func(u):
		return not attackers.has(u) and not raiders.has(u) and not logistics_guards.has(u) and not event_squad.has(u))
	var need: int = [5, 7, 9][Game.difficulty] + mini(wave * 2, 14)
	var in_danger: bool = Game.time - float(Game.players[pid].get("attacked_at", -99.0)) < 8.0
	# Ein Treffer am eigenen Verladeposten ist kein Rückruf. Beide
	# Wachen behalten auch eine bereits begonnene Zielaufnahme.
	var player: Dictionary = Game.players[pid]
	if (in_danger and Game.time - float(player.get("logistics_hit_at",-99.0)) < 8.0
			and loading_guards.size() >= 2 and loading_guards.all(func(u):
				return (is_instance_valid(u) and u.alive and u.order == "guard" and not u.pinned
					and Game.flat_dist(u.guard_pos,player.logistics_hit_pos) <= 24.0))):
		return
	var depot = null
	var warehouse = null
	var forward_post := false
	if reserves.size() >= 4 and not in_danger and (Game.time + 12.0 < next_attack or reserves.size() >= need + 2):
		for truck in _mine_units():
			if truck.def.id != "red_harv" or truck.order != "harvest" or truck.h_kind != "supply" or not is_instance_valid(truck.h_depot) or truck.h_depot.supply <= 0.0:
				continue
			var home = truck.h_home if truck.can_unload_at(truck.h_home) else truck.nearest_supply_center()
			if home == null or Game.flat_dist(home.position, truck.h_depot.position) >= 24.0:
				continue
			if depot == null:
				depot = truck.h_depot
				warehouse = home
			if reserves.size() >= need + 2 and Game.flat_dist(truck.h_depot.position,hq_pos) > 55.0:
				depot = truck.h_depot
				warehouse = home
				forward_post = true
				break
	var slots: Array[Vector3] = []
	if depot != null:
		var route: Vector3 = warehouse.position - depot.position
		route.y = 0.0
		var side := route.normalized().cross(Vector3.UP)
		for sign_ in [-1.0, 1.0]:
			var cell := Game.world_to_cell(depot.position + side * sign_ * 6.0)
			if Game.is_free(cell):
				slots.append(Game.cell_center(cell))
		# Abseits der Basis braucht die Verladung eine vorgeschobene
		# Sicherung. Erst die beiden Ladeplätze, dann die Anfahrt decken.
		if forward_post and slots.size() == 2 and reserves.size() >= need + 5:
			var ahead: Vector3 = depot.position - hq_pos
			ahead.y = 0.0
			ahead = ahead.normalized()
			var flank := ahead.cross(Vector3.UP)
			for offset in [-5.0,0.0,5.0]:
				var cell := Game.world_to_cell(depot.position + ahead * 10.0 + flank * offset)
				if Game.is_free(cell):
					slots.append(Game.cell_center(cell))
	var previous := loading_guards
	loading_guards = []
	if slots.size() >= 2:
		for index in slots.size():
			var slot := slots[index]
			var candidates := reserves.filter(func(u):
				if (forward_post and previous.has(u) and not loading_guards.has(u) and u.order=="guard"
						and not u.pinned and Game.flat_dist(u.guard_pos,slot) <= 1.0):
					return true
				return (u.def.horde and not u.pinned and not loading_guards.has(u)
					and (u.order == "idle" or previous.has(u)) and not is_instance_valid(u.target)
					and (forward_post or Game.flat_dist(u.position, slot) < 24.0)))
			candidates.sort_custom(func(a, b):
				# Am Stammlager eine Panzerfaust, außen bevorzugt Panzerabwehr.
				if (loading_guards.is_empty() or slots.size()>2) and (a.def.id=="red_at") != (b.def.id=="red_at"):
					return a.def.id=="red_at"
				return a.position.distance_squared_to(slot) < b.position.distance_squared_to(slot))
			for guard in candidates:
				if forward_post and previous.has(guard) and guard.order=="guard" and Game.flat_dist(guard.guard_pos,slot) <= 1.0:
					loading_guards.append(guard)
					break
				var path := Game.find_path(guard.position, slot)
				if not path.is_empty() and Game.flat_dist(path.back(), slot) < 2.0:
					loading_guards.append(guard)
					break
			if loading_guards.size() < index+1:
				break
		if loading_guards.size() >= 2:
			for i in loading_guards.size():
				if loading_guards[i].order != "guard" or Game.flat_dist(loading_guards[i].guard_pos, slots[i]) > 1.0:
					loading_guards[i].cmd_guard(slots[i])
		else:
			loading_guards.clear()
	for guard in previous:
		if is_instance_valid(guard) and guard.alive and guard.order == "guard" and not loading_guards.has(guard):
			guard.cmd_stop()

func _choose_shadow_unload(pickup, market, contacts: Array) -> void:
	var regular = pickup.nearest_supply_center()
	var origin: Vector3 = pickup.h_depot.position
	var market_distance := Game.flat_dist(origin, market.position)
	var destination = regular
	if regular == null or market_distance + 3.0 < Game.flat_dist(origin, regular.position):
		var route := Game.find_path(origin, market.position)
		if not route.is_empty() and Game.flat_dist(route.back(), market.position) < market.radius + 3.2 and not _exposed_road(pickup, origin, route, contacts):
			var regular_route := Game.find_path(origin, regular.position) if regular != null else []
			if regular_route.is_empty() or _road_length(origin, route) + 3.0 < _road_length(origin, regular_route):
				destination = market
	if destination != null:
		pickup.h_home = destination

func _road_length(origin: Vector3, route: Array) -> float:
	var length := 0.0
	var previous := origin
	for point: Vector3 in route:
		length += Game.flat_dist(previous, point)
		previous = point
	return length

## Erst auf ein erreichbares Vorkommen desselben Rohstoffs ausweichen, sonst am Lager warten.
func _shelter_convoy(truck, home, contacts: Array) -> bool:
	var route: Array = truck.path
	if truck.order != "harvest" or truck.h_state != "to_depot" or route.is_empty():
		route = Game.find_path(truck.position, truck.h_depot.position)
	if not _exposed_road(truck, truck.position, route, contacts, convoy_minimum_threats):
		return false
	var alternatives: Array = Game.depots.filter(func(d):
		if d == truck.h_depot or d.kind != truck.h_kind or d.supply <= 0.0:
			return false
		var distance := Game.flat_dist(home.position, d.position)
		return not Game.players.any(func(other): return other.alive and Game.enemies(pid, other.id) and Game.flat_dist(other.start, d.position) < distance))
	alternatives.sort_custom(func(a, b): return home.position.distance_squared_to(a.position) < home.position.distance_squared_to(b.position))
	for depot in alternatives:
		var outbound := Game.find_path(truck.position, depot.position)
		if outbound.is_empty() or Game.flat_dist(outbound.back(), depot.position) >= 4.6 or _exposed_road(truck, truck.position, outbound, contacts, convoy_minimum_threats):
			continue
		var inbound := Game.find_path(depot.position, home.position)
		if not inbound.is_empty() and Game.flat_dist(inbound.back(), home.position) < home.radius + 3.2 and not _exposed_road(truck, depot.position, inbound, contacts, convoy_minimum_threats):
			truck.cmd_harvest(depot)
			return true
	if Game.flat_dist(truck.position, home.position) > home.radius + 4.0:
		if truck.order != "move" or truck.dest != home.position:
			var fallback := Game.find_path(truck.position, home.position)
			if fallback.is_empty() or Game.flat_dist(fallback.back(), home.position) >= home.radius + 3.2 or _exposed_road(truck, truck.position, fallback, contacts, convoy_minimum_threats):
				return false
			truck.cmd_move(home.position)
	elif truck.order != "idle":
		truck.cmd_stop()
	return true

func _exposed_road(truck, origin: Vector3, route: Array, contacts: Array, minimum_threats := 3) -> bool:
	var start := origin
	for waypoint in route:
		var steps := maxi(1, ceili(Game.flat_dist(start, waypoint) / 10.0))
		for i in range(1, steps + 1):
			var point := start.lerp(waypoint, float(i) / steps)
			var threats := contacts.filter(func(enemy): return Game.flat_dist(enemy.position, point) <= enemy.weapon.range + truck.def.speed)
			if threats.size() < minimum_threats:
				continue
			# Nur Waffen, die denselben Abschnitt bedrohen, mit dem dort wirksamen Geleit vergleichen.
			var escorts := Game.units_near(point, 32.0).filter(func(u):
				return Game.allied(pid, u.owner_id) and u.weapon != null and threats.any(func(e):
					return u.can_target(e) and Game.flat_dist(u.position, e.position) <= u.weapon.range + u.def.speed))
			if threats.size() >= 2 * escorts.size():
				return true
		start = waypoint
	return false

func _can_add_shadow_pickup() -> bool:
	var next := _next_role()
	var building_cost := 0.0 if next.is_empty() else float(Defs.buildings[faction + "_" + next]["cost"])
	var vehicle_budget := 2 * int(Defs.units["shadow_tank"]["cost"])
	return _credits() >= building_cost + vehicle_budget + Defs.units["shadow_harv"]["cost"]

## Welcher Rohstoff als Nächstes geholt wird: reihum, aber nie einer, von dem schon reichlich da ist.
func _harvest_kind(i: int) -> String:
	# Unterhalb des Ausbaupolsters finanzieren zuerst zwei Fahrer den Neustart.
	# Nicht mehrere Fahrzeuge auf denselben fast vollen Rohstoff umleiten.
	if shadow_midgame and _rebuild_fund and _credits() < 6000.0:
		var stock: Dictionary = Game.players[pid].res
		if (i == 2 and stock.iron < 180.0) or (i == 1 and stock.iron < 60.0 and stock.steel < 40.0):
			return "iron"
		if i == 3 and stock.oil < 120.0:
			return "oil"
		if i == 4 and stock.wood < 120.0:
			return "wood"
		return "supply"
	# Ein gemeinsamer Vorratsgrenzwert darf nicht alle Fahrer gleichzeitig
	# zum selben Rohstoff schicken. Die Eröffnung bleibt bis zur ersten Rotte gleich.
	if free_match and Game.faction_openings and not first_bike_raid and _credits() >= 9000.0:
		var stock: Dictionary = Game.players[pid].res
		match i:
			1:
				if stock.iron < 450.0:
					return "iron"
			2:
				if stock.oil < 450.0:
					return "oil"
			3:
				if stock.wood < 450.0:
					return "wood"
				if stock.gold < 200.0:
					return "gold"
			5:
				if faction != "shadow" and stock.iron < 180.0:
					return "iron"
		return "supply"
	var cycle := ["supply", "iron", "supply", "wood", "supply", "oil", "supply", "supply", "gold"]
	if free_match:
		# Die ersten vier Sammler decken Nachschub, Stahlproduktion und Bauten ab.
		cycle = ["supply", "iron", "oil", "wood", "supply", "gold", "supply", "oil"]
		if Game.faction_openings and faction == "shadow" and opening_training.get("shadow_factory", 0) < OPENING_TRAINING["shadow_factory"].size():
			# Zwei Pickups finanzieren die Werkstatt auch nach Verlust des ersten Umschlagplatzes.
			cycle = ["supply", "supply", "iron", "oil", "wood", "gold", "supply", "oil"]
	var p: Dictionary = Game.players[pid]
	for k in cycle.size():
		var kind: String = cycle[(i + k) % cycle.size()]
		var stock: float = p["credits"] if kind == "supply" else p["res"][kind]
		var cap: float = 9000.0 if kind == "supply" else (200.0 if kind == "gold" else 450.0)
		if stock < cap:
			return kind
	return "supply"

# ---------------------------------------------------------------- Bauen

## Ein weiteres Umschlaglager braucht ein eigenes erreichbares Depot auf der eigenen Kartenhälfte.
func _shadow_expansion_site():
	var supply = _first_building("supply")
	if supply == null or _first_building("factory") == null:
		return null
	var claimed = Game.nearest_supply_depot(supply.position)
	var candidates: Array = []
	for depot in Game.depots:
		if depot == claimed or depot.kind != "supply" or depot.supply < Defs.units["shadow_harv"]["cargo"]:
			continue
		var d := Game.flat_dist(hq_pos, depot.position)
		if Game.players.any(func(other): return (other["alive"] and Game.enemies(pid, other["id"])
				and Game.flat_dist(other["start"], depot.position) < d)):
			continue
		candidates.append(depot)
	candidates.sort_custom(func(a, b): return hq_pos.distance_squared_to(a.position) < hq_pos.distance_squared_to(b.position))
	for depot in candidates:
		var cell = Game.suggest_supply_site("shadow_supply", pid, depot)
		if cell != null:
			var path := Game.find_path(hq_pos, Game.cell_center(cell))
			if not path.is_empty() and Game.world_to_cell(path.back()) == cell:
				return cell
	return null

## Solange die Grundverteidigung fehlt, lässt die KI entfernte Lager in der regulären Baufolge.
func _defer_shadow_expansion() -> bool:
	if expansion_site == null or _count_role("defense", false) >= 2:
		return false
	var supply = _first_building("supply")
	return supply != null and Game.flat_dist(supply.position, Game.cell_center(expansion_site)) > LOGISTICS_RESPONSE_RADIUS

## Infanterie benötigt keinen Stahl. Nur bei voller Auslastung und genügend
## Geld ausbauen. Ein drittes Lager setzt zwei fertige Umschlagplätze voraus.
func _can_expand_training(p: Dictionary) -> bool:
	if first_bike_raid or _base_alarm(p) or _credits() < 5000.0:
		return false
	var camps := _count_role("barracks")
	if camps < 1 or camps >= 3 or _count_role("factory", false) == 0:
		return false
	if faction == "red" and (camps != 1 or _count_role("supply",false) < 2 or p.power_prod <= p.power_use):
		return false
	if camps == 2 and (_credits() < 9000.0 or _count_role("supply", false) < 2):
		return false
	var camp_id: String = faction + "_barracks"
	for b in _mine_buildings():
		if b.def.id == camp_id and (not b.complete or b.queue.size() < 2):
			return false
	return Game.afford_why(pid, Defs.buildings[camp_id]).is_empty()

func _red_crossing() -> bool:
	if not free_match or not Game.faction_openings or faction != "red" or shore_duel:
		return false
	var rivers: Array = Game.map_spec.get("hand",{}).get("waters",[])
	return float(Game.map_spec.get("causeway",0.0)) > 0.0 or rivers.size() >= 2

func _next_role() -> String:
	var p: Dictionary = Game.players[pid]
	if (_shadow_duel() or (shadow_facing_west and _first_building("dock") != null)) and _can_expand_training(p):
		return "barracks"
	# Auf großen Duellkarten früh Ersatz für die langen Flankenwege
	# ausbilden, an Übergängen erst nach dem ersten Ausmarsch.
	var flank_training := (free_match and Game.faction_openings
		and faction == "red" and int(Game.map_spec.get("hand",{}).get("players",0)) > Game.players.size())
	if (((_red_crossing() and wave > 0) or flank_training) and Game.players.size() == 2
			and Game.players[1-pid].faction == "west" and _can_expand_training(p)):
		return "barracks"
	if shadow_midgame and _first_building("barracks") != null and _count_role("factory", false) > 0:
		var safe: bool = Game.time - float(p.get("logistics_hit_at", -99.0)) > RECENT_HIT_WINDOW
		if safe and expansion_site != null and _count_role("supply") == 1 and not _defer_shadow_expansion():
			if _credits() >= Defs.buildings["shadow_supply"]["cost"] + Defs.units["shadow_harv"]["cost"]:
				return "supply"
		if safe and _count_role("supply", false) >= 2 and _count_role("factory") == 1:
			var factory = _first_building("factory")
			var cost: Dictionary = Defs.buildings["shadow_factory"]
			# Erst Kapazität kaufen, wenn eine Werkstatt ausgelastet ist und noch Geld für Fahrzeuge bleibt.
			if factory.queue.size() >= 1 and _credits() >= cost["cost"] + 2 * Defs.units["shadow_tank"]["cost"] and Game.afford_why(pid, cost).is_empty():
				return "factory"
	if Defs.factions[faction]["uses_power"] and p["power_use"] > p["power_prod"] - 1 and _count_role("power") <= _count_role("power", false):
		if _count_role("barracks") > 0 or p["power_use"] > p["power_prod"]:
			return "power"
	# Auf Küstenkarten bindet die Werft den nächsten Bauplatz. Das zweite
	# Lager vorziehen, wenn danach noch Geld für den laufenden Betrieb bleibt.
	var expand_supply := faction == "red" or (shore_duel and faction == "west")
	if free_match and Game.faction_openings and expand_supply and _count_role("supply") == 1 and _first_building("supply") != null and _first_building("factory") != null:
		var depot: Dictionary = Defs.buildings[faction + "_supply"]
		if (Game.time - float(p.get("logistics_hit_at", -99.0)) > RECENT_HIT_WINDOW and Game.afford_why(pid, depot).is_empty()
				and _credits() >= depot["cost"] + Defs.units[faction + "_harv"]["cost"] + Defs.units[faction + "_tank"]["cost"]):
			return "supply"
	# An Engstellen rechtzeitig Feuerunterstützung aus der zweiten Reihe
	# ermöglichen. Erst nach dem Ausbau und mit laufender Fahrzeugproduktion.
	if (_red_crossing() and _count_role("tech") == 0 and _count_role("supply",false) >= 2
			and _first_building("factory") != null and not _base_alarm(p)
			and _credits() >= Defs.buildings.red_tech.cost + Defs.units.red_arty.cost
			and p.res.gold >= Defs.buildings.red_tech.res.gold and p.res.wood >= Defs.buildings.red_tech.res.wood):
		if p.power_prod - p.power_use + Defs.buildings.red_tech.power >= 0:
			return "tech"
		if _count_role("power") == _count_role("power",false):
			return "power"
	if west_land_skirmish:
		var barracks = _first_building("barracks")
		var factory = _first_building("factory")
		if barracks != null and factory != null:
			var tank: Dictionary = Defs.units.west_tank
			var steel: float = tank.res.steel
			var supply: Dictionary = Defs.buildings.west_supply
			# Jedes Nachschubzentrum verhüttet 2 Eisen und 1 Öl zu einem Stahl.
			if (_count_role("supply") == 1 and p.res.steel < steel and p.res.iron >= 2 * steel and p.res.oil >= steel
					and _credits() >= supply.cost + Defs.units.west_harv.cost + tank.cost and Game.afford_why(pid, supply).is_empty()):
				return "supply"
			var cost: Dictionary = Defs.buildings.west_barracks
			if (_count_role("barracks") == 1 and barracks.queue.size() >= 2 and factory.queue.size() >= 2
					and _credits() >= cost.cost + 2 * tank.cost and Game.afford_why(pid, cost).is_empty()):
				return "barracks"
	var have = {}
	for r in order_list:
		have[r] = have.get(r, 0) + 1
		if shadow_midgame and r == "supply" and have[r] > 1 and expansion_site == null:
			continue
		if _count_role(r) < have[r]:
			if west_land_skirmish and r != "power":
				# Beide Baudrohnen können gleichzeitig bauen. Bereits bestellte
				# Verbraucher und Reaktoren zählen für das nächste Gebäude mit.
				var headroom: int = p.power_prod - p.power_use
				for b in _mine_buildings():
					if not b.complete:
						headroom += int(b.def.power)
				if headroom + int(Defs.buildings[faction + "_" + r].power) < 0:
					return "power"
			return r
	return ""

## Bei Flächenschaden können freie Arbeiter eine laufende Produktion gemeinsam retten.
func _repair_under_fire(buildings: Array, dozers: Array) -> void:
	if not Game.faction_openings or faction != "shadow" or first_bike_raid:
		return
	# Braucht die Grundversorgung bald selbst eine Reparatur, teilt die Bauplanung die Arbeiter einzeln zu.
	for building in buildings:
		if (building.complete and building.def.role in ["hq", "supply"] and building.hp < building.max_hp * 0.7
				and Game.time - building.last_hit_t <= RECENT_HIT_WINDOW):
			return
	for b in buildings:
		if not b.complete or b.def.role not in ["barracks", "factory"] or b.hp >= b.max_hp * 0.8:
			continue
		if Game.time - b.last_hit_t > RECENT_HIT_WINDOW:
			continue
		var nearby_hit := buildings.any(func(other):
			return (other != b and Game.time - other.last_hit_t <= RECENT_HIT_WINDOW
				and Game.flat_dist(other.position, b.position) <= 30.0))
		if nearby_hit:
			for worker in dozers:
				if worker.order != "build":
					worker.cmd_build(b)
			return

var _next_recovery_check := 0.0

func _economic_floor() -> float:
	if not shadow_midgame or not _rebuild_fund:
		return 0.0
	# Der Neubau liefert seinen ersten Fahrer selbst. Während des Baus
	# genügen die Kosten eines Ersatzarbeiters.
	if _count_role("supply") > 0 and _count_role("supply",false) == 0:
		return Defs.units.shadow_dozer.cost
	return Defs.buildings.shadow_supply.cost + Defs.units.shadow_dozer.cost

# Das reichste Vorkommen liegt oft genau zwischen zwei marschierenden Armeen.
# Eine unabhängige Versorgung braucht Abstand zu den gegnerischen Startgebieten.
func _supply_clearance(depot) -> float:
	var nearest := INF
	for other in Game.players:
		if other.alive and Game.enemies(pid,other.id):
			nearest = minf(nearest,Game.flat_dist(depot.position,other.start))
	return nearest

func _safer_supply(a,b) -> bool:
	var da := _supply_clearance(a)
	var db := _supply_clearance(b)
	if da != db:
		return da > db
	return a.position.distance_squared_to(hq_pos) < b.position.distance_squared_to(hq_pos)

# Einen Arbeiter aus Reparaturen lösen, bevor die letzte Einnahmequelle ausfällt.
func _recover_supply(dozers: Array) -> bool:
	if not free_match or not shadow_midgame or not (_rebuild_fund or _multiple_fronts()):
		return false
	var sites := _mine_buildings().filter(func(b): return b.def.role == "supply")
	var p: Dictionary = Game.players[pid]
	var hit: bool = Game.time - float(p.get("logistics_hit_at",-99.0)) < RECENT_HIT_WINDOW
	if sites.size() > 1 or (sites.size() == 1 and sites[0].complete and (not hit or sites[0].hp > sites[0].max_hp*0.7)):
		return false
	var workers := dozers.filter(func(u): return u.carrier == null and u.garrison < 0)
	if workers.is_empty():
		return false
	if sites.size() == 1 and not sites[0].complete:
		var target = sites[0]
		if not workers.any(func(u): return u.order == "build" and u.build_target == target):
			workers.sort_custom(func(a,b): return a.position.distance_squared_to(target.position) < b.position.distance_squared_to(target.position))
			workers[0].cmd_build(target)
		return true
	var cost: Dictionary = Defs.buildings.shadow_supply
	if Game.time < _next_recovery_check or Game.afford_why(pid,cost) != "" or Game.missing_prereq(cost,pid) != "":
		return sites.is_empty()
	_next_recovery_check = Game.time + 5.0
	var threats := _spotted_units(true)
	var choices := Game.depots.filter(func(d):
		return d.kind == "supply" and d.supply >= Defs.units.shadow_harv.cargo and not Game.players.any(func(q):
			return q.alive and Game.enemies(pid,q.id) and Game.flat_dist(q.start,d.position) < 55.0))
	choices.sort_custom(_safer_supply)
	for depot in choices:
		if Game.buildings.any(func(b): return b.alive and b.def.role == "supply" and Game.flat_dist(b.position,depot.position) < 25.0):
			continue
		var cell = Game.suggest_supply_site("shadow_supply",pid,depot)
		if cell == null:
			continue
		var pos := Game.cell_center(cell)
		if hit and Game.flat_dist(pos,p.logistics_hit_pos) < 32.0:
			continue
		if threats.any(func(e): return Game.flat_dist(pos,e.position) < e.weapon.range+10.0):
			continue
		workers.sort_custom(func(a,b): return a.position.distance_squared_to(pos) < b.position.distance_squared_to(pos))
		for worker in workers:
			var route := Game.find_path(worker.position,pos)
			if route.is_empty() or Game.world_to_cell(route.back()) != cell:
				continue
			Game.pay(pid,cost)
			worker.cmd_build(Game.spawn_building("shadow_supply",pid,cell,false))
			if _log_economy:
				print("WIEDERAUFBAU t=",int(Game.time)," Ort=",cell)
			_next_recovery_check = Game.time + 20.0
			return true
	return sites.is_empty()

func _refuge_site(store,worker):
	# Auch hinter dem Lager suchen. Vorne können Wasser oder Rohstoffe
	# die gesamte Fläche für das größere Hauptgebäude blockieren.
	for radius in [15.0,20.0,25.0,29.0]:
		for i in 24:
			var angle := TAU*i/24.0
			var cell := Game.world_to_cell(store.position+Vector3(cos(angle),0,sin(angle))*radius)
			if Game.can_place("shadow_hq",cell,pid) != "":
				continue
			var path := Game.find_path(worker.position,Game.cell_center(cell))
			if not path.is_empty() and Game.world_to_cell(path.back()) == cell:
				return cell
	return null

func _construction() -> void:
	var dozers: Array = _mine_units().filter(func(u): return u.def["role"] == "dozer")
	# Der Arbeiter der entfernten Außenstelle bleibt vor Ort. Bei Verlust
	# der Zentrale kann er dort die Arbeiterproduktion wieder aufnehmen.
	if free_match and faction == "shadow" and _next_outpost_check == INF and not dozers.is_empty():
		for store in _mine_buildings():
			if store.def.id != "shadow_supply" or not store.complete or Game.flat_dist(store.position,hq_pos) < 70.0:
				continue
			var local := dozers.filter(func(u): return u.carrier == null and Game.flat_dist(u.position,store.position) < 24.0)
			if local.is_empty():
				continue
			var worker = local[0]
			if _count_role("hq") == 0:
				var cost: Dictionary = Defs.buildings.shadow_hq
				if Game.afford_why(pid,cost).is_empty() and Game.missing_prereq(cost,pid).is_empty():
					var cell = _refuge_site(store,worker)
					if cell != null:
						Game.pay(pid,cost)
						worker.cmd_build(Game.spawn_building("shadow_hq",pid,cell,false))
						if _log_economy:
							print("ERSATZZENTRALE t=",int(Game.time)," Ort=",cell)
				return
			if _first_building("hq") != null:
				if worker.order == "idle" and store.hp < store.max_hp:
					worker.cmd_build(store)
				dozers.erase(worker)
			break
	if dozers.size() < (1 if Game.difficulty == 0 else 2):
		var hq = _first_building("hq")
		var keep := 0.0 if dozers.is_empty() else _economic_floor()
		if hq != null and hq.queue.is_empty() and _credits() >= keep + Defs.units[Defs.dozer_of(faction)]["cost"]:
			hq.queue_unit(Defs.dozer_of(faction))
	if dozers.is_empty():
		return
	if _recover_supply(dozers):
		return
	var buildings := _mine_buildings()
	_repair_under_fire(buildings, dozers)
	# Unfertige oder beschädigte Gebäude betreuen
	for b in buildings:
		if not b.complete or b.hp < b.max_hp * 0.6:
			var busy = false
			for d in dozers:
				if d.order == "build" and d.build_target == b:
					busy = true
			if not busy:
				for d in dozers:
					if d.order != "build":
						d.cmd_build(b)
						break
	var idle: Array = dozers.filter(func(u): return u.order != "build")
	if idle.is_empty():
		return
	var role = _next_role()
	if _try_shadow_outpost(idle[0]):
		return
	if _try_field_build(idle[0], role):
		return
	if role == "":
		return
	var id: String = faction + "_" + role
	var d: Dictionary = Defs.buildings[id]
	if Game.missing_prereq(d, pid) != "":
		return
	if Game.afford_why(pid, d) != "":
		return
	if (role != "supply" or _count_role("supply",false) > 0) and _credits()-d.cost < _economic_floor():
		return
	var patrol_dock = _coastal_patrol_dock()
	if patrol_dock != null:
		var building_steel := float(d["res"].get("steel", 0.0))
		if building_steel > 0.0 and Game.players[pid]["res"]["steel"] - building_steel < _patrol_steel(patrol_dock):
			return
	var site = _find_site(id, role)
	if site == null:
		if role == "dock":
			dock_fail += 1
			if dock_fail >= 5:
				order_list.erase("dock")   # kein Platz am Wasser: Werft aus der Bauordnung nehmen
		return
	Game.pay(pid, d)
	var b = Game.spawn_building(id, pid, site, false)
	idle[0].cmd_build(b)

# Eine zweite Einnahmequelle außerhalb des Hauptlagers. Nur ein freies
# Vorkommen mit genügend Restbestand und tatsächlich erreichbarem Bauplatz.
var _next_outpost_check := 0.0
func _try_shadow_outpost(builder) -> bool:
	if not free_match or faction != "shadow" or not Game.faction_openings or first_bike_raid or shadow_midgame or Game.time < _next_outpost_check:
		return false
	var open_duel := _shadow_open_front()
	if (not open_duel and not _multiple_fronts()) or _credits() < 3500.0 or _count_role("supply") != 1:
		return false
	_next_outpost_check = Game.time + 12.0
	var store = _first_building("supply")
	var cost: Dictionary = Defs.buildings.shadow_supply
	if store == null or not Game.afford_why(pid,cost).is_empty() or Game.missing_prereq(cost,pid) != "":
		return false
	if open_duel:
		# Die Heimatversorgung auf offenem Gelände vor der ersten Welle
		# entlasten. Nur ein erreichbares Depot auf der eigenen Hälfte nutzen.
		if _base_alarm(Game.players[pid]):
			return false
		var cell = _shadow_expansion_site()
		if cell == null:
			return false
		var road := Game.find_path(builder.position,Game.cell_center(cell))
		if road.is_empty() or Game.world_to_cell(road.back()) != cell:
			return false
		_next_outpost_check = INF
		Game.pay(pid,cost)
		builder.cmd_build(Game.spawn_building("shadow_supply",pid,cell,false))
		return true
	var candidates := Game.depots.filter(func(d):
		return (d.kind == "supply" and d.supply >= 12*Defs.units.shadow_harv.cargo and Game.flat_dist(store.position,d.position) >= 55.0
			and not Game.players.any(func(p): return p.alive and Game.flat_dist(p.start,d.position) < 70.0)
			and not Game.buildings.any(func(b): return b.alive and b.def.role == "supply" and Game.flat_dist(b.position,d.position) < 25.0)))
	candidates.sort_custom(func(a,b): return a.supply > b.supply)
	for depot in candidates:
		var site = Game.suggest_supply_site("shadow_supply",pid,depot)
		if site == null:
			continue
		var route := Game.find_path(builder.position,Game.cell_center(site))
		if route.is_empty() or Game.world_to_cell(route.back()) != site:
			continue
		# Nur eine frühe Investition. Über Ersatz entscheidet die reguläre Ausbauplanung.
		_next_outpost_check = INF
		Game.pay(pid,cost)
		builder.cmd_build(Game.spawn_building("shadow_supply",pid,site,false))
		if _log_economy:
			print("AUSSENLAGER t=",int(Game.time)," Ort=",site," Vorrat=",depot.supply)
		return true
	return false

func _try_field_build(builder, next_role: String) -> bool:
	if not Game.faction_openings or next_role == "power" or Game.time < 175.0 or Game.time < _next_field_attempt:
		return false
	_next_field_attempt = Game.time + 12.0
	var role: String = FIELD_ROLES[faction]
	if _count_role(role) > 0:
		return false
	var supply = _first_building("supply")
	if supply == null:
		return false
	var id: String = faction + "_" + role
	var def: Dictionary = Defs.buildings[id]
	var player: Dictionary = Game.players[pid]
	if def["power"] < 0 and player["power_prod"] < player["power_use"] - def["power"]:
		return false
	var reserve := maxf(900.0,_economic_floor())
	if not next_role.is_empty():
		reserve = maxf(reserve, float(Defs.buildings[faction + "_" + next_role]["cost"]) * 0.65)
	if _credits() < float(def["cost"]) + reserve or not Game.afford_why(pid, def).is_empty() or not Game.missing_prereq(def, pid).is_empty():
		return false
	var nearby_army: Array = _army()
	if role == "relay" and nearby_army.filter(func(u): return u.max_shield > 0.0 and not u.flying).size() < 2:
		return false
	if role == "aid" and nearby_army.filter(func(u): return u.def["armor"] == "inf").size() < 6:
		return false
	if role == "reclaim" and nearby_army.filter(func(u): return u.is_vehicle and not u.flying).size() < 3:
		return false
	var cell = _field_site(id, supply, role == "relay" and Game.relay_route_placement)
	if cell == null:
		return false
	Game.pay(pid, def)
	var building = Game.spawn_building(id, pid, cell, false)
	builder.cmd_build(building)
	return true

func _field_site(id: String, supply, logistics_relay: bool):
	var size: int = Defs.buildings[id].size
	var forward := Vector3(-supply.position.x, 0, -supply.position.z).normalized()
	var route: Array[Vector3] = []
	if logistics_relay:
		route = _relay_route(supply)
		if not route.is_empty():
			forward = (route.back() - supply.position) * Vector3(1, 0, 1)
			forward = forward.normalized()
	var across := Vector3(-forward.z, 0, forward.x)
	var best = null
	var coverage := -1
	var distances := [12.0, 16.0, 20.0]
	var threats := _spotted_units(true) if logistics_relay else []
	var last_loss: Dictionary = Game.players[pid].get("relay_loss", {})
	var recent_loss := not last_loss.is_empty() and Game.time - float(last_loss.time) < 45.0
	if logistics_relay and (recent_loss or not threats.is_empty()):
		distances.append_array([-8.0, -12.0, -16.0])
	for distance in distances:
		for offset in [0.0, -6.0, 6.0, -11.0, 11.0]:
			var cell := Game.world_to_cell(supply.position + forward * distance + across * offset)
			if not Game.can_place(id, cell, pid).is_empty():
				continue
			var footprint := Game.footprint(cell, size + 2)
			if not footprint.all(func(c): return Game.is_free(c)):
				continue
			var center := Game.footprint_center(cell, size)
			if logistics_relay:
				if recent_loss and Game.flat_dist(center, last_loss.position) < 9.0:
					continue
				if threats.any(func(u): return Game.flat_dist(center, u.position) <= float(u.weapon.range) + size):
					continue
			if route.is_empty():
				return cell
			if route.any(func(point): return footprint.has(Game.world_to_cell(point))):
				continue
			var covered := route.filter(func(point): return Game.flat_dist(point, center) <= float(Defs.buildings[id].support_radius)).size()
			if covered > coverage:
				coverage = covered
				best = cell
	return best

func _relay_route(supply) -> Array[Vector3]:
	var route: Array[Vector3] = []
	for truck in _mine_units():
		if truck.def.id != "west_harv" or truck.order != "harvest" or not is_instance_valid(truck.h_depot) or truck.h_depot.supply <= 0.0:
			continue
		var home = truck.h_home if truck.can_unload_at(truck.h_home) else truck.nearest_supply_center()
		if home != supply:
			continue
		var start: Vector3 = supply._exit_point()
		var path := Game.find_path(start, truck.h_depot.position)
		if path.is_empty() or Game.flat_dist(path.back(), truck.h_depot.position) > 4.6:
			continue
		route.append(start)
		for point: Vector3 in path:
			var segments := maxi(1, ceili(Game.flat_dist(start, point)))
			for step in range(1, segments + 1):
				route.append(start.lerp(point, float(step) / segments))
			start = point
		break
	return route

## Im Duell auf einer größeren Karte sind die unbesetzten Startplätze
## mögliche Ausweichrouten, wenn beide Seiten dasselbe Zentrum ansteuern.
func _flank_supply(center, distance: float):
	if int(Game.map_spec.get("hand",{}).get("players",0)) <= Game.players.size():
		return null
	var clearance := _supply_clearance(center)
	if clearance > distance + 8.0:
		return null
	var alternatives := []
	for dp in Game.depots:
		if dp.kind != "supply" or dp.supply < Defs.units.red_harv.cargo or dp == center:
			continue
		var travel := Game.flat_dist(hq_pos,dp.position)
		var margin := _supply_clearance(dp)
		if travel > distance * 1.5 or margin < clearance + 32.0 or margin + 8.0 < travel:
			continue
		if _mine_buildings().any(func(b): return b.def.role=="supply" and Game.flat_dist(b.position,dp.position)<24.0):
			continue
		alternatives.append(dp)
	alternatives.sort_custom(_safer_supply)
	for dp in alternatives:
		var site = Game.suggest_supply_site("red_supply",pid,dp)
		if site == null:
			continue
		var path := Game.find_path(hq_pos,Game.cell_center(site))
		if not path.is_empty() and Game.world_to_cell(path.back()) == site:
			return site
	return null

func _find_site(id: String, role: String):
	var d: Dictionary = Defs.buildings[id]
	var center = hq_pos
	if shadow_midgame and role == "supply" and _count_role("supply") > 0:
		if expansion_site != null and Game.can_place(id, expansion_site, pid).is_empty():
			return expansion_site
		return null
	if role == "dock":
		var st: Vector3 = Game.players[pid]["start"]
		var bc: Vector2 = Game.terrain.bay_center(Vector2(st.x, st.z))
		var bay = Vector3(bc.x, 0, bc.y)
		for ring in range(5, 24):
			for k in 14:
				var a = rng.randf() * TAU
				var p = bay + Vector3(cos(a), 0, sin(a)) * (ring * 1.0)
				var c = Game.world_to_cell(p)
				if Game.can_place(id, c, pid) == "":
					return c
		return null
	if role == "supply":
		var best = null
		var bd = 1e9
		var first_supply := _count_role("supply") == 0
		for dp in Game.depots:
			if dp.supply <= 0 or dp.kind != "supply":
				continue
			var dd = Game.flat_dist(dp.position, hq_pos)
			if dd < bd and (free_match or not first_supply or dd < 45.0):
				# Zweites Zentrum: anderes Depot
				var taken = false
				for b in _mine_buildings():
					if b.def["role"] == "supply" and Game.flat_dist(b.position, dp.position) < 16.0:
						taken = true
				if not taken:
					bd = dd
					best = dp
		if best != null:
			if free_match and faction == "red" and not first_supply:
				var flank = _flank_supply(best,bd)
				if flank != null:
					return flank
			if free_match and first_supply:
				var site = Game.suggest_supply_site(id, pid, best)
				if site != null:
					var approach := Game.find_path(hq_pos, Game.cell_center(site))
					if not approach.is_empty() and Game.world_to_cell(approach.back()) == site:
						return site
			center = best.position.move_toward(hq_pos, minf(bd * 0.25, 10.0)) if free_match else best.position.lerp(hq_pos, 0.25)
	var toward = (Vector3.ZERO - hq_pos).normalized()
	for ring in range(4, 22):
		var r = ring * 2.2 if role != "supply" else 6.0 + ring * 1.2
		for k in 10:
			var a = rng.randf() * TAU
			var p = center + Vector3(cos(a), 0, sin(a)) * r
			if role == "defense":
				p = center + toward * (14.0 + ring * 1.5) + Vector3(cos(a), 0, sin(a)) * 6.0
			var c = Game.world_to_cell(p)
			if Game.can_place(id, c, pid) != "":
				continue
			# Freiraum für Wege lassen
			var ok = true
			for fc in Game.footprint(c, int(d["size"]) + 2):
				if not Game.is_free(fc):
					ok = false
					break
			if ok:
				return c
	return null

# ---------------------------------------------------------------- Produktion

func _coastal_patrol_dock():
	if not shore_duel:
		return null
	var dock = _first_building("dock")
	if dock != null and _fleet().size() + dock.queue.size() < COASTAL_PATROL_SIZE:
		return dock
	return null

func _patrol_unit(dock) -> String:
	if shadow_facing_west and dock.def.id == "shadow_dock":
		var subs: int = dock.queue.count("shadow_minisub")
		for ship in _fleet():
			if ship.def.id == "shadow_minisub":
				subs += 1
		if subs < 2:
			return "shadow_minisub"
	return dock.def.produces[0]

func _patrol_steel(dock) -> float:
	return float(Defs.units[_patrol_unit(dock)]["res"].get("steel", 0.0))

func _queue_opening_unit(b, naval_steel: float) -> bool:
	if not Game.faction_openings or not b.queue.is_empty():
		return false
	var id: String = b.def["id"]
	if Game.time >= 180.0 and id != "shadow_factory":
		return false
	var plan: Array = OPENING_TRAINING.get(id, [])
	if id == "west_factory" and west_facing_red:
		plan = WEST_ANTI_INFANTRY_OPENING
	var step: int = opening_training.get(id, 0)
	if step >= plan.size():
		return false
	var ud: Dictionary = Defs.units[plan[step]]
	var steel := float(ud["res"].get("steel", 0.0))
	if steel > 0.0 and Game.players[pid]["res"]["steel"] - steel < naval_steel:
		return false
	if not b.queue_unit(plan[step]).is_empty():
		return false
	opening_training[id] = step + 1
	return true

func _base_alarm(player: Dictionary) -> bool:
	return (Game.time - float(player.get("attacked_at", -99.0)) < 8.0
		and Game.flat_dist(player.attacked_pos, hq_pos) < 55.0)

# Bei akutem Mangel zuerst einen bezahlbaren Verteidiger bestellen. Bestehende
# Aufträge bleiben erhalten. Ohne Kaserne bringt eine Werftpause keinen Vorteil.
func _reinforce_base() -> bool:
	if not free_match or not _base_alarm(Game.players[pid]):
		return false
	var barracks = _first_building("barracks")
	if barracks == null:
		return false
	var defenders := 0
	for u in _army():
		if u.carrier == null and u.garrison < 0 and u.weapon != null and u.weapon.ground and Game.flat_dist(u.position, hq_pos) < 55.0:
			defenders += 1
			if defenders >= 3:
				return false
	if barracks.queue.is_empty():
		if _credits() - Defs.units[faction+"_inf"].cost < _economic_floor():
			return false
		return barracks.queue_unit(faction + "_inf").is_empty()
	return true

func _production() -> void:
	var narrow_front := shadow_facing_west and (shore_duel or float(Game.map_spec.get("causeway", 0.0)) > 0.0)
	var reinforce := _reinforce_base()
	var next = _next_role()
	var reserve = 0.0
	if next != "":
		reserve = float(Defs.buildings[faction + "_" + next]["cost"]) * 0.6
	# Erst aus einem echten Überschuss Geld für den Wiederaufbau zurücklegen.
	# Bauaufträge, Ersatzfahrer und die akute Basisabwehr dürfen es nutzen.
	if free_match and Game.faction_openings and faction == "shadow" and not first_bike_raid and (_rebuild_fund or _multiple_fronts()):
		if _credits() >= 9000.0:
			_rebuild_fund = true
		if _rebuild_fund:
			reserve = maxf(reserve,_economic_floor())
	var naval_steel := 0.0
	var patrol_dock = null if reinforce else _coastal_patrol_dock()
	if not reinforce and shore_duel and next == "dock":
		naval_steel = float(Defs.buildings[faction + "_dock"]["res"].get("steel", 0.0))
	elif patrol_dock != null:
		if patrol_dock.queue.size() < 2:
			patrol_dock.queue_unit(_patrol_unit(patrol_dock))
		if _fleet().size() + patrol_dock.queue.size() < COASTAL_PATROL_SIZE:
			naval_steel = _patrol_steel(patrol_dock)
	# Sonst verbrauchen Panzer jeden neuen Stahl, bevor das Zentrum
	# oder die erste Haubitze bezahlt werden kann.
	var crossing_steel := 0.0
	if _red_crossing() and not _base_alarm(Game.players[pid]):
		if next == "tech":
			crossing_steel = Defs.buildings.red_tech.res.steel
		elif (_first_building("tech") != null and _first_building("factory") != null
				and _credits() >= reserve + Defs.units.red_arty.cost
				and not _mine_units().any(func(u): return u.def.id == "red_arty")
				and not _mine_buildings().any(func(b): return b.queue.has("red_arty"))):
			crossing_steel = Defs.units.red_arty.res.steel
	var enemy_air = false
	for u in Game.units:
		if u.flying and Game.enemies(pid, u.owner_id) and (not Game.faction_openings or u.weapon != null):
			enemy_air = true
			break
	for b in _mine_buildings():
		if not b.complete or b.def["role"] == "supply" or (reinforce and b.def.role in ["dock","barracks"]):
			continue
		if _queue_opening_unit(b, naval_steel) or b.def["role"] == "hq":
			continue
		if b == patrol_dock:
			continue
		if b.def["produces"].is_empty() or b.queue.size() >= 2:
			continue
		var options: Array = []
		for uid in b.def["produces"]:
			var ud: Dictionary = Defs.units[uid]
			if Game.missing_prereq(ud, pid) != "":
				continue
			if (free_match or shore_duel or shadow_midgame or (Game.faction_openings and faction == "west")) and not Game.afford_why(pid, ud).is_empty():
				continue
			if (free_match or shadow_midgame or (Game.faction_openings and faction == "west")) and _credits() - float(ud["cost"]) < reserve:
				continue
			if crossing_steel > 0.0 and uid != "red_arty":
				var required := float(ud.get("res",{}).get("steel",0.0))
				if required > 0.0 and Game.players[pid].res.steel - required < crossing_steel:
					continue
			if shore_duel and not ud["naval"]:
				var steel := float(ud["res"].get("steel", 0.0))
				if steel > 0.0 and Game.players[pid]["res"]["steel"] - steel < naval_steel:
					continue
			if int(ud["transport"]) > 0:
				if not _wants_transport(b, ud):
					continue
				options.append([uid, 1.5])
				continue
			var wgt = 3.0
			if ud.get("medic",false):
				if not free_match or Game.time < 90.0:
					continue
				var medics := 0
				var rifles := 0
				for ally in _mine_units():
					if ally.def.get("medic",false):
						medics += 1
					elif ally.def.model in ["inf","inf_at"]:
						rifles += 1
				for camp in _mine_buildings():
					medics += camp.queue.count(uid)
				if rifles < (medics+1)*6:
					continue
				wgt = 2.0
			if ud["carrier"] and _credits() < 5000.0:
				continue   # der Träger frisst Wirtschaft: nur mit gut gefüllter Kasse
			if ud["naval"]:
				# Flotte begrenzen: teure Schiffe zählen doppelt, höchstens sechs Schiffe
				if _fleet().size() + b.queue.size() >= 6:
					continue
				wgt = 1.2 if ud["cost"] < 1000 else 0.8
			var w = ud["weapon"]
			if w == null:
				# Unbewaffnete Aufklaerer: hoechstens zwei
				var have = _mine_units().filter(func(u): return u.def["id"] == uid).size()
				if have >= 2:
					continue
				wgt = 0.4
			elif w["type"] == "demolition":
				wgt = 1.0
			if w != null and w["type"] == "flak":
				wgt = 3.0 if enemy_air else 0.6
			if w != null and w["type"] == "artillery":
				wgt = 1.2
			if ud["cost"] >= 1500:
				wgt = 1.5
			if ud["hero"]:
				# Held: sobald die Kasse es erlaubt, einer (Einmaligkeit prüft missing_prereq)
				if _credits() < 2200.0:
					continue
				wgt = 4.0
			if ud["raider"]:
				# Plänkler: eine Rotte genügt, sonst fehlt der Armee die Wucht
				if _mine_units().filter(func(u): return u.def["raider"]).size() >= 6:
					continue
				wgt = 2.0
			# Nach der Krad-Eröffnung auch Fahrzeuge für befestigte Ziele
			# einplanen. Voraussetzungen, Stahl und Rücklagen gelten weiterhin.
			if _shadow_duel() and not first_bike_raid:
				if uid == "shadow_at":
					wgt = 5.0
				elif uid == "shadow_bomb":
					wgt = 4.5
				elif uid == "shadow_arty":
					wgt = 3.0
			# An Meerengen und Dämmen können Raketenfahrzeuge aus der zweiten
			# Reihe schießen. Im offenen Gelände bleibt der bisherige Truppenmix.
			if narrow_front:
				if uid == "shadow_at" and not first_bike_raid:
					wgt = 7.0
				elif uid == "shadow_buggy":
					wgt = 5.0
				elif shore_duel and uid == "shadow_minisub":
					wgt = 3.0
				elif shore_duel and uid == "shadow_frigate":
					wgt = 5.0
			options.append([uid, wgt])
		if options.is_empty():
			continue
		var total = 0.0
		for o in options:
			total += o[1]
		var roll = rng.randf() * total
		var pick: String = options[0][0]
		for o in options:
			roll -= o[1]
			if roll <= 0.0:
				pick = o[0]
				break
		if _credits() - float(Defs.units[pick]["cost"]) >= reserve:
			b.queue_unit(pick)

## Bis zu sechs Schützen in das nächste Haus vor der eigenen Basis schicken. Angriffswellen holen sie wieder heraus.
func _garrison() -> void:
	if Game.mission != null or Game.time < 90.0 or Game.strongholds.is_empty():
		return
	var mine: Array = _mine_units()
	# raus, bevor das Haus einstürzt
	for u in mine:
		if u.garrison >= 0 and Strongholds.hp_frac(u.garrison) < 0.15:
			u.cmd_move(hq_pos, true)
	if mine.filter(func(u): return u.garrison >= 0 or u.order == "enter").size() >= 6:
		return
	var best := -1
	var bd := 110.0
	for i in Game.strongholds.size():
		var d: float = Game.flat_dist(Game.strongholds[i]["pos"], hq_pos)
		if d < bd and Strongholds.why_not(i, pid) == "" and Strongholds.hp_frac(i) >= Strongholds.AI_MIN:
			bd = d
			best = i
	if best < 0:
		return
	var sent := 0
	for u in mine:
		if sent < 2 and Strongholds.can_enter(u) and not u.def["hero"] and u.order == "idle" and u.target == null \
				and not attackers.has(u) and not raiders.has(u) and not event_squad.has(u) and not base_guards.has(u):
			u.cmd_garrison(best)
			sent += 1
	if sent > 0 and OS.get_cmdline_user_args().has("--verbose"):
		print("HAUS P%d schickt %d zu %d t=%d, drin %d" % [pid, sent, best, int(Game.time), Strongholds.inside(best).size()])

## Bis zu drei Schützen der Angriffswelle nehmen ein Gebäude ein, das gerade niemand verteidigt.
func _capture() -> void:
	if Game.mission != null or not Capture.knows(pid):
		return
	var men: Array = attackers.filter(func(u): return is_instance_valid(u) and u.alive and u.carrier == null and u.garrison < 0 and Capture.is_trooper(u) and not u.def["hero"])
	if men.size() < 2 or men.any(func(u): return u.order == "capture"):
		return
	var lead: Vector3 = men[0].position
	var best = null
	var bd := 45.0
	for b in Game.buildings:
		var d := Game.flat_dist(b.position, lead)
		if d >= bd or Capture.why_not(b, pid) != "" or b.hp < b.max_hp * 0.3 or not _undefended(b):
			continue
		bd = d
		best = b
	if best == null:
		return
	men.sort_custom(func(a, b): return a.position.distance_squared_to(best.position) < b.position.distance_squared_to(best.position))
	for u in men.slice(0, 3):
		u.cmd_capture(best)

func _undefended(b) -> bool:
	if Game.units_near(b.position, 18.0).any(func(u): return u.alive and u.weapon != null and Game.enemies(pid, u.owner_id)):
		return false
	return not Game.buildings.any(func(o): return o.alive and o.complete and o.weapon != null and Game.enemies(pid, o.owner_id) and o.powered() \
		and Game.flat_dist(o.position, b.position) < float(o.weapon["range"]))

## Upgrades mit überschüssigem Geld, immer nur eines zugleich. Nicht in der Kampagne: dort ist die Stärke abgestimmt.
func _research() -> void:
	if Game.mission != null or Game.time < 300.0 or OS.get_cmdline_user_args().has("--noupgrades"):
		return
	for b in _mine_buildings():
		if b.research != "":
			return
	# Zuerst, was den meisten eigenen Einheiten oder Gebäuden nützt; etwas Zufall gegen den immer gleichen Ablauf
	var best_site = null
	var best_id := ""
	var best := 0.0
	for b in _mine_buildings():
		for id in Upgrades.options(b.def):
			var up: Dictionary = Upgrades.LIST[id]
			if _credits() < float(up["cost"]) + maxf(1200.0,_economic_floor()) or b.can_research(id) != "":
				continue
			var hits := _mine_units().filter(func(u): return u.def["role"] == "combat" and Upgrades.affects(up, u)).size()
			hits += _mine_buildings().filter(func(o): return Upgrades.affects_building(up, o)).size() / (4 if up.get("buildings", []).has("all") else 1)
			if up.has("capture"):
				hits = int(_army().filter(func(u): return Capture.is_trooper(u)).size() / 3)
			if hits == 0:
				continue
			var score := (hits + 2.0) / float(up["cost"]) * rng.randf_range(0.7, 1.3)
			if score > best:
				best = score
				best_site = b
				best_id = id
	if best_site != null:
		best_site.start_research(best_id)

# ---------------------------------------------------------------- Militär

func _army() -> Array:
	return _mine_units().filter(func(u): return u.def["role"] == "combat" and not u.naval and int(u.def["transport"]) == 0 and (not Game.faction_openings or u.def["id"] != "west_drone"))

func _fleet() -> Array:
	return _mine_units().filter(func(u): return u.naval and u.def["role"] == "combat" and int(u.def["transport"]) == 0)

# Im Mehrfrontengefecht die Kosten des lebenden Bestands vergleichen.
# Ein Arbeiter soll nicht so schwer wie eine ganze Produktionsstätte wiegen.
func _force_value(other: int) -> float:
	var value := 0.0
	var producing := false
	for b in Game.buildings:
		if b.alive and b.owner_id == other:
			value += float(b.def.cost)
			if b.complete and b.def.role in ["factory","barracks"]:
				producing = true
	for u in Game.units:
		if u.alive and u.owner_id == other:
			value += float(u.def.cost)
	# Verfügbares Geld zählt nur, wenn es in Verstärkung umgesetzt werden kann.
	# Ein gehorteter Vorrat darf die aktive Armee nicht überwiegen.
	if producing:
		value += minf(value*0.35,Game.players[other].credits)
	return value

func _repick_target() -> void:
	var compare_value := free_match and _multiple_fronts()
	var best = -1
	var bs = -1.0
	for q in Game.players:
		if q["alive"] and Game.enemies(pid, q["id"]):
			var strength := _force_value(q.id) if compare_value else float(Game.player_strength(q.id))
			var spread := 0.1 if compare_value else 0.3
			var s := strength * float(rng.randf_range(1.0-spread, 1.0+spread))
			if s > bs:
				bs = s
				best = q["id"]
	target_pid = best

func _target_player() -> int:
	if target_pid < 0 or not Game.players[target_pid]["alive"]:
		_repick_target()
	return target_pid

func _enemy_target():
	var best = null
	var bd = 1e9
	var tp = _target_player()
	for b in Game.buildings:
		if b.alive and Game.enemies(pid, b.owner_id) and (tp < 0 or b.owner_id == tp):
			var d = Game.flat_dist(b.position, hq_pos)
			if d < bd:
				bd = d
				best = b
	if best == null:
		for u in Game.units:
			if u.alive and Game.enemies(pid, u.owner_id):
				var d = Game.flat_dist(u.position, hq_pos)
				if d < bd:
					bd = d
					best = u
	return best

func _release_interceptors(keep: Array) -> void:
	for u in _red_interceptors:
		if is_instance_valid(u) and u.alive and u.order=="guard" and not keep.has(u):
			u.cmd_stop()
	_red_interceptors = _red_interceptors.filter(func(u): return keep.has(u))

func _red_raid_contact(threatened: Vector3):
	for enemy in _spotted_units(true):
		if not enemy.def.raider and enemy.def.id != "shadow_tech":
			continue
		var victim = enemy.target
		if (is_instance_valid(victim) and victim.alive and victim.owner_id == pid
				and victim.def.role in ["harvester","supply"] and Game.flat_dist(victim.position,threatened) <= 24.0
				and Game.flat_dist(enemy.position,victim.position) <= enemy.weapon.range + victim.radius + 3.0):
			return enemy
	return null

func _defend_logistics(army: Array, player: Dictionary) -> void:
	if not Game.faction_openings or Game.time - float(player.get("logistics_hit_at", -99.0)) > RECENT_HIT_WINDOW:
		if not _red_interceptors.is_empty():
			_release_interceptors([])
		logistics_guards.clear()
		return
	logistics_guards = logistics_guards.filter(func(u): return is_instance_valid(u) and u.alive)
	if Game.time < _logistics_response_at:
		return
	_logistics_response_at = Game.time + 3.0
	var threatened: Vector3 = player["logistics_hit_pos"]
	if shadow_midgame:
		var contacts := Game.units_near(threatened, 32.0).filter(func(u): return Game.enemies(pid, u.owner_id) and u.weapon != null)
		if not contacts.is_empty():
			var responders := army.filter(func(u):
				return (u.weapon != null and not raiders.has(u) and not u.def["hero"]
					and Game.flat_dist(u.position, threatened) < LOGISTICS_RESPONSE_RADIUS and contacts.any(func(t): return u.can_target(t))))
			responders.sort_custom(func(a, b): return a.position.distance_squared_to(threatened) < b.position.distance_squared_to(threatened))
			logistics_guards = responders.slice(0, mini(6, contacts.size() + 2))
			for guard in logistics_guards:
				attackers.erase(guard)
				event_squad.erase(guard)
				if not contacts.has(guard.target):
					for contact in contacts:
						if guard.can_target(contact):
							guard.cmd_attack(contact)
							break
			return
	# Die Eskorte kommt aus der Reserve. Gebundene Trupps behalten ihre Ziele.
	var raid = _red_raid_contact(threatened) if free_match and faction=="red" else null
	if raid != null:
		for guard in loading_guards:
			if (is_instance_valid(guard) and guard.alive and guard.order=="guard"
					and (not is_instance_valid(guard.target) or guard.target.def.role=="harvester")
					and guard._in_fire_range(raid)
					and Game.flat_dist(guard.guard_pos,raid.position) <= guard._scan_range()+raid.radius):
				guard.target = raid
	var candidates := army.filter(func(u):
		return (u.weapon != null and u.weapon["ground"] and not u.flying and not u.def["hero"]
			and not loading_guards.has(u) and (raid == null or (u.garrison < 0 and u.carrier == null and not u.pinned and u.weapon.min_range == 0))
			and not attackers.has(u) and not raiders.has(u) and not event_squad.has(u)
			and (u.target == null or logistics_guards.has(u)) and Game.flat_dist(u.position, threatened) < 58.0))
	candidates.sort_custom(func(a, b):
		if raid != null:
			# Entscheidend ist die Zeit bis zum ersten Schuss, nicht bis zum Lkw.
			var fire_a := maxf(0.0,Game.flat_dist(a.position,raid.position)-a.weapon.range-raid.radius) / maxf(1.0,a.def.speed)
			var fire_b := maxf(0.0,Game.flat_dist(b.position,raid.position)-b.weapon.range-raid.radius) / maxf(1.0,b.def.speed)
			if fire_a != fire_b:
				return fire_a < fire_b
			if (a.def.id=="red_at") != (b.def.id=="red_at"):
				return a.def.id=="red_at"
		var a_eta := Game.flat_dist(a.position, threatened) / maxf(1.0, float(a.def["speed"]))
		var b_eta := Game.flat_dist(b.position, threatened) / maxf(1.0, float(b.def["speed"]))
		return a_eta < b_eta)
	logistics_guards = candidates.slice(0, 3)
	if not _red_interceptors.is_empty():
		_release_interceptors(logistics_guards)
	for guard in logistics_guards:
		if raid != null and guard.target == null and guard._in_fire_range(raid):
			guard.cmd_guard(guard.position)
			if not _red_interceptors.has(guard):
				_red_interceptors.append(guard)
			guard.target = raid
			continue
		if (guard.target == null and Game.flat_dist(guard.position, threatened) > 5.0
				and (guard.order == "idle" or Game.flat_dist(guard.dest, threatened) > 8.0)):
			guard.cmd_move(threatened, true)

## Sichtmeldungen eigener Einheiten und Gebäude, einschließlich der normalen Tarnprüfung.
func _spotted_units(ground_threats_only := false) -> Array:
	var spotted: Array = []
	# Position und Sichtweite nur einmal pro Beobachter auslesen.
	var observers := PackedVector3Array()
	var ranges := PackedFloat64Array()
	for observer in _mine_units() + _mine_buildings():
		observers.append(observer.position)
		ranges.append(observer.def.sight * Game.sight_mult)
	for enemy in Game.units:
		if not enemy.alive or not Game.enemies(pid, enemy.owner_id) or enemy.has_meta("truce"):
			continue
		if ground_threats_only and (enemy.weapon == null or not enemy.weapon.ground):
			continue
		var pos: Vector3 = enemy.position
		for i in observers.size():
			var origin := observers[i]
			var reach := ranges[i]
			if absf(origin.x-pos.x) > reach + 0.001 or absf(origin.z-pos.z) > reach + 0.001:
				continue
			if Game.flat_dist(origin, pos) <= reach and enemy.detectable_from(origin):
				spotted.append(enemy)
				break
	return spotted

func _attack_spotted_unit(unit, contacts: Array, scout_depots := true) -> void:
	var best = null
	var nearest := INF
	for enemy in contacts:
		if not unit.can_target(enemy):
			continue
		var distance := Game.flat_dist(unit.position, enemy.position)
		if enemy.naval and not unit.flying and distance > unit.weapon["range"] + enemy.radius:
			continue
		if distance < nearest:
			nearest = distance
			best = enemy
	if best != null:
		unit.cmd_attack(best)
	elif scout_depots and unit.order == "idle" and not Game.depots.is_empty():
		# Ohne Sichtkontakt suchen die Angreifer an unterschiedlichen Rohstoffvorkommen weiter.
		unit.cmd_move(Game.depots[_next_scout_depot % Game.depots.size()].position, true)
		_next_scout_depot += 1

## Nahe Trupps können einen gesichteten Angreifer abfangen, der gerade Werft, Produktion oder Schildrelais trifft.
func _cover_production(army: Array) -> void:
	var sites := _mine_buildings().filter(func(b):
		return b.complete and Game.time - b.last_hit_t <= 5.0 and (not b.def.produces.is_empty() or b.def.role == "relay"))
	if sites.is_empty():
		return
	var contacts := _spotted_units(true).filter(func(enemy):
		return (is_instance_valid(enemy.target) and sites.has(enemy.target)
			and Game.flat_dist(enemy.position, enemy.target.position) <= enemy.weapon.range + enemy.target.radius + 2.0))
	if contacts.is_empty():
		return
	var available := army.filter(func(u):
		return u.weapon != null and u.garrison < 0 and not u.def.hero and not raiders.has(u) and not contacts.has(u.target))
	var assigned := 0
	for enemy in contacts:
		var fighting := army.filter(func(u): return u.target == enemy).size()
		if fighting >= 2:
			continue
		var nearby := available.filter(func(u):
			return u.can_target(enemy) and Game.flat_dist(u.position, enemy.position) < u.weapon.range + 3.0 * u.def.speed)
		nearby.sort_custom(func(a, b):
			return Game.flat_dist(a.position, enemy.position) / a.def.speed < Game.flat_dist(b.position, enemy.position) / b.def.speed)
		for guard in nearby.slice(0, mini(2 - fighting, 4 - assigned)):
			guard.cmd_attack(enemy)
			event_squad.erase(guard)
			if not logistics_guards.has(guard):
				logistics_guards.append(guard)
			available.erase(guard)
			assigned += 1
		if assigned >= 4:
			break

# Alarmierte Einheiten dürfen im selben Denkzyklus weder für eine Welle noch
# für ein Kartenziel abgezogen werden. Der Rest der Armee bleibt verfügbar.
func _defend_base(army: Array, player: Dictionary) -> bool:
	if not _base_alarm(player):
		base_guards.clear()
		return false
	var alarm: Vector3 = player.attacked_pos
	var pressure := 0
	if Game.faction_openings and faction == "shadow" and not first_bike_raid and (shadow_facing_west or _multiple_fronts()):
		for enemy in _spotted_units(true):
			if shadow_facing_west and enemy.naval:
				continue
			if Game.flat_dist(enemy.position, alarm) <= 42.0:
				pressure += 1
	var siege := pressure >= 4
	var available := army.filter(func(u):
		return (u.weapon != null and u.garrison < 0 and u.carrier == null
			and (base_guards.has(u) or (u.order == "idle" and not attackers.has(u))
				or (siege and (u.order == "guard" or attackers.has(u))))
			and not raiders.has(u) and not logistics_guards.has(u) and not loading_guards.has(u)
			and not event_squad.has(u) and Game.flat_dist(u.position, alarm) < 70.0))
	available.sort_custom(func(a,b):
		return Game.flat_dist(a.position,alarm) / maxf(a.def.speed,0.1) < Game.flat_dist(b.position,alarm) / maxf(b.def.speed,0.1))
	base_guards = available.slice(0, mini(pressure + 2, 16) if siege else 3)
	for u in base_guards:
		if siege:
			attackers.erase(u)
		if not is_instance_valid(u.target) and (u.order in ["idle","guard"] or Game.flat_dist(u.dest,alarm) > 8.0):
			u.cmd_move(alarm, true)
	return siege

func _multiple_fronts() -> bool:
	var rivals := 0
	for player in Game.players:
		if player.alive and Game.enemies(pid,player.id):
			rivals += 1
	return rivals > 1

func _shadow_post(u, center: Vector3) -> Vector3:
	# Stabile, versetzte Sammelpunkte statt eines Pulks an der Werkstatt.
	var id := Game.nid(u)
	var angle := id*2.39996323
	var radius := 16.0 + (id%4)*4.0
	var point := center + Vector3(cos(angle),0,sin(angle))*radius
	var cell := Game.nearest_free(Game.world_to_cell(point))
	if Game.is_free(cell) and Game.line_clear(Game.world_to_cell(u.position),cell):
		return Game.cell_center(cell)
	return u.position

func _shadow_reserve(size: int, minimum: int) -> int:
	# Große Wellen brauchen auch nach dem Ausrücken eine Heimatreserve.
	var keep := ceili(size*0.5) if _multiple_fronts() else clampi(ceili(size*0.2),3,12)
	return mini(maxi(0,size-minimum),keep)

## Bei einem zweiten Küstenlager die Wache aufteilen. Gibt die Zahl
## der noch für das erste Lager benötigten Verteidiger zurück.
func _shadow_supply_guards(home: Array, guards: Array, supply, need: int) -> int:
	var reserve := _shadow_reserve(home.size(),need)
	if shadow_facing_west and shore_duel:
		for outer in _mine_buildings():
			if outer == supply or not outer.complete or outer.def.role != "supply" or outer.def.faction != faction:
				continue
			var available := mini(guards.size(),maxi(0,home.size()-need))
			reserve = mini(available,ceili(home.size()/4.0))
			guards.sort_custom(func(a,b): return a.position.distance_squared_to(outer.position) < b.position.distance_squared_to(outer.position))
			var sent := guards.slice(0,reserve/2)
			for guard in sent:
				home.erase(guard)
				guards.erase(guard)
				guard.cmd_guard(outer.position.lerp(supply.position,0.15))
			reserve -= sent.size()
			break
	guards.sort_custom(func(a,b): return a.position.distance_squared_to(supply.position) < b.position.distance_squared_to(supply.position))
	return reserve

func _shadow_open_front() -> bool:
	return shadow_facing_west and float(Game.map_spec.get("causeway",0.0)) <= 0.0

func _shadow_duel() -> bool:
	# Im Küstenduell konkurriert der zusätzliche Ausbau mit der frühen Werft.
	return free_match and faction == "shadow" and Game.faction_openings and Game.players.size() == 2 and not shore_duel

## Eine schnelle Vorhut bindet die gegnerische Versorgung. Langsame Einheiten
## und Artillerie bleiben für den Gegenstoß zusammen, bis die erste Gefahr vorbei ist.
func _shadow_vanguard(available: Array, minimum: int) -> Array:
	# An einer Engstelle kann der Westbund die schnelle Vorhut einzeln
	# abfangen. Große Verbände rücken dort mit der Feuerunterstützung
	# aus. Die Lagerwache ist bereits abgezogen.
	if _shadow_open_front() or (shadow_facing_west and available.size() >= 6 * minimum):
		return []
	if available.size() < 3 * minimum:
		return []
	var mobile := available.filter(func(u):
		return u.def.speed >= 9.0 and u.weapon != null and u.weapon.ground and not u.def.hero and u.hp >= u.max_hp * 0.65)
	if mobile.size() < minimum:
		return []
	return mobile.slice(0,clampi(ceili(available.size()*0.22),minimum,20))

func _shadow_objective(nearest):
	if not nearest.is_building:
		return nearest
	var best = nearest
	var limit := Game.flat_dist(hq_pos,nearest.position) + 45.0
	for b in Game.buildings:
		if not b.alive or not b.complete or b.owner_id != nearest.owner_id or b.def.role != "supply":
			continue
		var distance := Game.flat_dist(hq_pos,b.position)
		if distance < limit:
			best = b
			limit = distance
	return best

func _military() -> void:
	var p: Dictionary = Game.players[pid]
	var army = _army()
	# Nach dem Verlust beider Basen kann eine neue Angriffswelle nicht mehr
	# auf Verstärkung warten. Sichtmeldungen erreichen auch marschierende Trupps.
	if free_match and not army.is_empty() and not Game.buildings.any(func(b): return b.alive and (b.owner_id == pid or Game.enemies(pid, b.owner_id))):
		base_guards.clear()
		var contacts := _spotted_units()
		for u in army:
			if u.weapon != null and u.garrison < 0 and not is_instance_valid(u.target):
				_attack_spotted_unit(u, contacts)
		return
	attackers = attackers.filter(func(u): return is_instance_valid(u) and u.alive)
	_defend_logistics(army, p)
	if free_match and Game.faction_openings and faction == "west":
		_cover_production(army)
	# Verteidigung
	var siege := false
	if free_match:
		siege = _defend_base(army, p)
		army = army.filter(func(u): return not base_guards.has(u) and u.garrison < 0 and u.carrier == null)
	elif Game.time - float(p.get("attacked_at", -99.0)) < 8.0:
		var ap: Vector3 = p["attacked_pos"]
		if Game.flat_dist(ap, hq_pos) < 55.0:
			for u in army:
				if not attackers.has(u) and not raiders.has(u) and not logistics_guards.has(u) and u.order == "idle" and Game.flat_dist(u.position, ap) < 70.0:
					u.cmd_move(ap, true)
	# Gefechtsereignis (scripts/skirmish_events.gd): ein Trupp von bis zu sechs Einheiten sichert den Ort
	var marks: Array = Game.get_meta("event_marks", []) if Game.has_meta("event_marks") else []
	var west_claim := false
	if Game.coastal_control != null:
		marks = [Game.coastal_control.target_for(pid)["rally"]]
	elif marks.is_empty() and Game.faction_openings and faction == "red" and Game.time < 180.0 and opening_rally != null:
		marks = [opening_rally]
	elif marks.is_empty() and Game.faction_openings and west_facing_red and Game.time < 230.0 and opening_rally != null:
		west_claim = army.filter(func(u): return u.max_shield > 0.0 and not u.flying).size() >= 2
		if west_claim:
			marks = [opening_rally]
	event_squad = event_squad.filter(func(u): return is_instance_valid(u) and u.alive)
	if marks.is_empty():
		event_squad.clear()
	else:
		var ep: Vector3 = marks[0]
		if event_squad.size() < 6:
			var free: Array = army.filter(func(u):
				return (not attackers.has(u) and not raiders.has(u) and not logistics_guards.has(u) and not loading_guards.has(u)
					and not event_squad.has(u) and not u.def["hero"] and (Game.coastal_control == null or not u.flying)
					and not (first_bike_raid and u.def["bike"])))
			free.sort_custom(func(a, b):
				if west_claim and (a.max_shield > 0.0) != (b.max_shield > 0.0):
					return a.max_shield > 0.0
				return Game.flat_dist(a.position, ep) < Game.flat_dist(b.position, ep))
			for u in free.slice(0, 6 - event_squad.size()):
				event_squad.append(u)
		for u in event_squad:
			if Game.flat_dist(u.position, ep) > 5.0 and (u.order == "idle" or Game.flat_dist(u.dest, ep) > 6.0):
				u.cmd_move(ep + Vector3(Game.rng.randf_range(-2.5, 2.5), 0, Game.rng.randf_range(-2.5, 2.5)), true)
	# Angriffswelle
	var home: Array = army.filter(func(u): return not attackers.has(u) and not raiders.has(u) and not event_squad.has(u) and not logistics_guards.has(u) and not loading_guards.has(u))
	var need: int = [5, 7, 9][Game.difficulty] + min(wave * 2, 14)
	# Bereits beim Sammeln vor der ersten Welle die Produktionsausgänge räumen.
	# Wachposten bleiben für den späteren Marsch in der Heimatgruppe.
	if (free_match and Game.faction_openings and faction == "shadow" and not first_bike_raid
			and wave == 0 and Game.time < next_attack and home.size() >= 12
			and not _base_alarm(p) and (_multiple_fronts() or (_shadow_open_front() and not shore_duel))):
		var depot = _first_building("supply")
		if depot != null:
			var center: Vector3 = depot.position.lerp(hq_pos,0.5)
			for u in home:
				if u.order == "idle" and u.target == null and not u.flying and not u.def.raider and u.weapon != null:
					var post := _shadow_post(u,center)
					if post != u.position:
						u.cmd_guard(post)
	# Eine zweite Welle darf die letzten Verteidiger nicht aus einer
	# unterbesetzten Basis ziehen, solange die Versorgung noch anläuft.
	var rebuilding := shadow_midgame and _rebuild_fund and wave > 0 and (
		_base_alarm(p) or Game.time - float(p.get("logistics_hit_at",-99.0)) < RECENT_HIT_WINDOW
		or _count_role("supply",false) == 0 or (_credits() < 3500.0 and home.size() < 3*need))
	# Ein einzelner Störangriff darf den Gegenstoß nicht dauerhaft verhindern.
	var holding := Game.time < _counter_deadline and (_base_alarm(p) or Game.time - float(p.get("logistics_hit_at",-99.0)) < 8.0)
	if not siege and not rebuilding and not holding and Game.time >= next_attack and home.size() >= need:
		_repick_target()
		var t = _enemy_target()
		if t != null:
			# Bei mehreren Gegnern nicht die ganze Armee gleichzeitig auf
			# dasselbe Ziel schicken. Nahe Einheiten bleiben als Reserve.
			if free_match and _multiple_fronts() and not shadow_midgame:
				var leave := mini(home.size()-need,ceili(home.size()*0.5))
				home.sort_custom(func(a,b): return a.position.distance_squared_to(hq_pos) > b.position.distance_squared_to(hq_pos))
				home.resize(home.size()-leave)
			if shadow_midgame:
				# Zwei gesunde Kräder bleiben für ungeschützten Nachschub verfügbar.
				var bikes := home.filter(func(u): return u.def["bike"] and u.hp > u.max_hp * 0.85)
				if bikes.size() >= 2 and home.size() >= need + 2 and _raid_target(bikes[0].position) != null:
					for bike in bikes.slice(0, 2):
						home.erase(bike)
				var supply = _first_building("supply")
				if supply != null:
					var guards := home.filter(func(u): return not u.flying and not u.def["bike"] and u.weapon != null and u.weapon["ground"])
					var reserve := _shadow_supply_guards(home,guards,supply,need)
					for i in mini(reserve, guards.size()):
						var guard = guards[i]
						home.erase(guard)
						if guard.order == "idle":
							var post: Vector3 = supply.position.lerp(hq_pos, 0.3)
							if reserve > 3:
								post = _shadow_post(guard, supply.position.lerp(hq_pos,0.5))
							guard.cmd_guard(post)
			var split := false
			if shadow_midgame and _shadow_duel():
				t = _shadow_objective(t)
				if wave == 0:
					var vanguard := _shadow_vanguard(home,need)
					if not vanguard.is_empty():
						home = vanguard
						split = true
			wave += 1
			if _log_economy:
				print("WELLE t=",int(Game.time)," ",faction," auf P",t.owner_id," Stärke=",home.size())
			next_attack = Game.time + [150.0, 110.0, 80.0][Game.difficulty]
			if split:
				next_attack = Game.time + 60.0
				_counter_deadline = next_attack + 25.0
			for u in home:
				attackers.append(u)
				u.cmd_move(t.position, true)
	# Angreifer, die nichts mehr zu tun haben, zum nächsten Ziel schicken
	var tp2 = _target_player()
	var contacts = null
	for u in attackers:
		if u.order == "idle" and u.target == null:
			var best = null
			var bd = 1e9
			for b in Game.buildings:
				if b.alive and Game.enemies(pid, b.owner_id) and (tp2 < 0 or b.owner_id == tp2):
					var d = Game.flat_dist(b.position, u.position)
					if d < bd:
						bd = d
						best = b
			if best == null:
				for b in Game.buildings:
					if b.alive and Game.enemies(pid, b.owner_id):
						var d2 = Game.flat_dist(b.position, u.position)
						if d2 < bd:
							bd = d2
							best = b
			if best != null:
				u.cmd_move(best.position, true)
			elif shadow_midgame or (free_match and u.weapon != null and u.garrison < 0):
				if contacts == null:
					contacts = _spotted_units()
					# Nach dem Angriff unbewachte Nachzügler verfolgen. Bei sichtbaren
					# Kampftruppen gilt die Gefechtsplanung der jeweiligen Fraktion.
					if not shadow_midgame and contacts.any(func(t): return t.weapon != null):
						contacts.clear()
				_attack_spotted_unit(u, contacts, shadow_midgame)
	# Sammelpunkt vor der Basis
	for u in home:
		if u.order == "idle" and Game.flat_dist(u.position, hq_pos) > 50.0 and u.target == null:
			u.cmd_move(hq_pos + (Vector3.ZERO - hq_pos).normalized() * 22.0, true)

## Plänkler (Kradräuber, Sandviper): ziehen in kleinen Rotten los und jagen Nachschub-Lkw und Bautrupps
## abseits der gegnerischen Abwehr. Angeschlagene kehren zur Reparatur heim, ohne Beute schließen sie sich der Armee an.
func _raids() -> void:
	raiders = raiders.filter(func(u): return is_instance_valid(u) and u.alive)
	returning_bikes = returning_bikes.filter(func(u): return is_instance_valid(u) and u.alive)
	for u in raiders.duplicate():
		if Game.faction_openings and u.def["bike"]:
			if returning_bikes.has(u):
				if Game.flat_dist(u.position, hq_pos) < 30.0:
					returning_bikes.erase(u)
					raiders.erase(u)
				elif u.order == "idle":
					u.cmd_move(hq_pos)
			elif u.order != "attack" or u.hp < u.max_hp * 0.75 or not is_instance_valid(u.target) or not u.target.alive:
				# Ein Überfall hat ein Ziel. Nach Kontakt nicht den nächsten Gegner bis in die Basis jagen.
				returning_bikes.append(u)
				u.cmd_move(hq_pos)
			continue
		if u.hp < u.max_hp * 0.35:
			raiders.erase(u)
			u.cmd_move(hq_pos + (Vector3.ZERO - hq_pos).normalized() * 16.0)
		elif u.order == "idle" and u.target == null:
			var nxt = _raid_target(u.position)
			if nxt != null:
				u.cmd_attack(nxt)
			else:
				raiders.erase(u)
	if Game.time < next_raid:
		return
	var ready: Array = _army().filter(func(u):
		var fit := 0.85 if Game.faction_openings and u.def["bike"] else 0.7
		return (u.def["raider"] and u.hp > u.max_hp * fit and not raiders.has(u)
			and not attackers.has(u) and not logistics_guards.has(u) and not event_squad.has(u) and not base_guards.has(u)))
	if ready.size() < 2:
		return
	var center := Vector3.ZERO
	for u in ready:
		center += u.position / float(ready.size())
	var t = _raid_target(center)
	if t == null:
		return
	next_raid = Game.time + [110.0, 80.0, 55.0][Game.difficulty]
	var raid_size := 2 if Game.faction_openings and faction == "shadow" and Game.time < 180.0 else 5
	if first_bike_raid:
		raid_size = 2
		first_bike_raid = false
	for u in ready.slice(0, raid_size):
		raiders.append(u)
		u.cmd_attack(t)
	if OS.get_cmdline_user_args().has("--verbose"):
		print("KI %d: Beutezug mit %d Plaenklern auf %s (Spieler %d) bei %.0f s" % [pid, mini(ready.size(), raid_size), t.def["id"], t.owner_id, Game.time])

## Beute für Plänkler: gegnerische Nachschubfahrzeuge und Bautrupps am Boden, nah und möglichst fern von Abwehrstellungen.
func _raid_target(from: Vector3):
	var best = null
	var bs := 1e9
	for u in Game.units:
		if not u.alive or u.flying or u.naval or not Game.enemies(pid, u.owner_id):
			continue
		if u.def["role"] != "harvester" and u.def["role"] != "dozer":
			continue
		var s: float = Game.flat_dist(u.position, from)
		var protected_target := false
		for b in Game.buildings:
			if not b.alive or b.weapon == null or not Game.enemies(pid, b.owner_id):
				continue
			var distance := Game.flat_dist(b.position, u.position)
			if shadow_midgame and b.weapon["ground"] and distance <= b.weapon["range"] + b.radius:
				protected_target = true
				break
			if distance < 26.0:
				s += 120.0
		if protected_target:
			continue
		if s < bs:
			bs = s
			best = u
	return best

## Transporter baut die KI nur im freien Gefecht, höchstens zwei zugleich, und nur wenn genug Fußtruppen da sind.
func _wants_transport(b, ud: Dictionary) -> bool:
	if not free_match or Game.coastal_control != null or Game.time < [420.0, 300.0, 240.0][Game.difficulty] or _credits() < 1200.0:
		return false
	var mine := _mine_units()
	if mine.filter(func(u): return int(u.def["transport"]) > 0).size() + b.queue.size() >= 2:
		return false
	if mine.any(func(u): return u.def["id"] == ud["id"]):
		return false
	return _spare_infantry().size() >= 4

func _spare_infantry() -> Array:
	return _army().filter(func(u):
		return (Transport.can_ride(u) and not u.def["hero"] and u.weapon != null and u.garrison < 0 and u.order == "idle" and u.target == null
			and not attackers.has(u) and not raiders.has(u) and not event_squad.has(u) and not logistics_guards.has(u) and not loading_guards.has(u) and not base_guards.has(u)))

## Transporter holen freie Fußtruppen ab und setzen sie neben einem schwach verteidigten Gebäude des Gegners ab.
## Es gibt keinen eigenen Merker dafür: Befehl und Besetzung des Fahrzeugs sagen, was als Nächstes dran ist.
func _transports() -> void:
	for t in _mine_units():
		if int(t.def["transport"]) == 0 or not free_match:
			continue
		var waiting := Transport.boarding(t)
		if not t.passengers.is_empty() and t.hp < t.max_hp * 0.4 and t.order != "unload" and not t.naval:
			t.cmd_unload(t.position)   # angeschlagen: lieber zu Fuß weiter als mit abstürzen
			continue
		if t.order != "idle" or not waiting.is_empty():
			continue
		var spot := _drop_site(t)
		if t.passengers.size() >= 3:
			if spot.is_empty():
				t.cmd_unload(t.position)
				continue
			for u in t.passengers:
				if not attackers.has(u):
					attackers.append(u)
			t.cmd_unload(spot["goal"])
			if OS.get_cmdline_user_args().has("--verbose"):
				print("TRANSPORT P%d %s bringt %d Mann nach (%d, %d) t=%d" % [pid, t.def["id"], t.passengers.size(), int(spot["goal"].x), int(spot["goal"].z), int(Game.time)])
			continue
		if Game.flat_dist(t.position, hq_pos) > (90.0 if t.naval else 45.0) and t.passengers.is_empty():
			var back: Vector3 = hq_pos + (Vector3.ZERO - hq_pos).normalized() * 18.0
			if t.naval:
				var dock = _first_building("dock")
				back = Game.cell_center(Game.nearest_free(Game.world_to_cell(dock.position if dock != null else hq_pos), 40, true))
			if Game.flat_dist(t.position, back) > 12.0:
				t.cmd_move(back)
				continue
		var crew := _spare_infantry()
		if crew.size() + t.passengers.size() >= 4 and not spot.is_empty() and Game.time > next_attack - 60.0:
			Transport.load_units(t, crew)
		elif not t.passengers.is_empty():
			t.cmd_unload(t.position)

## Absetzstelle: vor dem Gebäude des Gegners, um das herum am wenigsten Abwehr steht. Leer, wenn der Transporter keines erreicht.
func _drop_site(t) -> Dictionary:
	var sites: Array = []
	for b in Game.buildings:
		if not b.alive or not Game.enemies(pid, b.owner_id) or Game.players[b.owner_id].get("neutral", false):
			continue
		var cost: float = Game.flat_dist(b.position, t.position) * 0.3
		for d in Game.buildings:
			if d.alive and d.weapon != null and Game.enemies(pid, d.owner_id) and Game.flat_dist(d.position, b.position) < float(d.weapon["range"]):
				cost += 80.0
		sites.append([cost, Game.nid(b), b])
	sites.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for site in sites.slice(0, 4):
		var b = site[2]
		var away: Vector3 = (t.position - b.position)
		away.y = 0.0
		var goal: Vector3 = b.position + away.normalized() * (float(b.radius) + 12.0)
		goal = Game.cell_center(Game.nearest_free(Game.world_to_cell(goal), 8))
		var quay := Transport.landing(t, goal)
		if not quay.is_empty() and Game.flat_dist(quay["exit"], b.position) < 60.0:
			return {"goal": goal}
	return {}

## Flotte: sammelt sich in der Heimatbucht und greift ab drei Schiffen die Bucht oder Küste des Gegners an.
var next_fleet = 240.0
var next_coastal_patrol := 100.0
var dock_fail = 0

## Raketen und Torpedos auf gesichtete Fahrzeuge verteilen. Nur das Ziel
## im laufenden Gefecht wechselt. Marschwege und explizite Aufträge bleiben erhalten.
func _shadow_fire_control() -> void:
	var assigned := {}
	for u in _mine_units():
		if u.def.id not in ["shadow_at","shadow_buggy","shadow_minisub","shadow_frigate"]:
			continue
		if u.order not in ["idle","attackmove","guard"] or u.garrison >= 0 or u.carrier != null or u.burst_left > 0:
			continue
		var reach := minf(u.def.sight * Game.sight_mult, u.weapon.range)
		var best = null
		var best_score := INF
		if reach <= 0.0:
			continue
		for enemy in Game.units_near(u.position, reach):
			if not enemy.is_vehicle or enemy.flying or enemy.weapon == null or enemy.has_meta("truce"):
				continue
			if u.naval and not enemy.naval:
				continue
			if not u.can_target(enemy) or not enemy.detectable_from(u.position):
				continue
			var left: float = enemy.hp + enemy.shield - assigned.get(enemy, 0.0)
			if left <= 0.0:
				continue
			# Bereits beschädigte Fahrzeuge, schwere Panzer und Schiffe bevorzugen.
			var score := left / float(enemy.max_hp) + Game.flat_dist(u.position, enemy.position) / reach * 0.25
			if enemy.def.armor == "heavy" or enemy.naval:
				score -= 0.45
			if score < best_score:
				best = enemy
				best_score = score
		if best != null:
			u.target = best
			var damage: float = u.weapon.dmg * u.weapon.burst * Defs.DMG_MOD[u.weapon.type][best.def.armor]
			assigned[best] = assigned.get(best, 0.0) + damage

## Den Weg zur eigenen Werft sichern. Nur die übrigen Schiffe laufen
## zum Angriff aus, solange der Gegner noch Schiffe nachbauen kann.
func _screen_harbor(ships: Array, enemy_pid: int) -> void:
	var dock = _first_building("dock")
	if ships.size() < 2 or dock == null or not Game.buildings.any(func(b): return b.alive and b.owner_id == enemy_pid and b.def.role == "dock"):
		return
	# Korvetten vor der Bucht abfangen, bevor sie die Sammler erreichen.
	var center: Vector3 = dock.position.move_toward(Game.players[enemy_pid].start, 16.0)
	var post := Game.nearest_free(Game.world_to_cell(center), 12, true)
	if not Game.is_free(post, true):
		return
	var point := Game.cell_center(post)
	var subs := ships.filter(func(u): return u.def.id == "shadow_minisub")
	subs.sort_custom(func(a,b): return a.position.distance_squared_to(point) < b.position.distance_squared_to(point))
	for u in subs.slice(0, mini(2, ships.size()-1)):
		ships.erase(u)
		if u.order != "guard" or Game.flat_dist(u.guard_pos,point) > 6.0:
			u.cmd_guard(point)

## Zuerst jedem gesichteten Angreifer ein Schiff zuweisen, dann
## höchstens einen zweiten Abfänger. Übrige Schiffe bleiben einsatzbereit.
func _intercept_ships(ships: Array, threats: Array) -> void:
	for _round in 2:
		for enemy in threats:
			var best = null
			var nearest := 60.0
			for ship in ships:
				if not ship.can_target(enemy):
					continue
				var distance := Game.flat_dist(ship.position,enemy.position)
				if distance < nearest:
					best = ship
					nearest = distance
			if best != null:
				ships.erase(best)
				if best.target != enemy or best.order != "attack":
					best.cmd_attack(enemy)

func _naval() -> void:
	var ships = _fleet()
	if free_match and faction == "west" and Game.faction_openings and not ships.is_empty():
		var attackers_at_sea := _spotted_units().filter(func(enemy):
			return (enemy.naval and is_instance_valid(enemy.target) and enemy.target.owner_id == pid
				and (enemy.target.def.role == "harvester" or enemy.target.is_building)))
		_intercept_ships(ships,attackers_at_sea)
	if Game.coastal_control != null:
		if ships.size() >= 2 and Game.time >= next_coastal_patrol:
			next_coastal_patrol = Game.time + 15.0
			var goal: Vector3 = Game.coastal_control.target_for(pid)["sea"]
			for ship in ships:
				if Game.flat_dist(ship.position, goal) > 6.0 and (ship.order == "idle" or Game.flat_dist(ship.dest, goal) > 6.0):
					ship.cmd_move(goal, true)
		return
	if ships.size() < COASTAL_PATROL_SIZE or Game.time < next_fleet:
		return
	var t = _enemy_target()
	if t == null:
		return
	next_fleet = Game.time + [140.0, 100.0, 70.0][Game.difficulty]
	var tp = t.owner_id
	if shadow_facing_west and shore_duel:
		_screen_harbor(ships,tp)
	var goal: Vector3 = t.position
	if shore_duel:
		var best := INF
		for depot in Game.depots:
			if depot.kind == "gold":
				var distance := Game.flat_dist(depot.position, t.position)
				if distance < best:
					goal = depot.position
					best = distance
	for b in Game.buildings:
		if b.alive and b.owner_id == tp and b.def["role"] == "dock":
			goal = b.position
	if shore_duel:
		goal = Game.cell_center(Game.nearest_free(Game.world_to_cell(goal), 10, true))
	for u in ships:
		u.cmd_move(goal, true)

# ---------------------------------------------------------------- Fähigkeiten

func _powers() -> void:
	var p: Dictionary = Game.players[pid]
	var f: Dictionary = Defs.factions[faction]
	if p["points"] > 0:
		_choose_power(f["powers"])
	if Game.difficulty == 0 and rng.randf() < 0.5:
		return
	for pw in f["powers"]:
		if Game.powers.why_not(pid, pw) != "":
			continue
		if _power_locked_by_grace(pw):
			continue
		match pw["id"]:
			"cash":
				Game.powers.use(pid, pw, Vector3.ZERO)
			"heal_all":
				var hurt = 0
				for u in _army():
					if u.hp < u.max_hp * 0.5:
						hurt += 1
				if hurt >= 4:
					Game.powers.use(pid, pw, Vector3.ZERO)
			"reveal":
				var t = _enemy_target()
				if t != null:
					Game.powers.use(pid, pw, t.position)
			"repair_field":
				var sick := _best_group(float(pw["radius"]), func(u): return u.hp < u.max_hp * 0.6)
				if sick[1] >= 4:
					Game.powers.use(pid, pw, sick[0])
			"frenzy":
				var fighting := _best_group(float(pw["radius"]), func(u): return u.target != null and Game.time - u.last_hit_t < 4.0)
				if fighting[1] >= 5:
					Game.powers.use(pid, pw, fighting[0])
			_:
				# Fallschirmtruppen dürfen selbst aufklären. Für Folgeschläge
				# im Mehrfrontengefecht muss die KI das Ziel sehen.
				var tgt = _cluster_target(free_match and pw.id != "paradrop" and _multiple_fronts())
				if tgt != null:
					if OS.get_cmdline_user_args().has("--verbose"):
						print("KI-FAEHIGKEIT P%d %s bei t=%d s auf (%d, %d)" % [pid, pw["id"], int(Game.time), int(tgt.x), int(tgt.z)])
					Game.powers.use(pid, pw, tgt)

## Einen Generalspunkt ausgeben. Die Wahl ist gewürfelt, damit nicht jeder Gegner gleich spielt: höhere Ränge und
## Ausbaustufen wiegen mehr. In der Kampagne bleibt es bei den drei Grundfähigkeiten, darauf sind die Aufträge abgestimmt.
func _choose_power(list: Array) -> void:
	var open := list.filter(func(pw): return Game.powers.lock_reason(pid, pw) == "" and (Game.mission == null or int(pw.get("rank", 1)) == 1))
	if open.is_empty():
		return
	var pick: Dictionary = open[0]
	if Game.mission == null:
		var best := -1.0
		for pw in open:
			var score := float(pw.get("rank", 1)) + rng.randf() * 3.0 + (0.5 if pw.has("boost") else 0.0)
			if score > best:
				best = score
				pick = pw
	if Game.powers.unlock(pid, pick) and OS.get_cmdline_user_args().has("--verbose"):
		print("KI-PUNKT P%d %s (Rang %d) bei t=%d s" % [pid, pick["id"], Game.players[pid]["rank"], int(Game.time)])

## Stelle im eigenen Heer, an der die meisten passenden Einheiten beisammen sind: [Ort, Anzahl].
func _best_group(r: float, fits: Callable) -> Array:
	var group := _army().filter(fits)
	var best := [Vector3.ZERO, 0]
	for u in group:
		var n := group.filter(func(o): return Game.flat_dist(o.position, u.position) <= r).size()
		if n > best[1]:
			best = [u.position, n]
	return best

## Offensive Fähigkeiten sind auf Leicht und Mittel in der Aufbauphase gesperrt.
func _power_locked_by_grace(pw: Dictionary) -> bool:
	if Game.difficulty >= 2 or NON_OFFENSIVE_POWERS.has(pw["id"]):
		return false
	# Im freien Gefecht gilt sie auch zwischen KI-Gegnern: Ein Luftschlag in der ersten Sekunde trifft Arbeiter am Boden,
	# das Gift der Schattenfront dagegen keine fliegende Baudrohne. Im Feldzug schützt sie nur den menschlichen Spieler.
	# (über die Spielerliste statt Game.human, damit es im Mehrspieler auf allen Rechnern gleich ausfällt)
	if not free_match and not Game.players.any(func(q): return not q["ai"] and Game.enemies(pid, q["id"])):
		return false
	return Game.time - _t_start < OFFENSIVE_POWER_GRACE_S

## Ziel mit vielen Feinden auf einem Haufen (Einheiten oder Gebäude).
func _cluster_target(require_sight := false):
	var best = null
	var bs = 0
	var eyes := []
	if require_sight:
		for observer in Game.units + Game.buildings:
			if observer.alive and Game.allied(pid,observer.owner_id) and not observer.has_meta("cine_actor"):
				eyes.append(Vector3(observer.position.x,observer.def.sight*Game.sight_mult,observer.position.z))
		for reveal in Game.reveals:
			if reveal.until >= Game.time and Game.allied(pid,reveal.get("pid",Game.human)):
				eyes.append(Vector3(reveal.pos.x,reveal.radius,reveal.pos.z))
	for b in Game.buildings:
		if not b.alive or not Game.enemies(pid, b.owner_id):
			continue
		if require_sight:
			var pos: Vector3 = b.position
			var seen := false
			for eye: Vector3 in eyes:
				var dx := eye.x-pos.x
				var dz := eye.z-pos.z
				if dx*dx+dz*dz <= eye.y*eye.y:
					seen = true
					break
			if not seen:
				continue
		var n = 1
		for o in Game.buildings:
			if o != b and o.alive and o.owner_id == b.owner_id and Game.flat_dist(o.position, b.position) < 14.0:
				n += 1
		n += Game.units_near(b.position, 12.0).filter(func(u): return Game.enemies(pid, u.owner_id)).size()
		if n > bs:
			bs = n
			best = b.position
	return best if bs >= 3 else null

func _superweapon() -> void:
	for b in _mine_buildings():
		if b.def["role"] == "super" and b.super_ready and Game.has_power(pid):
			var t = _cluster_target()
			if t == null:
				var e = _enemy_target()
				if e != null:
					t = e.position
			if t != null:
				Game.powers.fire_super(b, t)
