extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/mission_goal_focus_smoke.gd -- --mission=t1 --missionauto

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1280, 720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	if current_scene.args.get("mission", "") != "t1" or not current_scene.args.has("missionauto"):
		push_error("Tutorial 1 mit --missionauto starten.")
		quit(2)
		return
	var game = root.get_node("Game")
	while game.mission == null:
		await process_frame
	var mission = game.mission
	var builder = game.units.filter(func(u): return u.owner_id == 0 and u.def.role == "dozer").front()
	var row: Button = mission._obj_labels.move
	game.ctrl.set_selection([builder])
	for frame in 240:
		if row.is_visible_in_tree():
			break
		await physics_frame
	if not row.is_visible_in_tree() or row.disabled:
		push_error("Das markierte Bewegungsziel im Tutorial ist nicht anklickbar.")
		quit(1)
		return
	await process_frame
	await process_frame
	var objective: Dictionary = mission._objs.filter(func(o): return o.id == "move").front()
	var destination: Vector3 = mission._objective_destination(objective)
	game.cam.look_at_pos(destination + Vector3(25, 0, 20))
	var order_before: String = builder.order
	var point := row.get_global_transform_with_canvas() * (row.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)
	if game.flat_dist(game.cam.position, destination) > 0.1 or game.ctrl.selection != [builder] or builder.order != order_before:
		push_error("Klick auf %s bei %s im Viewport %s: Kameraabstand %.1f, Auswahl %d, Befehl %s (vorher %s), Zeiger über %s." % [
			row.get_global_rect(), point, root.get_visible_rect(), game.flat_dist(game.cam.position, destination), game.ctrl.selection.size(),
			builder.order, order_before, root.gui_get_hovered_control()])
		quit(1)
		return
	print("ZIELNAVIGATION OK: Klick auf das Tutorialziel zentriert die Karte und erhält Auswahl und Befehl.")
	quit()
