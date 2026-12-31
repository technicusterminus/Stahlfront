extends "res://tools/graphics_smoke.gd"
## Gleiches Licht, dieselben Richtungen und dieselben Treffer auf beiden Ständen.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES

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
	prefix = String(current_scene.args.get("prefix","treffer_"))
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
		var source = game.spawn_unit(enemy+"_tank",owners[enemy],at+Vector3.RIGHT*14)
		source.visible = false
		u.heading = 0.0
		u._animate(0.03)
		u.turret.rotation.y = 0.32
		u.visible = true
		u.shield = 0.0
		# Aufnahmen nach dem Aufblitzen, ohne den weißen Treffer-Overlay.
		u._hit_flash_t = game.time+10.0
		var span: float = u.body.scale.x*(1.15 if id=="red_heavy" else (0.87 if id=="shadow_tank" else 1.0))
		view(at+Vector3(0,1.12,0.25)*span,8.48*span,1.17,-12)
		for i in 6:
			await process_frame
		for hit in [Vector3(1,0.065,-0.23),Vector3(1,0.215,0.72),Vector3(0.21,0.19,1)]:
			source.position = at+u.basis*Vector3(hit.x,0,hit.z)*12
			u.take_damage(hit.y*u.max_hp,owners[enemy],source)
			await process_frame
		await _capture(id)
		source.position = at+u.basis*Vector3(1,0,0.15)*12
		u.take_damage(0.155*u.max_hp,owners[enemy],source)
		check(is_equal_approx(u.hp/u.max_hp,0.375),id+" Schaden")
		await _capture(id+"_heavy")
		view(u.turret.to_global(Vector3(-0.15,0.74,0.25)),4.36*span,-0.18,-10)
		await _capture(id+"_optic")
		print("TREFFER ",id," Fehler ",errors)
		for obj in [source,u]:
			game.remove_object(obj)
			obj.queue_free()
		game.time += 26.0
		await process_frame
	quit(1 if errors else 0)

func _capture(label: String) -> void:
	for i in 4:
		await process_frame
	await shot(label)
