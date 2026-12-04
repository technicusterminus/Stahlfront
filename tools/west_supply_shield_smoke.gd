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
