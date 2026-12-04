extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/production_guard_smoke.gd -- --map=41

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
	var hq = ai._first_building("hq")
	hq.hp = 175.0
	var origin: Vector3 = hq.position
	var toward_center := origin.direction_to(Vector3.ZERO)
	var side := toward_center.rotated(Vector3.UP, PI * 0.5)
	var enemy_cell: Vector2i = game.nearest_free(game.world_to_cell(origin + toward_center * 15.0))
	var guard_cell: Vector2i = game.nearest_free(game.world_to_cell(origin + side * 13.0))
	var enemy = game.spawn_unit("red_at", 1, game.cell_center(enemy_cell))
	var guard = game.spawn_unit("west_dunebuggy", 0, game.cell_center(guard_cell))
	guard.cmd_move(origin + side * 55.0)
	ai.attackers.append(guard)
	enemy.cmd_attack(hq)
	var start: float = game.time
	var next_order: float = start
	var assigned := -1.0
	var premature := false
	while game.time < start + 30.0 and is_instance_valid(hq) and hq.alive and is_instance_valid(enemy) and enemy.alive:
		if game.time >= next_order:
			ai._military()
			if is_instance_valid(guard) and guard.target == enemy and assigned < 0.0:
				assigned = game.time - start
				premature = hq.last_hit_t < start
			next_order += 1.1
		await physics_frame
	var saved: bool = is_instance_valid(hq) and hq.alive
	var defeated: bool = not is_instance_valid(enemy) or not enemy.alive
	print("OBJEKTSCHUTZ ", JSON.stringify({"basis": saved, "rest": roundi(hq.hp) if saved else 0,
		"angreifer_besiegt": defeated, "befehl": snappedf(assigned, 0.1), "dauer": snappedf(game.time - start, 0.1)}))
	quit(0 if saved and defeated and assigned >= 0.0 and not premature else 1)
