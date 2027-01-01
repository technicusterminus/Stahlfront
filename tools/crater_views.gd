extends "res://tools/fieldwork_motion.gd"
## Gleiches Feuer, gleiche Marschrichtung und Kamera, drei Bewegungsschritte je Bild.
const LENGTH := 72
const STEP := DT/3.0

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
	prefix = String(current_scene.args.get("prefix","krater_"))
	var p: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	game.powers._boom(at,4.2,false,8.0,1.0,"artillery",0)
	game.refresh_unit_index(STEP)
	Engine.time_scale = 12.0
	for k in 80:
		game.time += DT*12
		await process_frame
	Engine.time_scale = 1.0
	for id in ["west_tank","red_heavy","shadow_tank","shadow_inf"]:
		if current_scene.args.has("only") and not id.contains(current_scene.args.only):
			continue
		seed(134)
		var foot: bool = id.ends_with("_inf")
		var pos := at+Vector3(0.66,0,-6.8) if not foot else at+Vector3(3.2,0,0.5)
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],pos)
		u.heading = PI if foot else 0.0
		u.rotation.y = u.heading
		u.visible = true
		u.cd = 40
		var shooter = null
		if foot:
			shooter = game.spawn_unit("red_inf",owners.red,at+Vector3(2,0,-13))
			view(at+Vector3(1.0,0.53,0),10.0,0.30,-21)
		var clip: bool = not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		var floor_y := 0.0
		var high_y := 0.0
		var tilt := 0.0
		for i in range(-5,LENGTH):
			for tick in 3:
				game.time += STEP
				game.refresh_unit_index(STEP)
				if foot:
					if tick==0 and i in [6,33,49]:
						var hp: float = u.hp
						game.apply_damage(u,u.max_hp*0.32 if i==6 else 6.0,"bullet",owners.red,shooter)
						print("TREFFER ",i," Ziel ",u.cover_goal," Schaden ",hp-u.hp)
					game.running = true
					u._physics_process(STEP)
					game.running = false
				else:
					u.want = Vector3.BACK*3.75 if i>=0 else Vector3.ZERO
					u._integrate(STEP)
					u._animate(STEP)
				high_y = maxf(high_y,u.position.y-at.y)
				floor_y = minf(floor_y,u.position.y-at.y)
				tilt = maxf(tilt,absf(u.transform.basis.z.y))
			if not foot:
				var span: float = 1.15 if id=="red_heavy" else 1.0
				view(Vector3(u.position.x,at.y+0.90,u.position.z+0.42),9.2*span,1.29,-10.0)
			await process_frame
			if i<0:
				continue
			await RenderingServer.frame_post_draw
			if clip or i in [4,23,34,41,50,62]:
				var img := root.get_texture().get_image()
				if i in [4,23,34,41,50,62]:
					var still := img.duplicate() as Image
					still.resize(1100,647,Image.INTERPOLATE_LANCZOS)
					check(still.save_png("res://.godot/%s%s_%d.png" % [prefix,id,i])==OK,id)
				if clip:
					img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
					img.convert(Image.FORMAT_RGB8)
					_write_frame(file,img)
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		print("KRATER ",id," Ort ",u.position-at," y ",floor_y," bis ",high_y," Nick ",tilt," Fehler ",errors)
		for obj in [u,shooter]:
			if obj!=null:
				game.remove_object(obj)
				obj.queue_free()
		game.time += 26.0
		await process_frame
	quit(1 if errors else 0)
