extends "res://tools/graphics_smoke.gd"
## Echte Befehle, Bewegung, Schaden, Behandlung und Abbruchbedingungen.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.spectator = true
	var home: Vector2 = current_scene.starts_all[0]
	var cell: Vector2i = game.world_to_cell(Vector3(home.x,0,home.y))
	var at: Vector3 = game.cell_center(cell)
	var enemy: int = game.add_player("west",false,at).id
	var shooter = game.spawn_unit("west_inf",enemy,at+Vector3.BACK*10)
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,at).id
		game.lockstep.me = pid
		game.time = 10.0
		var b = game.spawn_building(f+"_barracks",pid,cell+Vector2i(-8,-2),true)
		check(b.queue_unit(f+"_medic")=="",f+" Ausbildung")
		check(game.hud._icon(f+"_medic").get_width()==128,f+" Symbol")
		var patient = game.spawn_unit(f+"_inf",pid,at)
		var helper = game.spawn_unit(f+"_inf",pid,at+Vector3.RIGHT*2)
		var tank = game.spawn_unit(f+"_tank",pid,at+Vector3.BACK*4)
		var medic = game.spawn_unit(f+"_medic",pid,at+Vector3.LEFT*2)
		var second = game.spawn_unit(f+"_medic",pid,at+Vector3.LEFT*3)
		var team := [patient,helper,tank,medic,second]
		game.refresh_unit_index()
		check(medic.body.find_child("MedicalPack",true,false)!=null and not medic.def.pair,f+" Rucksack und Einzelrekrutierung")
		shooter.place_at(at+Vector3.BACK*10)
		var hp: float = patient.hp
		game.apply_damage(patient,10.0,"bullet",enemy,shooter)
		check(is_equal_approx(hp-patient.hp,7.2),f+" Panzerschutz")
		shooter.place_at(at+Vector3.RIGHT*10)
		hp = patient.hp
		game.apply_damage(patient,10.0,"bullet",enemy,shooter)
		check(is_equal_approx(hp-patient.hp,10.0),f+" offene Flanke")
		medic.cmd_move(at+Vector3.LEFT*6)
		second.cmd_attack(shooter)
		game.apply_damage(patient,patient.max_hp*0.41,"bullet",enemy,shooter)
		check(patient.pinned and helper.target==shooter and helper.support_until>game.time,f+" Feuerschutz")
		check(medic.order=="move" and medic.target==null and second.order=="attack",f+" Befehlsvorrang")
		helper.cmd_stop()
		shooter.set_meta("truce",true)
		game.Squad.cover_fire(patient,shooter)
		check(helper.target==null,f+" Waffenruhe")
		shooter.remove_meta("truce")
		for u in team:
			u.cmd_stop()
		hp = patient.hp
		game.Squad.treat()
		check(patient.hp==hp,f+" keine Behandlung unter Beschuss")
		game.time += 5.0
		patient.pinned = false
		patient.suppress = 0.0
		helper.hp = helper.max_hp*0.7
		tank.hp = tank.max_hp*0.2
		game.Squad.treat()
		check(is_equal_approx(patient.hp-hp,patient.max_hp*0.03) and is_equal_approx(helper.hp,helper.max_hp*0.73),f+" Behandlung verteilt")
		check(is_equal_approx(tank.hp,tank.max_hp*0.2),f+" keine Fahrzeugreparatur")
		helper.hp = helper.max_hp
		hp = patient.hp
		game.Squad.treat()
		check(is_equal_approx(patient.hp-hp,patient.max_hp*0.03),f+" keine Doppelheilung")
		second.place_at(at+Vector3.RIGHT*10)
		medic.place_at(at+Vector3.RIGHT*4)
		game.refresh_unit_index()
		game.set_land_solid(cell+Vector2i.RIGHT,true)
		hp = patient.hp
		game.Squad.treat()
		check(patient.hp==hp,f+" keine Heilung durch eine Wand")
		game.set_land_solid(cell+Vector2i.RIGHT,false)
		game.remove_object(second)
		second.queue_free()
		team.erase(second)
		shooter.place_at(at+Vector3.BACK*55)
		for i in team.size():
			var u = team[i]
			u.place_at(at+Vector3((i-1.5)*3.0,0,-10))
			u.hp = u.max_hp
			u.set_meta("truce",true)
		game.ctrl._formation_move(team.duplicate(),at+Vector3.BACK*10,true)
		check(tank.path_wait==0 and patient.path_wait>0 and tank.march_speed==patient.march_speed,f+" Vorlauf und Marschtempo")
		var led := false
		for i in 720:
			game.running = true
			game.time += 1.0/60
			game.refresh_unit_index(1.0/60)
			for u in team:
				u._physics_process(1.0/60)
			game.running = false
			if i==180:
				led = team.all(func(u): return u==tank or u.position.z<tank.position.z)
			if i%30==0:
				await process_frame
		check(led,f+" Panzer führt unterwegs")
		check(team.all(func(u): return u.order=="idle" and game.flat_dist(u.position,u.dest)<3.0),f+" gemeinsame Ankunft")
		print("TRUPP ",f," Vorlauf ",led," Fehler ",errors)
		for u in team+[b]:
			game.remove_object(u)
			u.queue_free()
		await process_frame
	print("TRUPP Gesamtfehler ",errors)
	quit(errors)
