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
	quit(0 if is_equal_approx(ordinary, 2.4) and is_equal_approx(assisted, 1.2) and is_equal_approx(pinned, 2.4) and full and exclusive else 1)
