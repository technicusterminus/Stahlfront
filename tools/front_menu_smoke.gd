extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/front_menu_smoke.gd

func _initialize() -> void:
	_run.call_deferred()

func _button(parent: Node, caption: String) -> Button:
	for b in parent.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == caption:
			return b
	return null

func _click(b: Button) -> void:
	var point := b.get_global_transform_with_canvas() * (b.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.global_position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)
	await process_frame
	await process_frame

func _capture(id: String) -> void:
	if current_scene.args.has("menubilder") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/menutest_" + id + ".png")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1280, 720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	if current_scene.args.has("klein") and DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	while game.hud == null or game.hud.menu_layer == null:
		await process_frame
	var h = game.hud
	await process_frame
	await process_frame
	await _capture("hauptmenue")
	for section in ["west", "red", "shadow", "tutorial"]:
		var first: Button = _button(h.menu_layer, "Tutorial") if section == "tutorial" else h.menu_layer.find_child("Feldzug_" + section, true, false)
		if first == null or not first.is_visible_in_tree():
			push_error("Einstieg fehlt: " + section)
			quit(1)
			return
		await _click(first)
		var layer: Node = h.root.get_child(-1)
		var back := _button(layer, "Zurück")
		var prefix := "Tutorial " if section == "tutorial" else "Kapitel "
		var list: ScrollContainer = layer.find_child("KapitelListe", true, false)
		var chapters := list.find_children("*", "Button", true, false).filter(func(b): return prefix in b.text)
		if back == null or chapters.size() != (4 if section == "tutorial" else 7) or chapters[0].disabled:
			push_error("Kapitelwahl nach Klick unvollständig: " + section)
			quit(1)
			return
		if section == "shadow":
			await _capture("schattenfront")
		await _click(back)
	await _click(_button(h.menu_layer, "Freies Gefecht"))
	await _click(_button(h.menu_layer, "Karte und Tageszeit …"))
	var dialog: Control = h._map_layer
	if dialog == null:
		push_error("Kartenauswahl nicht erreichbar.")
		quit(1)
		return
	var preset: OptionButton = dialog.find_children("*", "OptionButton", true, false)[0]
	var meters := RegEx.new()
	meters.compile("\\b[0-9]+\\s*m\\b")
	for i in range(1, preset.item_count):
		if meters.search(preset.get_item_text(i)):
			push_error("Meterangabe in der Kartenliste.")
			quit(1)
			return
	preset.select(30)
	preset.item_selected.emit(30)
	var size_slider: HSlider = dialog.find_children("*", "HSlider", true, false)[0]
	if int(size_slider.value) != int(h._cfg.map.size) or meters.search(h._map_summary()):
		push_error("Kartengröße weicht von der Vorlage ab, oder die Zusammenfassung zeigt Meter.")
		quit(1)
		return
	await _capture("karte")
	size_slider.value = size_slider.max_value
	var labels := dialog.find_children("*", "Label", true, false)
	if preset.selected != 0 or not labels.any(func(l): return l.text == "Weitläufig") or labels.any(func(l): return meters.search(l.text) != null):
		push_error("Benutzerdefinierte Kartengröße hat eine falsche Anzeige.")
		quit(1)
		return
	await _click(_button(dialog, "Fertig"))
	if h._map_layer != null:
		push_error("Kartendialog nicht geschlossen.")
		quit(1)
		return
	await _click(_button(h.menu_layer, "Zurück"))
	await _click(h.menu_layer.find_child("Feldzug_shadow", true, false))
	var actions: Array = h.root.get_child(-1).find_children("*", "Button", true, false)
	var next: Button = actions.filter(func(b): return b.theme_type_variation == &"PrimaryButton").front()
	await _click(next)
	for frame in 600:
		if game.mission != null:
			break
		await process_frame
	if game.mission == null or game.mission.m.faction != "shadow":
		push_error("Der Kampagneneinstieg muss das nächste offene Kapitel der Schattenfront starten.")
		quit(1)
		return
	print("HAUPTMENÜ OK: drei Feldzüge, vier Tutorials, Kartengröße und Einstieg ins Schattenfront-Kapitel.")
	quit()
