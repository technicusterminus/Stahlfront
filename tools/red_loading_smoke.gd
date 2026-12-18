extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/red_loading_smoke.gd -- --autostart --map=41 --faction=red --opponent=west

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running or game.players[0].faction != "red":
		push_error("Als Rote Allianz mit --autostart starten.")
		quit(2)
		return
	var depot = game.nearest_supply_depot(game.players[0].start)
	var truck = game.spawn_unit("red_harv", 0, depot.position + Vector3(3, 0, 0))
	var first = game.spawn_unit("red_inf", 0, depot.position + Vector3(0, 0, 4))
	var second = game.spawn_unit("red_at", 0, depot.position + Vector3(-4, 0, 0))
	if "--ai-post" in OS.get_cmdline_user_args():
		_check_ai_post(game, depot, truck)
		return
	if "--measure-route" in OS.get_cmdline_user_args():
		await _measure_route(game, depot, truck, first, second)
		return
	var foreign = game.spawn_unit("red_inf", 1, depot.position + Vector3(0, 0, -4))
	var west = game.spawn_unit("west_harv", 0, depot.position + Vector3(0, 0, 3))
	game.refresh_unit_index()
	first.cmd_guard(first.position)
	foreign.cmd_guard(foreign.position)
	truck.cmd_harvest(depot)
	truck._do_harvest(0.0)
	var ordinary: float = truck.h_timer
	second.cmd_guard(second.position)
	truck.cmd_harvest(depot)
	truck._do_harvest(0.0)
	var assisted: float = truck.h_timer
	var shown: bool = truck.trait_text().contains("Verladeposten 2/2")
	truck._do_harvest(1.21)
	var full: bool = truck.h_state == "to_base" and is_equal_approx(truck.cargo, 345.0)
	second.pinned = true
	truck.cargo = 0.0
	truck.cmd_harvest(depot)
	truck._do_harvest(0.0)
	var pinned: float = truck.h_timer
	second.pinned = false
	west.cmd_harvest(depot)
	west._do_harvest(0.0)
	var exclusive: bool = is_equal_approx(west.h_timer, 2.4)
	print("VERLADEPOSTEN normal=", ordinary, " zwei Wachen=", assisted, " eine niedergehalten=", pinned, " volle Ladung=", full, " nur Rot=", exclusive)
	quit(0 if is_equal_approx(ordinary, 2.4) and is_equal_approx(assisted, 1.2) and is_equal_approx(pinned, 2.4) and full and exclusive and shown else 1)

func _measure_route(game, depot, truck, first, second) -> void:
	current_scene.get_node("AI_1").set_physics_process(false)
	var near = {"position": game.players[0].start} if "--long-route" in OS.get_cmdline_user_args() else depot
	var site = game.suggest_supply_site("red_supply", 0, near)
	if site == null:
		push_error("Kein Lagerplatz für die Messung.")
		quit(2)
		return
	var home = game.spawn_building("red_supply", 0, site, true)
	var stock: float = depot.supply
	var route: Vector3 = home.position - depot.position
	route.y = 0.0
	route = route.normalized()
	var start: Vector3 = depot.position + route * 3.0
	var flank := route.cross(Vector3.UP) * 6.0
	var income: Array[int] = []
	for guarded in [false, true]:
		depot.supply = stock
		truck.cmd_stop()
		truck.cargo = 0.0
		truck.place_at(start)
		truck.speed_now = 0.0
		truck.heading = atan2(route.x, route.z)
		truck.h_home = home
		first.place_at(depot.position + flank)
		second.place_at(depot.position - flank)
		if guarded:
			game.issue(["guard", game.nids([first, second]), [first.position, second.position]])
		var before: float = game.players[0].income
		var measure_until: float = game.time + 45.0
		game.issue(["harvest", game.nids([truck]), game.nid(depot), ""])
		while game.time < measure_until:
			await physics_frame
		income.append(int(game.players[0].income - before))
	print("VERLADEWEG 45s Luftlinie=", snappedf(game.flat_dist(depot.position, home.position), 0.1),
		" ohne=", income[0], " mit=", income[1], " Differenz=", income[1] - income[0])
	quit(0 if income[0] > 0 and income[1] > 0 else 1)

func _check_ai_post(game, depot, truck) -> void:
	var ai = current_scene.get_node("AI_0")
	var site = game.suggest_supply_site("red_supply", 0, depot)
	if site == null:
		push_error("Kein Lagerplatz für den KI-Test.")
		quit(2)
		return
	truck.h_home = game.spawn_building("red_supply", 0, site, true)
	truck.cmd_harvest(depot)
	game.spawn_unit("red_inf", 0, depot.position + Vector3(7, 0, 0))
	game.spawn_unit("red_inf", 0, depot.position + Vector3(0, 0, 7))
	ai._staff_red_loading_post()
	var guards: Array = ai.loading_guards.duplicate()
	var assigned: bool = guards.size() == 2 and guards.all(func(u): return u.order == "guard")
	var offset: Vector3 = truck.h_home.position - depot.position
	var left: bool = guards.any(func(u): return offset.cross(u.guard_pos - depot.position).y < 0.0)
	var right: bool = guards.any(func(u): return offset.cross(u.guard_pos - depot.position).y > 0.0)
	var bike = game.spawn_unit("shadow_bike",1,depot.position + Vector3.RIGHT*12)
	bike.cmd_attack(truck)
	var player: Dictionary = game.players[0]
	game.on_damaged(truck,1)
	for guard in guards:
		guard.target = bike
	game.refresh_unit_index()
	ai._staff_red_loading_post()
	ai._defend_logistics(ai._army(),player)
	var held: bool = assigned and guards.all(func(u): return ai.loading_guards.has(u) and u.order=="guard" and u.target==bike and not ai.logistics_guards.has(u))
	var fast: bool = is_equal_approx(truck._loading_seconds(),1.2)
	player.logistics_hit_at = game.time - 30.0
	for guard in guards:
		guard.target = null
	game.players[0].attacked_at = game.time
	ai._staff_red_loading_post()
	var released: bool = ai.loading_guards.is_empty() and guards.all(func(u): return u.order == "idle")
	print("VERLADE-KI besetzt=", assigned, " seitlich=", left and right, " bei Überfall gehalten=", held, " Eilverladung=",fast," bei anderem Alarm freigegeben=", released)
	quit(0 if assigned and left and right and held and fast and released else 1)
