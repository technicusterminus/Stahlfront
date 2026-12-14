extends SceneTree
## Misst, wie lange ein Marschbefehl an N Einheiten das Spiel anhält und wann die erste losfährt.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/command_latency_check.gd -- --autostart --map=41 --noevents --seed=41

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var game = root.get_node("Game")
	for i in 200:
		if game.running:
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)
	var faction: String = game.players[0].faction
	var home: Vector3 = game.players[0].start
	for n in [1, 50, 200]:
		var us: Array = []
		for i in n:
			var c: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(-7 + i % 15, -7 + i / 15))
			us.append(game.spawn_unit(faction + ("_inf" if i % 2 == 0 else "_tank"), 0, game.cell_center(c)))
		for i in 5:
			await physics_frame
		var ids: Array = us.map(func(u): return game.nid(u))
		var goals: Array = []
		for i in n:
			goals.append(Vector3(-home.x * 0.6 + float(i % 15) * 2.0, 0, -home.z * 0.6 + float(i / 15) * 2.0))
		var from: Array = us.map(func(u): return u.position)
		var t := Time.get_ticks_usec()
		game.issue(["move", ids, goals, false])
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		var steps := 0
		var moved := 0
		while moved == 0 and steps < 120:
			await physics_frame
			steps += 1
			for i in us.size():
				if us[i].position.distance_to(from[i]) > 0.05:
					moved += 1
		var cells := 0
		for u in us:
			cells += u.path.size()
		for i in 45:
			await physics_frame
		var late := 0
		var total := 0
		for i in us.size():
			late += 1 if us[i].position.distance_to(from[i]) > 0.05 else 0
			total += 1 if not us[i].path.is_empty() else 0
		print("BEFEHL %3d Einheiten: Befehl %.1f ms, nach 1 Takt fahren %d, nach 46 Takten fahren %d, mit Weg %d" % [n, ms, moved, late, total])
		var foe = game.spawn_unit("shadow_tank" if faction != "shadow" else "west_tank", 1, game.cell_center(game.nearest_free(game.world_to_cell(-home * 0.6))))
		foe.set_physics_process(false)
		foe.hp = 1e9
		for u in us:
			u.cmd_stop()
		var idle := 0.0
		for i in 15:
			await physics_frame
		var prev := Time.get_ticks_usec()
		for i in 30:
			await physics_frame
			idle = maxf(idle, (Time.get_ticks_usec() - prev) / 1000.0)
			prev = Time.get_ticks_usec()
		var at := Time.get_ticks_usec()
		game.issue(["attack", ids, game.nid(foe)])
		var given := (Time.get_ticks_usec() - at) / 1000.0
		var worst := 0.0
		var last := Time.get_ticks_usec()
		for i in 30:
			await physics_frame
			worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
			last = Time.get_ticks_usec()
		var with_path := us.filter(func(u): return not u.path.is_empty()).size()
		print("ANGRIFF %3d Einheiten: Befehl %.1f ms, laengster Takt danach %.1f ms (ohne Befehl %.1f ms), mit Weg %d" % [n, given, worst, idle, with_path])
		foe.die(-1, null)
		for u in us:
			u.die(-1, null)
		for i in 5:
			await physics_frame
	quit(0)
