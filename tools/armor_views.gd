extends "res://tools/graphics_smoke.gd"
## Derselbe Kamerastand, dieselbe Tageszeit und derselbe Schaden auf beiden Ständen.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.spectator = true
	game.time = 10.0
	prefix = String(current_scene.args.get("prefix",prefix))
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,at).id
		seed(104)
		var tank = game.spawn_unit(f+"_tank",pid,at)
		tank._animate(0.03)
		view(at+Vector3.UP*1.1,10.6,0.96,-16)
		for i in 12:
			await process_frame
		await shot(f+"_tank")
		view(at+Vector3.UP*0.72,8.0,1.30,-7)
		tank.hp = tank.max_hp*0.18
		tank._update_damage_fx()
		for i in 9:
			await process_frame
		await shot(f+"_track")
		game.remove_object(tank)
		tank.queue_free()
		await process_frame
		seed(342)
		var squad := []
		for i in 3:
			var u = game.spawn_unit(f+["_inf","_at","_medic"][i],pid,at+Vector3((i-1)*1.62,0,0))
			u.heading = [0.46,-0.36,-1.03][i]
			u._apply_position(u.position)
			u._animate(0.03)
			squad.append(u)
		view(at+Vector3.UP*1.22,7.15,0.13,-6)
		for i in 12:
			await process_frame
		await shot(f+"_foot")
		for u in squad:
			game.remove_object(u)
			u.queue_free()
		await process_frame
	print("PANZER Bilder fertig, Fehler ",errors)
	quit(errors)
