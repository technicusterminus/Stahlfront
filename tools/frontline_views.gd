extends "res://tools/graphics_smoke.gd"
## Reproduzierbare Platzvergabe, Beschuss und Wrack nach 16 Sekunden. --fixed-fps 30
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(16.0,0.0)
	game.rng.seed = 41
	game.spectator = true
	prefix = current_scene.args.get("prefix",prefix)
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	at.y = game.terrain.ground_y(at.x,at.z)
	var squads := []
	for pid in 3:
		var faction: String = ["west","red","shadow"][pid]
		game.add_player(faction,false,at)
		var squad := []
		var goal := at+Vector3((pid-1)*11,0,0)
		for j in 12:
			squad.append(game.spawn_unit(faction+"_inf",pid,goal+Vector3((j%4-1.5)*2,0,-12-j/4*2)))
		game.lockstep.me = pid
		game.ctrl._formation_move(squad,goal,true)
		var cells := {}
		for unit in squad:
			var cell: Vector2i = game.world_to_cell(unit.dest)
			check(not cells.has(cell) and game.is_free(cell),faction+" freier Platz")
			cells[cell] = true
			unit.place_at(unit.dest)
			unit.cmd_stop()
		squad.sort_custom(func(a,b): return a.position.z>b.position.z)
		squads.append(squad)
	game.lockstep.me = 0
	var tank = game.spawn_unit("red_tank",1,at+Vector3(5,0,5))
	var gun = game.spawn_unit("west_tank",0,at+Vector3(0,0,22))
	game.refresh_unit_index()
	game.time = 10.0
	view(at+Vector3(0,0,-2.5),32.0,0.14,-42.0)
	for frame in 8:
		await process_frame
	await shot("marsch")
	view(at+Vector3(0,0.85,-0.6),13.5,0.4,-16.0)
	for frame in 6:
		await process_frame
	var wreck = tank.body
	tank.die(0,gun)
	for squad in squads:
		for i in [0,1,2,3,4]:
			var u = squad[i]
			u.last_hit_type = "shell" if i%2==0 else "bullet"
			u.take_damage(u.max_hp*(0.39 if i%2==0 else 0.73),0,gun)
		squad[6].last_hit_type = "shell"
		squad[6].die(0,gun)
	check(get_node_count_in_group("field_gear")==6,"Zwei Ausrüstungsteile pro Soldat")
	for tick in 970:
		game.time += 1.0/30.0
		if tick < 90:
			for u in game.units:
				if not u.is_vehicle:
					u._animate(1.0/30.0)
		if tick==4:
			view(at+Vector3(-11,1.0,-2.5),12.8,-0.46,-18.0)
		if tick==12:
			view(at+Vector3(0,0.85,-0.6),13.5,0.4,-16.0)
		if tick==16:
			view(at+Vector3(-11,0.66,-0.4),10.8,0.34,-19.0)
		if tick==24:
			view(at+Vector3(0,0.75,-1.0),10.0,-0.38,-14.0)
		if tick==40:
			view(at+Vector3(11,0.75,-1.0),11.8,0.25,-22.0)
		if tick==86:
			view(at+Vector3(1,0.8,-1.0),25.0,0.5,-21.0)
		if tick==458:
			view(at+Vector3(4,1.1,4),13.0,0.62,-14.0)
		await process_frame
		if tick in [9,13,21,31,44,89,480]:
			await shot("t"+str(tick))
		if tick==21:
			for squad in squads:
				var soldier = squad[0]
				var rig = soldier._infantry_detail._rig
				check(soldier.model.anim.current_animation=="field/Dive","Hinwerfen")
				check(rig.get_bone_global_pose(rig.find_bone("head")).origin.y<0.7,"Kopf in Deckung")
				check(squad[1].model.anim.current_animation=="field/Wounded","Verwundet")
		if tick==88:
			for squad in squads:
				check(squad[0].model.anim.current_animation=="Idle","Aufstehen")
				var hurt = squad[1]
				hurt.speed_now = 2.0
				hurt._animate(0.033)
				check(hurt.model.anim.current_animation=="field/Limp","Schonender Gang")
				hurt.speed_now = 0.0
				hurt._last_fire_t = game.time
				hurt._animate(0.033)
				check(hurt.model.anim.current_animation=="Shoot","Feuer erwidern")
				hurt.hp = hurt.max_hp
				hurt._last_fire_t = -99.0
				hurt._animate(0.033)
				check(hurt.model.anim.current_animation=="Idle","Genesung")
		if tick in [480,720]:
			game.field_cover.expire(game.time)
			check(game.field_cover.wrecks.is_empty(),"Deckung abgelaufen")
			check(get_node_count_in_group("field_gear")==0,"Ausrüstung entfernt")
			check(is_instance_valid(wreck),"Wrack bleibt liegen")
			if is_instance_valid(wreck):
				var burning: bool = wreck.find_children("*","GPUParticles3D",true,false).any(func(p): return p.emitting)
				check(burning==(tick==480),"Brandphase "+str(tick))
	check(not is_instance_valid(wreck),"Wrack entfernt")
	print("FRONT Fehler ",errors)
	quit(errors)
