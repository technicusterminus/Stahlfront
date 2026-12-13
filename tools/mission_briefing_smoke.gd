extends SceneTree
## godot --headless --script res://tools/mission_briefing_smoke.gd -- --mission=s1

func _initialize() -> void:
	_run.call_deferred()

func _click(button: Button) -> void:
	var pos := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame

func _fail(message: String) -> void:
	push_error(message)
	quit(1)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1152, 720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	for frame in 300:
		await process_frame
		if game.mission != null and game.mission._briefing != null:
			break
	if game.mission == null or game.mission._briefing == null or not paused:
		_fail("Die Mission hat keine pausierte Einsatzbesprechung geöffnet.")
		return
	var runner = game.mission
	var brief: Control = runner._briefing
	if current_scene.args.has("schmal"):
		if DisplayServer.get_name() == "headless":
			root.content_scale_size = Vector2i(560, 480)
		else:
			root.mode = Window.MODE_WINDOWED
			root.size = Vector2i(560, 480)
	for frame in 8:
		await process_frame
	if current_scene.args.has("schmal") and brief.size.x >= 720:
		_fail("Die schmale Besprechung wurde nicht in der angeforderten Fensterbreite geprüft.")
		return
	var chart: TextureRect = brief.find_child("Einsatzkarte", true, false)
	var labels := brief.find_children("*", "Label", true, false)
	if runner.m.kind == "campaign":
		var entry: Array = load("res://scripts/campaign_chronicle.gd").NOTES[runner.m.id]
		var portrait: TextureRect = brief.find_child("Erzaehler", true, false)
		if portrait == null or portrait.texture == null or not labels.any(func(l): return l.text == "„%s“" % entry[1]):
			_fail("Persönlicher Auftakt fehlt in " + runner.m.id)
			return
	if chart == null or chart.texture == null or chart.texture != game.hud.minimap.terrain_tex:
		_fail("Die Besprechung verwendet nicht die Geländeansicht dieser Mission.")
		return
	var sites := 0
	for site in runner.m.map.get("sites", []):
		if site.has("label"):
			sites += 1
			var key := "%d    %s" % [sites, site.label]
			if not game.sites.has(site.name) or not labels.any(func(l): return l.text == key):
				_fail("Kartenmarkierung fehlt: " + key)
				return
	if runner.m.kind == "campaign" and sites < 2:
		_fail("Zu wenige benannte Einsatzorte.")
		return
	var own := {}
	for unit in game.units:
		if unit.owner_id == game.human and unit.alive and not unit.has_meta("truce"):
			own[unit.def.name] = int(own.get(unit.def.name, 0)) + 1
	for unit_name in own:
		var caption := "%d × %s" % [own[unit_name], unit_name]
		if not labels.any(func(l): return l.text == caption):
			_fail("Einheit fehlt in der Startaufstellung: " + caption)
			return
	var buttons := brief.find_children("*", "Button", true, false)
	var start: Button = buttons.filter(func(b): return b.theme_type_variation == "PrimaryButton").front()
	var details: Button = buttons.filter(func(b): return b.toggle_mode).front()
	var scroll: ScrollContainer = brief.find_children("*", "ScrollContainer", true, false).front()
	var first: Dictionary = runner._objs.filter(func(o): return not o.get("optional", false)).front()
	var has_marker := labels.any(func(l): return l.text == "◎   Erster Auftrag")
	var goal: Vector3 = runner._objective_destination(first)
	if has_marker != goal.is_finite():
		_fail("Gelbe Zielmarkierung stimmt nicht mit dem ersten Auftrag überein.")
		return
	if not labels.any(func(l): return l.text == first.text and l.is_visible_in_tree()):
		_fail("Der erste Pflichtauftrag ist nicht erkennbar.")
		return
	if current_scene.args.has("bild") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := "res://.godot/brief_%s%s.jpg" % [runner.m.id, "_schmal" if current_scene.args.has("schmal") else ""]
		if root.get_texture().get_image().save_jpg(path, 0.92) != OK:
			_fail("Das Vergleichsbild konnte nicht gespeichert werden.")
			return
	scroll.ensure_control_visible(details)
	await process_frame
	await _click(details)
	if not details.button_pressed:
		_fail("Weitere Ziele ließen sich nicht öffnen.")
		return
	for objective in runner._objs:
		if not labels.any(func(l): return l.is_visible_in_tree() and l.text.ends_with(objective.text)):
			_fail("Auftragsliste unvollständig: " + String(objective.id))
			return
	if not brief.get_global_rect().encloses(start.get_global_rect()):
		_fail("Startschaltfläche außerhalb der sichtbaren Fläche.")
		return
	await _click(start)
	if paused or runner._briefing != null or not (runner.started or runner._cine):
		_fail("Klick hat die Mission nicht gestartet.")
		return
	if runner._cine:
		runner._end_cine()
	if runner.m.kind == "campaign":
		var party: Array = runner._objective_party(first.c)
		if not party.is_empty() and game.ctrl.selected_units() != party:
			_fail("Die für den ersten Wegauftrag benötigten Figuren sind nicht ausgewählt.")
			return
		if not party.is_empty() and game.flat_dist(game.cam.position, party[0].position) > 1.0:
			_fail("Die Kamera zeigt die erste Spielfigur nicht.")
			return
	print("BESPRECHUNG OK ", runner.m.id, " | Orte ", sites, " | Einheitentypen ", own.size(), " | Ziele ", runner._objs.size())
	quit()
