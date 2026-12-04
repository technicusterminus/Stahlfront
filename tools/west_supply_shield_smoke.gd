extends SceneTree
## godot --headless --script res://tools/west_supply_shield_smoke.gd -- --autostart --map=41 --faction=west --opponent=red

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running or game.players[0].faction != "west":
		push_error("Als Westbund mit --autostart starten.")
		quit(2)
		return
	var depot = game.nearest_supply_depot(game.players[0].start)
	if "--ai-relay" in OS.get_cmdline_user_args():
		_check_ai_relay(game, depot)
		return
	var site = game.suggest_supply_site("west_relay", 0, depot)
	if site == null:
		push_error("Kein Bauplatz für das Relais.")
		quit(2)
		return
	var relay = game.spawn_building("west_relay", 0, site, true)
	var covered = game.spawn_unit("west_harv", 0, relay._exit_point())
	var exposed = game.spawn_unit("west_harv", 0, relay.position + Vector3(29, 0, 0))
	covered._regen(5.0)
	exposed._regen(5.0)
	var loaded: bool = is_equal_approx(covered.shield, 76.0) and exposed.shield == 0.0
	covered.take_damage(400.0, 1, null)
	exposed.take_damage(400.0, 1, null)
	var survived: bool = covered.alive and is_equal_approx(covered.hp, 56.0) and not exposed.alive
	var next_trip = game.spawn_unit("west_harv", 0, relay._exit_point())
	next_trip._regen(5.0)
	next_trip.place_at(relay.position + Vector3(29, 0, 0))
	next_trip._shield_link_check = 0.0
	next_trip._regen(0.0)
	var edge: bool = next_trip.shield == 0.0 and not next_trip.shield_link
	var blackout = game.spawn_unit("west_harv", 0, relay._exit_point())
	blackout._regen(5.0)
	game.spawn_building("west_super", 0, game.world_to_cell(game.players[0].start), true)
	blackout._shield_link_check = 0.0
	blackout._regen(0.0)
	var power: bool = not game.has_power(0) and blackout.shield == 0.0
	print("NACHSCHUBSCHILD geladen=", loaded, " überlebt=", survived, " Rand=", edge, " Stromausfall=", power)
	quit(0 if loaded and survived and edge and power else 1)

func _check_ai_relay(game, depot) -> void:
	var ai = current_scene.get_node("AI_0")
	var site = game.suggest_supply_site("west_supply", 0, depot)
	if site == null:
		push_error("Kein Platz für das Nachschubzentrum.")
		quit(2)
		return
	var supply = game.spawn_building("west_supply", 0, site, true)
	var factory_site = game.suggest_supply_site("west_factory", 0, {"position": game.players[0].start})
	if factory_site == null:
		push_error("Kein Platz für die Fabrik.")
		quit(2)
		return
	game.spawn_building("west_factory", 0, factory_site, true)
	var truck = game.spawn_unit("west_harv", 0, supply._exit_point())
	truck.h_home = supply
	truck.cmd_harvest(depot)
	for i in 2:
		game.spawn_unit("west_tank", 0, supply._exit_point() + Vector3(i * 7, 0, 0))
	var builder = game.units.filter(func(u): return u.owner_id == 0 and u.def.role == "dozer").front()
	var path: Array = ai._relay_route(supply)
	game.time = 176.0
	var ordered: bool = ai._try_field_build(builder, "")
	var relay = builder.build_target if ordered else null
	var passable: bool = relay != null and not path.is_empty() and not path.any(func(point): return relay.cells.has(game.world_to_cell(point)))
	var coverage: int = path.filter(func(point): return relay != null and game.flat_dist(point, relay.position) <= relay.def.support_radius).size()
	var safe := false
	if ordered:
		var lost_site: Vector3 = relay.position
		relay.take_damage(10000.0, 1, null)
		var boat = game.spawn_unit("red_speedboat", 1, lost_site)
		game.refresh_unit_index()
		var replacement = ai._field_site("west_relay", supply, true)
		safe = ai._spotted_units(true).has(boat) and (replacement == null or
			game.flat_dist(game.footprint_center(replacement, relay.def.size), boat.position) > float(boat.weapon.range) + float(relay.def.size))
	print("RELAIS-KI Bauauftrag=", ordered, " Route=", passable, " Abgedeckte Wegpunkte=", coverage, "/", path.size(), " Feuerzone gemieden=", safe)
	quit(0 if ordered and passable and coverage > 0 and safe else 1)
