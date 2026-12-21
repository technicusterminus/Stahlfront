extends "res://tools/graphics_smoke.gd"
## Gleiche Ausgangspositionen. Für den Vergleich direkt die errechneten Plätze zeigen.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.rng.seed = 41
	game.spectator = true
	prefix = current_scene.args.get("prefix",prefix)
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	at.y = game.terrain.ground_y(at.x,at.z)
	for pid in 3:
		var faction: String = ["west","red","shadow"][pid]
		game.add_player(faction,false,at)
		game.lockstep.me = pid
		var team := []
		for i in 6:
			var id := faction+("_tank" if i==3 else "_inf")
			if i==5:
				id = faction+"_medic"
			team.append(game.spawn_unit(id,pid,at+Vector3((i%3-1)*3,0,-13-i/3*4)))
		var tank = team[3]
		var medic = team[5]
		var patient = team[0]
		game.ctrl._formation_move(team.duplicate(),at,true)
		check(team.all(func(u): return u==tank or u.dest.z<tank.dest.z),faction+" Panzer vorn")
		for u in team:
			u.place_at(u.dest)
			u.cmd_stop()
		view(at+Vector3(0,0.6,-3.3),23.5,2.77,-37)
		for i in 8:
			await process_frame
		await shot(faction+"_march")
		patient.place_at(at+Vector3(-0.88,0,-3.6))
		medic.place_at(at+Vector3(0.88,0,-3.6))
		tank.place_at(at+Vector3(0,0,1.6))
		for i in [1,2,4]:
			team[i].place_at(at+Vector3((i-2.5)*3.3,0,-1.7))
		patient.hp = patient.max_hp*0.22
		game.time = 10.0
		game.refresh_unit_index()
		game.Squad.treat()
		check(is_equal_approx(patient.hp,patient.max_hp*0.25),faction+" Behandlung")
		medic._apply_position(medic.position)
		view(at+Vector3(0,1.05,-3.6),7.3,2.84,-11)
		for i in 16:
			game.time += 1.0/30.0
			if i==14:
				game.Squad.treat()
			for u in team:
				u._animate(1.0/30.0)
			await process_frame
		check(medic.model.anim.current_animation=="field/Aid",faction+" Sanitätshaltung")
		await shot(faction+"_aid")
		print("TRUPP ",faction," Radius ",tank.radius," HP ",patient.hp)
		for u in team:
			game.remove_object(u)
			u.queue_free()
		await process_frame
	print("TRUPP Fehler ",errors)
	quit(errors)
