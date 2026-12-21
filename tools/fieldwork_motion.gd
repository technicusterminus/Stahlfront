extends "res://tools/graphics_smoke.gd"
## Nahaufnahmen der tatsächlichen Motoren und der Höhenrichtung, stumm ohne Eingaben.
const WIDTH := 640
const HEIGHT := 376
const FRAMES := 48
const DT := 1.0/20.0

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in ["west_tank","red_heavy","shadow_tank"]:
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at)
		u._animate(DT)
		var k: float = u.body.scale.x
		var goal = null
		match id:
			"west_tank":
				view(at+Vector3(0,1.31,-1.89)*k,3.10*k,2.93,-53)
			"shadow_tank":
				view(at+Vector3(0,1.46,-1.69)*k,3.13*k,2.81,-18)
			"red_heavy":
				view(at+Vector3(0,2.01,1.54)*k,8.9*k,0.82,-13)
				goal = game.spawn_unit("west_tank",owners.west,at+Vector3(0,0,23))
				goal.position.y = at.y+7.0
		if goal==null:
			u.speed_now = u.def.speed
			for i in 200:
				u._animate_chassis(DT)
			u.speed_now = 0.0
		for i in 6:
			await process_frame
		var file := _open_clip(id)
		for frame in FRAMES:
			u.target = goal if frame>=7 and frame<29 else null
			u._animate_chassis(DT)
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			if frame in [0,2,24]:
				img.save_png("res://.godot/%s_%d.png" % [id,frame])
			_write_frame(file,img)
			await process_frame
		var bytes := file.get_position()
		file.seek(4)
		file.store_32(bytes-8)
		file.close()
		print("MECHANIK ",id," Bilder ",FRAMES," Bytes ",bytes)
		for obj in [u,goal]:
			if obj!=null:
				game.remove_object(obj)
				obj.queue_free()
		await process_frame
	quit(1 if errors else 0)

# Animiertes WebP mit vollständigen Einzelbildern aus dem Godot-Encoder.
func _open_clip(id: String) -> FileAccess:
	var file := FileAccess.open("res://.godot/fahrt_"+id+".webp",FileAccess.WRITE)
	file.store_string("RIFF")
	file.store_32(0)
	file.store_string("WEBPVP8X")
	file.store_32(10)
	file.store_32(2)
	_size(file)
	file.store_string("ANIM")
	file.store_32(6)
	file.store_32(0)
	file.store_16(0)
	return file

func _size(file: FileAccess) -> void:
	for value in [WIDTH-1,HEIGHT-1]:
		file.store_16(value)
		file.store_8(0)

func _write_frame(file: FileAccess,img: Image) -> void:
	var encoded := img.save_webp_to_buffer(true,0.90)
	var payload := encoded.slice(12)
	check(payload.slice(0,4).get_string_from_ascii()=="VP8 ","Unerwartetes WebP-Format")
	file.store_string("ANMF")
	file.store_32(16+payload.size())
	file.store_32(0)
	file.store_16(0)
	_size(file)
	file.store_16(roundi(DT*1000.0))
	file.store_8(0)
	file.store_8(2)
	file.store_buffer(payload)
