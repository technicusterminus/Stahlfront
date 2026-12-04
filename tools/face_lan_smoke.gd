extends SceneTree
## Zwei Instanzen mit --host=PORT --faction=west und --join=127.0.0.1:PORT --faction=red, jeweils --netlog.
## --formation auf beiden Instanzen prüft zwei parallel ausgerichtete Panzer.

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> bool:
	if not ok:
		push_error(why)
		quit(1)
	return ok

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var deadline := Time.get_ticks_msec() + 90000
	while not game.running:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "LAN-Gefecht wurde nicht gestartet."):
			return
	if not _check(game.lockstep.online and game.lockstep.tick <= 1, "Die Testaufstellung braucht ein frisch gestartetes LAN-Gefecht."):
		return

	var start: Vector3 = game.players[0].start
	var site: Vector3 = start.lerp(Vector3.ZERO, 0.16)
	var pivot: Vector3 = game.cell_center(game.nearest_free(game.world_to_cell(site)))
	var points := [pivot]
	if "--formation" in OS.get_cmdline_user_args():
		points.append(game.cell_center(game.nearest_free(game.world_to_cell(pivot + Vector3(10, 0, 0)))))
	var tanks := []
	for point in points:
		var tank = game.spawn_unit("west_tank", 0, point)
		tank.heading = 0.0
		tanks.append(tank)
	var center: Vector3 = (points.front() + points.back()) * 0.5
	var target := center + Vector3(0, 0, -5 if tanks.size() > 1 else -15)
	target.y = game.terrain.ground_y(target.x, target.z)
	if game.human == 0:
		game.cam.look_at_pos(center)
		for frame in 15:
			await process_frame
		while not game.running:
			await physics_frame
			if not _check(Time.get_ticks_msec() < deadline, "LAN-Gefecht wartet vor der Eingabe."):
				return
		game.ctrl.set_selection(tanks)
		if tanks.size() > 1:
			game.ctrl.toggle_formation()
		var cursor: Vector2 = game.cam.cam.unproject_position(target)
		var motion := InputEventMouseMotion.new()
		motion.position = cursor
		root.push_input(motion, true)
		var key := InputEventKey.new()
		key.keycode = KEY_F
		key.pressed = true
		# Beim Warten kann das Bündel für diesen Takt schon versendet worden sein.
		game.lockstep._flush_outbox()
		game.lockstep._waiting = true
		game.running = false
		root.push_input(key, true)
		game.lockstep._flush_outbox()
		if not _check(not game.lockstep._outbox.is_empty(), "Die F-Eingabe muss bis zum nächsten freien Bündel erhalten bleiben."):
			return
	while game.lockstep.tick < 150:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "LAN-Gefecht erreichte Takt 150 nicht."):
			return
	if not _check(game.lockstep.desynced < 0, "Die LAN-Instanzen sind auseinander gelaufen."):
		return
	for index in tanks.size():
		var tank = tanks[index]
		var distance: float = game.flat_dist(points[index], tank.position)
		if not _check(absf(angle_difference(tank.heading, PI)) < 0.06 and distance < 0.1, "Jeder Panzer muss am Ort in dieselbe Richtung drehen."):
			return
		print("LAN-AUSRICHTUNG OK Platz ", game.human, " Panzer ", index + 1, " Wanne=", snappedf(tank.heading, 0.001), " Entfernung=", distance)
	await create_timer(1.0, true, false, true).timeout
	quit()
