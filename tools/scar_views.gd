extends "res://tools/fieldwork_motion.gd"
## Gleiches Kreuzsee-Gelände und identische Auslöser, auch für den Vergleich mit dem Vorgänger.
const LENGTH := 64

func _ground(x: float,z: float) -> Vector3:
	return Vector3(x,game.terrain.height_at(x,z),z)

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
	prefix = String(current_scene.args.get("prefix","spuren_"))
	var fx = load("res://scripts/fx.gd")
	var veg = load("res://scripts/vegetation.gd")
	check(game.terrain.seed_used==41 and game.terrain.SIZE==256,"Kreuzsee mit --seed=41")
	for id in ["zaun","wald","feld","brand"]:
		if current_scene.args.has("only") and current_scene.args.only != id:
			continue
		var at: Vector3
		match id:
			"zaun":
				at = Vector3(71.60641,4.597022,-34.30684)
				view(at+Vector3.UP*0.52,8.5,1.31,-22)
			"wald":
				at = _ground(-39,-89)
				view(at+Vector3(0,1.0,1.0),22.0,-0.27,-45)
			"feld":
				at = _ground(-78,80)
				view(at,16.0,0.32,-44)
			"brand":
				at = _ground(-91,94)
				view(at,21.5,0.02,-43)
		print("ORT ",id," ",at)
		for warm in 6:
			await process_frame
		check(is_equal_approx(root.get_process_delta_time(),DT),"Aufnahme braucht --fixed-fps 20")
		var clip: bool = id!="brand" and not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		seed(194)
		for i in LENGTH:
			game.time += DT
			if i==6:
				match id:
					"zaun":
						fx.explosion(at+Vector3(-0.9,0,0.7),1.6)
					"wald":
						var p := _ground(at.x-1.6,at.z-1.25)
						veg.knock_area(p,3.8)
						veg.ignite_area(p,6.8,3.8)
						fx.explosion(p,2.1)
					"feld":
						fx.explosion(_ground(at.x-3.9,at.z-0.8),1.6)
					"brand":
						for k in 4:
							var offset := (k-1.5)*2.1
							fx.fire_patch(_ground(at.x+offset,at.z+offset),4.0,9.0)
			if id=="feld":
				if i==13:
					fx.explosion(_ground(at.x,at.z+1.6),2.6)
				if i==21:
					fx.fire_patch(_ground(at.x+3.8,at.z-2.0),3.0,5.0)
			await RenderingServer.frame_post_draw
			if clip or i in [3,16,24,46]:
				var img := root.get_texture().get_image()
				if i in [3,16,24,46]:
					_still(img.duplicate(),id,str(i))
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
		Engine.time_scale = 20.0
		for frame in 60:
			game.time += DT*20.0
			await process_frame
		Engine.time_scale = 1.0
		for frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		_still(root.get_texture().get_image(),id,"late")
		print("SPUREN ",id," Fehler ",errors)
		await process_frame
	quit(1 if errors else 0)

func _still(img: Image,id: String,phase: String) -> void:
	img.resize(1100,647,Image.INTERPOLATE_LANCZOS)
	check(img.save_png("res://.godot/%s%s_%s.png" % [prefix,id,phase])==OK,id)
