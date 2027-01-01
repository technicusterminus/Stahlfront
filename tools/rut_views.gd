extends "res://tools/fieldwork_motion.gd"
## Drei feste Fahrbahnen auf derselben Karte. Nur die Uhr springt für die letzte Ansicht.
const STEP := DT/3.0
const LENGTH := 72

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.daynight.configure(15.5,0.0)
	game.rng.seed = 41
	game.spectator = true
	game.time = 10.0
	game.rain = 0.94
	game.set_rain(game.rain)
	# Bei beiden Versionen keine Regentropfen zwischen Kamera und Laufwerk.
	current_scene.get_node("Weather").hide()
	prefix = String(current_scene.args.get("prefix","spuren_"))
	var p: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	var lanes := {"west_tank":0.0,"red_heavy":-12.0,"shadow_tank":12.0}
	for id in lanes:
		var pid: int = game.add_player(id.get_slice("_",0),false,at).id
		if current_scene.args.has("only") and not id.contains(current_scene.args.only):
			continue
		seed(134)
		var pos: Vector3 = at+Vector3(lanes[id],0,-7.0)
		var u = game.spawn_unit(id,pid,pos)
		u.heading = 0.0
		u.rotation.y = 0.0
		u.visible = true
		var clip: bool = not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		var low := 0.0
		var paved := 0
		for i in range(-10,LENGTH+1):
			if i==LENGTH:
				game.time += 60.0
				view(u.position+Vector3(0,0,-5.7),10.7,2.77,-47)
				for k in 6:
					await process_frame
			else:
				for tick in 3:
					game.time += STEP
					game.refresh_unit_index(STEP)
					var turn := 0.64*smoothstep(20,62,i) if id=="shadow_tank" else 0.0
					u.want = Vector3(sin(turn),0,cos(turn))*4.2 if i>=0 else Vector3.ZERO
					u._integrate(STEP)
					u._animate(STEP)
					low = minf(low,u.body.position.y)
					paved += int(game.on_road(u.position))
				match id:
					"red_heavy":
						view(u.position+Vector3(0,1.53,0.12),13.3,1.95,-10)
					"west_tank":
						view(u.position+Vector3(0,0.77,-2.36),12.8,2.50,-26)
					_:
						view(u.position+Vector3(-1.3,0.8,-2.35),13.1,3.10,-38)
				await process_frame
			if i<0:
				continue
			await RenderingServer.frame_post_draw
			if clip or i in [3,42,67,LENGTH]:
				var img := root.get_texture().get_image()
				if i in [3,42,67,LENGTH]:
					var still := img.duplicate() as Image
					still.resize(1100,647,Image.INTERPOLATE_LANCZOS)
					check(still.save_png("res://.godot/%s%s_%d.png" % [prefix,id,i])==OK,id)
				if clip and i<LENGTH:
					img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
					img.convert(Image.FORMAT_RGB8)
					_write_frame(file,img)
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		var track = u.model.hull_motion._track
		print("SPUR ",id," Start ",pos," Ende ",u.position," Strasse ",paved," tief ",low," Breite ",u.model.track_belt.belt_w if u.model.has("track_belt") else 0.55," Massstab ",u.body.scale.x," Kontakt ",track.springs[0].x," Fehler ",errors)
		game.remove_object(u)
		u.queue_free()
		await process_frame
	quit(1 if errors else 0)
