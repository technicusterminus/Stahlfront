extends "res://tools/fieldwork_motion.gd"
## Kontrollierte Abschüsse der echten Spielmodelle bei --fixed-fps 20.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const CLIPS := ["west_tank","red_heavy","shadow_tank"]
const LENGTH := 64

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
	prefix = String(current_scene.args.get("prefix","wrack_"))
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		seed(104)
		var f: String = id.get_slice("_",0)
		var enemy := "red" if f=="west" else "west"
		var u = game.spawn_unit(id,owners[f],at)
		var src = game.spawn_unit(enemy+"_tank",owners[enemy],at+Vector3(12,0,5))
		src.visible = false
		u.heading = 0
		u._animate(0.03)
		u.turret.rotation.y = -0.18
		u.visible = true
		u.shield = 0.0
		u.last_hit_type = "shell"
		var span: float = u.body.scale.x*(1.12 if id=="red_heavy" else (0.92 if id=="shadow_tank" else 1.0))
		view(at+Vector3(0.78,1.42,0.28)*span,12.7*span,1.06,-21)
		for warm in 7:
			await process_frame
		check(is_equal_approx(root.get_process_delta_time(),DT),"Aufnahme braucht --fixed-fps 20")
		var clip: bool = id in CLIPS and not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		var wreck: Node3D = u.body
		for i in LENGTH:
			game.time += DT
			if i==1:
				u.take_damage(0.31*u.max_hp,src.owner_id,src)
			if i==6:
				seed(610+VEHICLES.find(id))
				u.take_damage(0.86*u.max_hp,src.owner_id,src)
				check(wreck.has_node("TankWreck"),id+" Zerstörungsphysik")
			await RenderingServer.frame_post_draw
			if clip or i in [13,18,23,56]:
				var img := root.get_texture().get_image()
				if i in [13,18,23,56]:
					var still := img.duplicate() as Image
					still.resize(1100,647,Image.INTERPOLATE_LANCZOS)
					check(still.save_png("res://.godot/%s%s_%d.png" % [prefix,id,i])==OK,id)
				if clip:
					img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
					img.convert(Image.FORMAT_RGB8)
					_write_frame(file,img)
			await process_frame
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		check(is_instance_valid(wreck) and wreck.is_in_group("hot_wreck"),id+" Wrack")
		print("WRACK ",id," Fehler ",errors)
		game.remove_object(src)
		src.queue_free()
		for piece in game.fx_root.get_children():
			piece.queue_free()
		game.time += 32.0
		game.field_cover.expire(game.time)
		await process_frame
	quit(1 if errors else 0)
