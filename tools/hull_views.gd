extends "res://tools/fieldwork_motion.gd"
## Gleiches Fahrprofil und gleiche Kameraführung vor und nach dem Umbau.
## Jedes Bild integriert drei 60-Hz-Schritte. Die Schüsse kommen aus _do_burst.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const CLIPS := ["west_tank","red_heavy","shadow_tank"]
const LENGTH := 80
const STEP := DT/3.0
const SHOT := 54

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
	prefix = String(current_scene.args.get("prefix","wanne_"))
	var shell = load("res://scripts/projectile.gd")
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		seed(104)
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at+Vector3(1,0,-3.0))
		u.heading = 0.0
		u.visible = true
		var span: float = u.body.scale.x*(1.15 if id=="red_heavy" else (0.87 if id=="shadow_tank" else 1.0))
		var yaw := float({"red_heavy":0.44,"shadow_tank":-0.85}.get(id,0.0))
		var clip: bool = id in CLIPS and not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		var tweens: Array[Tween] = []
		var shots := 0
		for frame in range(-5,LENGTH):
			for tick in 3:
				var clock := frame*DT+tick*STEP
				game.time += STEP
				u.speed_now = u.def.speed*smoothstep(0.15,0.49,clock)*(1.0-smoothstep(1.48,1.64,clock))
				u.heading = -0.72*smoothstep(0.61,1.25,clock)
				var fwd := Vector3(sin(u.heading),0,cos(u.heading))
				u.position += fwd*u.speed_now*STEP
				u.position.y = game.terrain.ground_y(u.position.x,u.position.z)
				u.turret.rotation.y = yaw*smoothstep(1.95,2.50,clock)
				if frame==SHOT and tick==0:
					u._fire_at(u.position+u.turret.global_basis.z.normalized()*16.0)
				if u.burst_left>0:
					var before: int = u.burst_left
					u._do_burst(STEP)
					if u.burst_left<before:
						var tube = u.model.barrel if shots==0 else u.model.second_barrel
						var recoil: Tween = tube.get_meta("recoil")
						recoil.pause()
						tweens.append(recoil)
						shots += 1
				for tween in tweens:
					if tween.is_valid():
						tween.custom_step(STEP)
				u._animate(STEP)
				# Nur bereits abgeschossene Granaten fortbewegen, ohne KI und Spielbefehle.
				if shots>0:
					game.running = true
					for child in game.fx_root.get_children():
						if child.get_script()==shell and not child.is_queued_for_deletion():
							child._physics_process(STEP)
					game.running = false
			view(u.position+Vector3(0,1.12*span,0)+u.global_basis.z*0.68*span,9.65*span,1.06+u.heading*0.55,-10)
			await process_frame
			if frame<0 or (not clip and frame!=35):
				continue
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if frame in [9,20,35,57,60]:
				var still := img.duplicate() as Image
				still.resize(1100,647,Image.INTERPOLATE_LANCZOS)
				check(still.save_png("res://.godot/%s%s_%d.png" % [prefix,id,frame])==OK,id)
			if clip:
				img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				_write_frame(file,img)
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		check(shots==u.weapon.burst,id+" Schusszahl")
		print("WANNE ",id," Schüsse ",shots," Fehler ",errors)
		game.remove_object(u)
		u.queue_free()
		game.time += 26.0
		await process_frame
	quit(1 if errors else 0)
