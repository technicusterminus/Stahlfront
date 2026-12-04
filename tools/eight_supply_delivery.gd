extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/eight_supply_delivery.gd -- --map=43

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var map_id := int(current_scene.args.get("map", "43"))
	current_scene.start_match({"map": load("res://scripts/maps.gd").preset(map_id), "faction": "west",
		"enemies": 7, "difficulty": 1, "spectate": true, "ai_seed": 41,
		"enemy_factions": ["west", "west", "west", "west", "west", "west", "west"],
		"skirmish_events": false})
	for child in current_scene.get_children():
		if child.name.begins_with("AI_"):
			child.set_physics_process(false)
	var trucks := []
	var start_income := []
	for pid in 8:
		var depot = game.nearest_supply_depot(game.players[pid].start)
		var site = game.suggest_supply_site("west_supply", pid, depot)
		if site == null:
			push_error("Kein Nachschubzentrum für Platz %d." % pid)
			quit(1)
			return
		var home = game.spawn_building("west_supply", pid, site, true)
		var truck = game.spawn_unit("west_harv", pid, home._exit_point())
		truck.h_home = home
		truck.cmd_harvest(depot)
		trucks.append(truck)
		start_income.append(game.players[pid].income)
	var departure: float = game.time
	var times := {}
	var second_times := {}
	var first_income := {}
	while game.time < departure + 90.0 and second_times.size() < 8:
		await physics_frame
		for pid in 8:
			if not times.has(pid) and game.players[pid].income > start_income[pid]:
				times[pid] = snappedf(game.time - departure, 0.1)
				first_income[pid] = game.players[pid].income
			elif times.has(pid) and not second_times.has(pid) and game.players[pid].income > first_income[pid]:
				second_times[pid] = snappedf(game.time - departure, 0.1)
	print("LIEFERUNG Karte %d erste %s zweite %s" % [map_id, JSON.stringify(times), JSON.stringify(second_times)])
	quit(0 if second_times.size() == 8 else 1)
