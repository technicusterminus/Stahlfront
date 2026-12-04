extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/convoy_route_smoke.gd -- --map=41

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	current_scene.start_match({"map": load("res://scripts/maps.gd").preset(41), "faction": "west", "enemy_factions": ["red"],
		"enemies": 1, "difficulty": 1, "spectate": true, "ai_seed": 41, "swap_starts": current_scene.args.has("swap-starts")})
	var ai = current_scene.get_node("AI_0")
	ai.set_physics_process(false)
	current_scene.get_node("AI_1").set_physics_process(false)
	var local_depot = game.nearest_supply_depot(game.players[0].start)
	var site = game.suggest_supply_site("west_supply", 0, local_depot)
	if site == null:
		push_error("Kein Platz für das eigene Nachschubzentrum.")
		quit(2)
		return
	var home = game.spawn_building("west_supply", 0, site, true)
	game.players[0].credits = 0
	var truck = game.spawn_unit("west_harv", 0, home._exit_point())
	var remote = null
	for d in game.depots:
		if d.kind == "supply" and d != local_depot and (remote == null or game.flat_dist(home.position, d.position) < game.flat_dist(home.position, remote.position)):
			remote = d
	if remote == null:
		push_error("Zweites Nachschubdepot fehlt.")
		quit(2)
		return
	for d in game.depots:
		if d.kind == "supply" and d != local_depot and d != remote:
			d.supply = 0.0
	var enemies := []
	for i in 3:
		var enemy = game.spawn_unit("red_inf", 1, remote.position + Vector3(i, 0, 0))
		enemy.cmd_guard(enemy.position)
		enemies.append(enemy)
	truck.h_home = home
	truck.cmd_harvest(remote)
	game.refresh_unit_index()
	ai._economy()
	var unseen: bool = not ai._spotted_units().has(enemies[0]) and truck.h_depot == remote and truck.order == "harvest"
	game.spawn_unit("west_drone", 0, remote.position)
	game.refresh_unit_index()
	ai._economy()
	var diverted: bool = truck.h_depot == local_depot and truck.order == "harvest"
	var starting_stock: float = local_depot.supply
	var starting_income: float = game.players[0].income
	var departure: float = game.time
	var loaded := false
	var deadline: float = departure + 12.0
	while game.time < deadline:
		await physics_frame
		if not is_instance_valid(truck) or not truck.alive:
			break
		if truck.cargo > 0.0:
			loaded = true
		elif loaded:
			break
	var earned := int(game.players[0].income - starting_income)
	var delivery_seconds := snappedf(game.time - departure, 0.1)
	var delivered: bool = is_instance_valid(truck) and loaded and truck.cargo == 0.0 and earned > 0 and local_depot.supply < starting_stock
	if not is_instance_valid(truck) or not truck.alive:
		truck = game.spawn_unit("west_harv", 0, home._exit_point())
	truck.place_at(home._exit_point())
	truck.cargo = 0.0
	truck.h_home = home
	local_depot.supply = 0.0
	truck.cmd_harvest(remote)
	ai._economy()
	var waiting: bool = truck.order == "idle" or (truck.order == "move" and truck.dest == home.position)
	var escorts := []
	for i in 2:
		escorts.append(game.spawn_unit("west_tank", 0, enemies[0].position + Vector3(i, 0, 4)))
	game.refresh_unit_index()
	truck.cmd_stop()
	ai._economy()
	var covered: bool = truck.order == "harvest" and truck.h_depot == remote
	for escort in escorts:
		escort.die(-1, null)
	var exit_point: Vector3 = home._exit_point()
	var road: Array = game.find_path(exit_point, remote.position)
	if road.is_empty():
		push_error("Der Weg zum zweiten Vorkommen muss befahrbar sein.")
		quit(2)
		return
	var course := Curve3D.new()
	course.add_point(exit_point)
	for point in road:
		course.add_point(point)
	enemies[0].place_at(exit_point)
	enemies[1].place_at(course.sample_baked(course.get_baked_length() * 0.5))
	enemies[2].place_at(road.back())
	game.refresh_unit_index()
	var separate_contacts: bool = not ai._exposed_road(truck, exit_point, road, enemies)
	enemies[0].place_at(road.back())
	enemies[1].place_at(road.back() + Vector3(1, 0, 0))
	game.refresh_unit_index()
	var two_threats: bool = ai._exposed_road(truck, exit_point, road, enemies.slice(0, 2), 2)
	for enemy in enemies:
		enemy.die(0, null)
	# Am Lager entscheidet der Fahrer erneut, sobald der Weg frei ist.
	truck.place_at(home._exit_point())
	truck.cmd_stop()
	ai._economy()
	var resumed: bool = truck.order == "harvest" and truck.h_depot == remote
	# Ein neues Vorkommen ist der nächste Auftrag. Die aktuelle Ladung gehört zuerst ins Lager.
	truck.cargo = 137.0
	truck.cargo_kind = "supply"
	truck.h_home = home
	local_depot.supply = 1000.0
	var income_before_redirect: float = game.players[0].income
	game.issue(["harvest", game.nids([truck]), game.nid(local_depot), ""])
	for frame in 90:
		await physics_frame
		if game.players[0].income > income_before_redirect:
			break
	var kept_cargo: bool = is_equal_approx(game.players[0].income - income_before_redirect, 137.0) and truck.h_depot == local_depot and truck.cargo == 0.0
	print("KONVOI ", JSON.stringify({"ungesehen": unseen, "ausweichdepot": diverted, "abgeliefert": delivered,
		"ertrag": earned, "lieferzeit": delivery_seconds, "wartet": waiting,
		"geleit": covered, "getrennte_posten": separate_contacts, "zwei_angreifer": two_threats, "weiterfahrt": resumed, "ladung_behalten": kept_cargo}))
	quit(0 if unseen and diverted and delivered and waiting and covered and separate_contacts and two_threats and resumed and kept_cargo else 1)
