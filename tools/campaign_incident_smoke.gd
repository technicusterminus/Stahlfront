extends SceneTree
## --mission=c3..s5 --missionauto [--bild]. Gezielte Anzeige- und Fristprobe.
## Die Feldtests spielen separat vom ersten bis zum letzten Auftrag.
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	for i in 300:
		await process_frame
		if game.mission != null and game.mission.started:
			break
	var r = game.mission
	if r == null or r._incident == null or not r.started:
		push_error("Mission mit Funkruf erwartet.")
		quit(1)
		return
	var panel = r._incident
	var id: String = r.m.id
	_check(not panel.visible, "Funkruf vor dem Auslöser")
	while game.time < 6.5:
		await process_frame
	r.done[panel.call_data.after] = true
	game.reveals.append({"pos": panel.point, "radius": 64.0, "until": game.time + 100, "pid": 0})
	game.update_fog()
	game.cam.look_at_pos(panel.point)
	game.cam.dist_target = 66.0
	var rain: float = game.rain_target
	panel.tick()
	while game.time - r.flags.call_start < 5.3:
		await process_frame
	_check(panel.visible and panel.answers[1].is_visible_in_tree(), "Antworten fehlen")
	print("FUNKFENSTER ", panel.get_global_rect(), " in ", root.get_visible_rect())
	_check(root.get_visible_rect().encloses(panel.get_global_rect()), "Funkfenster abgeschnitten")
	if current_scene.args.has("bild") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(960, roundi(960.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
		_check(img.save_png("res://.godot/funk_%s.png" % id) == OK, "Bild fehlt")
	paused = true
	panel.answers[1].pressed.emit()
	_check(not r.flags.has("call_choice"), "Antwort in Pause")
	paused = false
	r.flags.call_start = game.time - 30.1
	panel.tick()
	panel.answers[1].pressed.emit()
	_check(r.flags.get("call_choice") == 0, "Frist oder Doppelklick fehlerhaft")
	if id in ["c5", "r4"]:
		var unit = r._alive("escort" if id == "c5" else "army").front()
		unit.place_at(panel.point)
		unit.hp = unit.max_hp * 0.5
		r.flags.call_answer = game.time - 12.1
		panel.tick()
		panel.tick()
		_check(r.flags.get("call_pulse") == 1 and is_equal_approx(unit.hp, unit.max_hp * 0.85), "Versorgung falsch")
	r.flags.call_start = game.time - 66.0
	panel.tick()
	_check(is_equal_approx(rain, game.rain_target), "Wetter nicht zurückgesetzt")
	print("FUNKTEST ", id, " Fehler ", errors)
	quit(1 if errors else 0)
