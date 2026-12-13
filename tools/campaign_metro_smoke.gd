extends SceneTree
## --mission=c7|r7|s7. Optional --bild für den unsichtbaren Bildtest.
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _shot(id: String) -> void:
	if DisplayServer.get_name() == "headless" or not current_scene.args.has("bild"):
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(960, roundi(960.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	_check(img.save_png("res://.godot/metro_%s.png" % id) == OK, "Bild konnte nicht gespeichert werden.")

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	for frame in 300:
		await process_frame
		if game.mission != null and game.mission._briefing != null:
			break
	var r = game.mission
	if r == null or r._metro == null or r._briefing == null:
		push_error("Besprechung und Metro-Kulisse erwartet.")
		quit(1)
		return
	var id: String = r.m.id
	for i in 6:
		await process_frame
	await _shot(id + "_brief")
	_check(r._metro.sites.size() == (2 if id == "s7" else 3), "Falsche Anzahl Schauplätze.")
	if errors:
		quit(1)
		return
	for site in r._metro.sites:
		print("ORT ", id, " ", site.node.position, " trocken=", r._dry(site.node.position))
		if not str(site.post.at[0]).begins_with("site:"):
			_check(r._dry(site.node.position), "Schauplatz steht im Wasser oder auf einer gesperrten Zelle.")
	r._start_mission()
	Engine.time_scale = 4.0
	var cut := false
	while r._cine and r._cine_t < 100:
		await process_frame
		if r._current_line.get("cam", {}).get("at") == r.m.metro_scene:
			cut = true
			break
	_check(cut, "Schnitt auf den Einsatzort fehlt.")
	if cut:
		Engine.time_scale = 1.0
		await create_timer(0.7).timeout
		_check(r._metro.sites.all(func(s): return s.node.visible and not s.ring.visible), "Kulisse im Film fehlt oder zeigt Zielkreise.")
		_check(game.flat_dist(game.cam.position, r._pos(r.m.metro_scene)) < 2, "Kamera verfehlt den Schauplatz.")
		await _shot(id + "_film")
		r._end_cine()
	_check(r.started and r._metro.sites.all(func(s): return not s.node.visible), "Schauplatz vor Auftrag sichtbar.")
	# Nur Anzeigeprobe. Die vollständigen Partien durchlaufen alle Ziele regulär.
	for o in r._objs:
		r.done[o.id] = true
		if o.id == "final_east":
			for action in o.done:
				if action.do == "reveal":
					r._do(action)
			game.update_fog()
			break
	r._refresh_objectives()
	var first: Dictionary = r._metro.sites.front()
	_check(first.node.visible and first.ring.visible, "Aktive Station unsichtbar.")
	_check(r._metro.sites.back().node.visible == (id != "s7"), "Zweiter Kontakt zu früh oder letzte Station fehlt.")
	game.cam.look_at_pos(first.node.position)
	game.cam.dist_target = 57.0
	for i in 12:
		await process_frame
	await _shot(id + "_spiel")
	if id == "c7":
		r.done.pickup_0 = true
		r.done.pickup_2 = true
	r._show_end(true, "")
	var expected: String = load("res://scripts/campaign_chronicle.gd").conclusion(r)
	var captions: Array = r._layer.find_children("*", "Label", true, false)
	_check(captions.any(func(l): return l.text == expected and l.is_visible_in_tree()), "Abschluss der Chronik fehlt.")
	print("METRO ", id, " Fehler ", errors)
	quit(1 if errors else 0)
