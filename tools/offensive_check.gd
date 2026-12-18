extends "res://tools/graphics_smoke.gd"

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	for f in ["west","red","shadow"]:
		game.add_player(f,false,at)
	game.running = true
	game.time = 10.0
	var lead = game.spawn_unit("west_tank",0,at)
	var wing = game.spawn_unit("west_tank",0,at+Vector3.BACK*2)
	var close = game.spawn_unit("red_inf",1,at+Vector3.RIGHT*6)
	var far = game.spawn_unit("shadow_inf",2,at+Vector3.RIGHT*12)
	game.refresh_unit_index(0.03)
	lead.cmd_attack(far)
	wing.cmd_move(at+Vector3.RIGHT*15,true)
	wing._do_attackmove(0.1)
	check(wing.target==far,"Feuer auf direkt zugewiesenes Ziel bündeln")
	far._set_stealth(true)
	check(wing._precision_target(close)==close,"Tarnung respektieren")
	far._set_stealth(false)
	lead.order = "attackmove"
	var armor = game.spawn_unit("red_tank",1,at+Vector3.RIGHT*12)
	armor.hp *= 0.5
	lead.target = armor
	check(wing._precision_target(close)==armor,"Angeschlagenes Gruppenziel")
	armor.hp = 1
	check(wing._precision_target(close)==close,"Keine zweite Salve auf fast zerstörtes Fahrzeug")
	armor.hp = armor.max_hp*0.5
	close.target_marks[0] = game.time+3.0
	check(wing._precision_target(close)==close,"Miras Markierung nicht verdrängen")
	close.target_marks.clear()
	armor.set_meta("truce",true)
	check(wing._precision_target(close)==close,"Kein Feuer auf geschützte Ziele")
	armor.remove_meta("truce")
	var support = game.spawn_unit("west_tank",0,at+Vector3.FORWARD*3)
	support.order = "attackmove"
	support.target = armor
	armor.hp = 100.0
	game.refresh_unit_index(0.03)
	check(wing._precision_target(close)==close,"Zwei bereite Salven reichen gemeinsam")
	support.cd = 1.5
	check(wing._precision_target(close)==armor,"Nachladender Kamerad bindet keine Salve")
	support.burst_target = armor
	support.burst_left = 1
	check(wing._precision_target(close)==close,"Schuss aus laufender Salve mitzählen")
	support.burst_target = far
	check(wing._precision_target(close)==armor,"Laufende Salve auf anderes Ziel nicht mitzählen")
	support.burst_left = 0
	support.burst_target = null
	armor.hp = 50.0
	armor.shield = 40.0
	check(wing._precision_target(close)==armor,"Schild beim Bündeln berücksichtigen")
	armor.shield = 0.0
	armor.hp = armor.max_hp*0.5
	wing.cmd_attack(close)
	wing._do_attack(0.1)
	check(wing.target==close,"Direktbefehl bleibt erhalten")

	var tank = game.spawn_unit("red_tank",1,at+Vector3.RIGHT*15)
	game.refresh_unit_index(0.03)
	tank.cmd_move(at,true)
	tank.target = lead
	tank.cd = 1.0
	tank._do_attackmove(0.1)
	check(tank.want==Vector3.ZERO and tank.path.is_empty(),"Einzelner Panzer hält Abstand")
	for i in 4:
		game.spawn_unit("red_inf",1,tank.position+Vector3.BACK*(i+1))
	game.refresh_unit_index(0.03)
	game.time += 1.1
	tank.cmd_move(at,true)
	tank.target = lead
	tank.cd = 1.0
	tank._do_attackmove(0.1)
	check(tank.want.x<0 and not tank.path.is_empty(),"Durchbruch beim Nachladen")
	tank.want = Vector3.ZERO
	tank.cd = 0.0
	tank._do_attackmove(1.0)
	check(tank.burst_left>0 and tank.want==Vector3.ZERO,"Welle hält für die Salve")
	tank.pinned = true
	tank.want = Vector3.ZERO
	tank._do_attackmove(0.1)
	check(tank.want==Vector3.ZERO,"Kein Durchbruch bei Niederhaltung")
	tank.pinned = false
	tank.cd = 1.0
	tank.burst_left = 0
	tank.cmd_move(tank.position+Vector3.RIGHT*8,true)
	tank.target = lead
	tank._do_attackmove(0.1)
	check(tank.want==Vector3.ZERO,"Welle dreht einem nahen Gegner nicht den Rücken zu")

	var truck = game.spawn_unit("west_harv",0,at+Vector3.LEFT*10)
	for id in ["shadow_bike","shadow_tech"]:
		var raider = game.spawn_unit(id,2,at+Vector3.LEFT*4)
		game.refresh_unit_index(0.03)
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.march_to(at,false,true,0.0)
		raider.cd = 0.0
		raider._do_attackmove(1.0)
		check(raider.target==truck and raider.burst_left>0,id+" feuert auf Sammler")
		check(raider.want.length()>0 and raider.waypoints.size()==1,id+" behält Fluchtroute")
		raider.position = raider.dest
		raider.path = [raider.dest]
		raider._do_attackmove(0.03)
		check(raider.order=="move" and raider.dest==at,id+" zieht ab")
		raider.cmd_attack(lead)
		raider._do_attack(0.03)
		check(raider.target==lead,id+" verfolgt ein ausdrücklich zugewiesenes Ziel")
		raider.position = at+Vector3.LEFT*4
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.want = Vector3.ZERO
		game.refresh_unit_index(0.03)
		raider._do_attackmove(0.03)
		check(raider.target!=truck and raider.want==Vector3.ZERO,id+" kein Durchfahren ohne Ausfahrt")
		truck.set_meta("truce",true)
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.want = Vector3.ZERO
		raider._do_attackmove(0.03)
		check(raider.target!=null and raider.target!=truck and raider.want==Vector3.ZERO,id+" hält an der Front")
		truck.remove_meta("truce")
		var defenders := []
		for u in game.units:
			if u.owner_id!=2 and u!=truck:
				defenders.append(u)
				u.set_meta("truce",true)
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider._do_attackmove(0.03)
		check(raider.target==truck and raider.want.length()>0,id+" Überfall auf unbewachten Transport")
		var delivery = game.spawn_unit("west_harv",0,at+Vector3.LEFT*13)
		delivery.cargo = 100.0
		game.refresh_unit_index(0.03)
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.want = Vector3.ZERO
		raider._do_attackmove(0.03)
		check(raider.target==truck,id+" bleibt ohne Ausfahrt beim nahen Sammler")
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.march_to(at,false,true,0.0)
		raider._do_attackmove(0.03)
		check(raider.target==delivery and raider.want.length()>0,id+" fängt die laufende Lieferung ab")
		truck.cargo = 50.0
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.march_to(at,false,true,0.0)
		raider._do_attackmove(0.03)
		check(raider.target==truck,id+" wählt den näheren beladenen Sammler")
		truck.cargo = 0.0
		lead.remove_meta("truce")
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.march_to(at,false,true,0.0)
		raider._do_attackmove(0.03)
		check(raider.target==delivery and raider.want.length()>0,id+" Ausfahrt hat Vorrang")
		delivery.set_meta("truce",true)
		raider.cmd_move(at+Vector3.BACK*12,true)
		raider.march_to(at,false,true,0.0)
		raider._do_attackmove(0.03)
		check(raider.target==truck,id+" geschützte Lieferung bleibt verschont")
		delivery.position = at+Vector3.LEFT*50
		for u in defenders:
			u.remove_meta("truce")
	game.running = false
	print("OFFENSIVE Fehler ",errors)
	quit(errors)
