extends SceneTree
## godot --headless --script res://tools/coastal_defence_smoke.gd -- --opponent=red

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var opponent: String = current_scene.args.get("opponent", "red")
	current_scene.start_match({"map": load("res://scripts/maps.gd").preset(41), "faction": "west",
		"enemy_factions": [opponent], "enemies": 1, "difficulty": 1, "spectate": true, "ai_seed": 41})
	var ai = current_scene.get_node("AI_0")
	ai.set_physics_process(false)
	current_scene.get_node("AI_1").set_physics_process(false)
	var start: Vector3 = game.players[0].start
	var bay := Vector3(start.x, 0.0, start.z) * 0.5
	var water: Vector2i = game.nearest_free(game.world_to_cell(bay), 14, true)
	var shore: Vector2i = game.nearest_free(game.world_to_cell(bay))
	var raider_id := "red_speedboat" if opponent == "red" else "shadow_skiff"
	var raider = game.spawn_unit(raider_id, 1, game.cell_center(water))
	var guard = game.spawn_unit("west_corvette", 0, game.cell_center(water))
	var truck = game.spawn_unit("west_harv", 0, game.cell_center(shore))
	ai._naval()
	var ignored_passage: bool = guard.target == null
	raider.cmd_attack(truck)
	ai._naval()
	var intercepted: bool = raider.target == truck and guard.target == raider and guard.order == "attack"
	print("KÜSTENVERTEIDIGUNG %s Durchfahrt=%s Abfangen=%s" % [opponent, ignored_passage, intercepted])
	quit(0 if ignored_passage and intercepted else 1)
