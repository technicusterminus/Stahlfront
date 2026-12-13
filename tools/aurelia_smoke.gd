extends SceneTree
## --mission=s6 --missionauto [--bild]. Nur Inszenierung und Kamera.
## Die Feldtests durchlaufen die Kapitel separat mit normalen Spielbefehlen.
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _shot(id: String) -> void:
	if not current_scene.args.has("bild") or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(960, roundi(960.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	_check(img.save_png("res://.godot/stadt_%s.png" % id) == OK, "Bild fehlt")

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	for frame in 300:
		await process_frame
		if game.mission != null and game.mission.started:
			break
	var r = game.mission
	if r == null or r._atmosphere == null or r._atmosphere.city == null:
		push_error("Aurelia nicht geladen")
		quit(1)
		return
	r.set_process(false)
	var a = r._atmosphere
	var city = a.city
	var cam = game.cam
	var id: String = r.m.id
	var rng_state: int = r.mission_rng.state
	_check(a.districts.size() >= 3, "Keine drei Stadtviertel")
	_check(city.phase == -1 and not city.button.visible, "Szene vor Auslöser")
	for i in city.cues.size():
		var cue: Array = city.cues[i]
		r.done[cue[0]] = true
		var pos: Vector3 = cam.position
		var yaw: float = cam.yaw
		a.tick()
		var at: Vector3 = city._origin()
		game.reveals.append({"pos": at, "radius": 118.0, "until": game.time + 300, "pid": 0})
		game.update_fog()
		a.tick()
		_check(city.phase == i and city.button.visible, "Kamera fehlt bei " + cue[0])
		_check(game.flat_dist(pos, cam.position) < 0.1, "Ungefragter Kameraschnitt")
		city.button.pressed.emit()
		var sample := 5.5 if cue[2] == "flight" else (17.0 if cue[2] == "lanterns" else 7.5)
		r.flags.grid_time = game.time - sample
		city.scene.start = r.flags.grid_time
		if cue[2] == "shield":
			r.flags.contact = game.time - 38.0
		city._shot_time = game.time - 3.3
		for frame in 14:
			await process_frame
		_check(game.flat_dist(cam.position, at) < 0.2, "Kamerafahrt verfehlt Ziel")
		_check(city.scene.visible, "Kulisse unsichtbar")
		_check(root.get_visible_rect().encloses(city.button.get_global_rect()), "Kameraknopf abgeschnitten")
		await _shot(id + "_" + cue[0])
		if cue[2] == "shield":
			_check(city.scene._shell.scale.x > 22, "Schild wächst nicht mit Elins Kontakt")
			r.flags.erase("contact")
			await process_frame
			await process_frame
			_check(not city.scene._crown.visible and city.scene.lights[0].light_energy == 0.0, "Schild trotz Kontaktverlust aktiv")
			r.done.shield = true
		city._shot_time = game.time - 8.2
		await process_frame
		await process_frame
		_check(game.flat_dist(cam.position, pos) < 0.2 and is_equal_approx(cam.yaw, yaw), "Kamera kehrt nicht zurück")
		city.button.pressed.emit()
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		city._input(wheel)
		_check(city._view.is_empty() and is_equal_approx(cam.yaw, yaw), "Kamerafahrt nicht abbrechbar")
		var old: Dictionary = r.flags.duplicate(true)
		a.restore()
		_check(r.flags == old and city.scene.kind == cue[2], "Laden wiederholt Szene")
		r.flags.grid_time = game.time - 32.0
		for district in a.districts:
			district.trip = -100.0
		a.tick()
		_check(city.button.visible == (cue[2] == "shield"), "Falsche Dauer des Kameraknopfs")
		for d in a.districts:
			_check(is_equal_approx(d.power, city._target(d.name)), "Falsche Stromversorgung " + d.name)
	var streets: Array = a.districts.filter(func(d): return not d.lamps.is_empty() and d.power > 0.0)
	_check(not streets.is_empty(), "Keine Straßenbeleuchtung")
	for hour in [12.0, 23.0]:
		game.daynight.configure(hour, 0.0)
		a.tick()
		for d in streets:
			_check(d.lamps[0].material_override == (d.on if hour == 23.0 else d.off), "Lichtwechsel bei stabilem Netz fehlt")
	_check(rng_state == r.mission_rng.state, "Missionszufall geändert")
	print("STADTTEST ", id, " Bilder ", city.cues.size(), " Fehler ", errors)
	quit(1 if errors else 0)
