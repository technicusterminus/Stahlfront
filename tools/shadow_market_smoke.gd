extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/shadow_market_smoke.gd -- --map=41

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	current_scene.start_match({"map": load("res://scripts/maps.gd").preset(41), "faction": "shadow",
		"enemy_factions": ["red"], "enemies": 1, "difficulty": 1, "ai_seed": 41, "spectate": false,
		"swap_starts": current_scene.args.has("swap-starts")})
	current_scene.get_node("AI_1").set_physics_process(false)
	var depot = game.nearest_supply_depot(game.players[0].start)
	var market_site = game.suggest_supply_site("shadow_tech", 0, depot)
	if market_site == null:
		push_error("Kein Bauplatz für den Schwarzmarkt.")
		quit(2)
		return
	var market = game.spawn_building("shadow_tech", 0, market_site, true)
	var supply_site = game.suggest_supply_site("shadow_supply", 0, {"position": game.players[0].start})
	if supply_site == null:
		push_error("Kein Bauplatz für den Umschlagplatz.")
		quit(2)
		return
	var supply = game.spawn_building("shadow_supply", 0, supply_site, true)
	var pickup = game.spawn_unit("shadow_harv", 0, market._exit_point())
	var foreign_truck = game.spawn_unit("red_harv", 0, market._exit_point())
	var exclusive: bool = not foreign_truck.can_unload_at(market)
	foreign_truck.die(-1, null)
	pickup.cmd_harvest(depot)
	pickup.cargo = 137.0
	game.ctrl.set_selection([pickup])
	var income: float = game.players[0].income
	game.ctrl.command_at(market.position, market, false)
	await physics_frame
	var assigned: bool = pickup.h_home == market
	var route_label: bool = pickup.status_text().contains("Schwarzmarkt")
	for frame in 90:
		await physics_frame
		if pickup.cargo == 0.0:
			break
	var delivered: bool = is_equal_approx(game.players[0].income - income, 137.0) and pickup.h_depot == depot
	market.take_damage(10000.0, 1, null)
	pickup.cargo = 53.0
	pickup.cmd_harvest()
	var fallback_start: float = game.time
	var income_before_fallback: float = game.players[0].income
	for frame in 900:
		await physics_frame
		if pickup.cargo == 0.0:
			break
	var fallback: bool = pickup.h_home == supply and pickup.cargo == 0.0 and is_equal_approx(game.players[0].income - income_before_fallback, 53.0)
	print("SCHWARZMARKT Rechtsklick=", assigned, " Lieferung=", delivered, " Ersatzlager=", fallback,
		" Ersatzlieferung_s=", snappedf(game.time - fallback_start, 0.1), " nur Schattenfront=", exclusive, " Zielanzeige=", route_label)
	quit(0 if assigned and delivered and fallback and exclusive and route_label else 1)
