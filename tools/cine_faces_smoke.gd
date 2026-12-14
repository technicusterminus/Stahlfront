extends "res://tools/graphics_smoke.gd"
## --mission=s1 --missionauto --cine --bild
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	while game.mission == null:
		await process_frame
	var runner = game.mission
	runner.set_process(false)
	runner.set_physics_process(false)
	prefix = String(current_scene.args.get("prefix", prefix))
	var names := ["Mira Tanaka", "Dmitri Karpow", "Asha Karim"]
	var lines := ["Zu still. Keine Vögel. Kein Funk.",
		"Und die Hälfte hat zurückgebissen! Ich habe heute noch die Narbe von Berta, dem alten Kessel.",
		"Es fragt nur, wer bleibt und zuhört."]
	root.get_node("Audio").enabled = true
	runner.started = true
	for i in 3:
		var line := {"who":names[i], "col":[Color.SKY_BLUE,Color.SALMON,Color.AQUAMARINE][i],
			"text":lines[i], "secs":0.0}
		for live in [false, true]:
			runner._cine = live
			runner._radio_queue.clear()
			runner._radio_queue.append(line)
			runner._radio_left = 0.0
			runner._radio_panel.hide()
			runner._clear_face()
			runner._radio_tick(0.01)
			if live:
				check(runner._radio_queue.size() == 1, "Sprache vor dem ersten Bild")
				await RenderingServer.frame_post_draw
				await process_frame
				runner._radio_tick(0.01)
			check(runner._radio_queue.is_empty(), "Funkzeile hängt")
			runner._radio_panel.position.y = 112
			runner._radio_panel.visible = true
			runner._radio_panel.reset_size()
			for f in 5:
				await process_frame
			check(absf(runner._radio_panel.get_global_rect().get_center().x - root.get_visible_rect().size.x/2) < 1.0, "Funkfenster nicht mittig")
			check((runner._live_face != null) == live, names[i])
			var portrait = runner._portrait(runner.PORTRAITS[names[i]])
			check(portrait != null and runner._radio_pic.texture == portrait and runner._expression.active, "Gezeichnetes Funkporträt fehlt")
			check(runner._cine_closeup.visible == live, "Filmebene")
			if live and runner._live_face != null:
				check(runner._live_face.face_motion.indices.size() == 6, "Mimik fehlt")
				var peak := 0.0
				for frame in 90:
					await process_frame
					runner._radio_tick(0.016)
					peak = maxf(peak, runner._live_face.face_motion.voice.x)
					if peak > 0.08:
						break
				print(names[i], " Mundöffnung ", peak)
				check(peak > 0.01, "Keine Artikulation")
			await shot(("neu_" if live else "alt_") + ["mira","funke","asha"][i])
	runner._end_cine()
	check(runner._live_face == null and not runner._cine_closeup.visible, "Porträt nach Filmende aktiv")
	print("FILM Fehler ", errors)
	quit(errors)
