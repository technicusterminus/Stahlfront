extends "res://tools/graphics_smoke.gd"
## Vergleich mit festem Blickwinkel und festen Auslösezeitpunkten.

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
	var west: int = game.add_player("west",false,at).id
	var red: int = game.add_player("red",false,at).id
	var shadow: int = game.add_player("shadow",false,at).id
	var patient = game.spawn_unit("west_inf",west,at)
	var helper = game.spawn_unit("west_medic",west,at+Vector3.RIGHT*1.6)
	var tank = game.spawn_unit("west_tank",west,at+Vector3(4,0,-4))
	var enemy = game.spawn_unit("red_inf",red,at+Vector3(4,0,-16))
	view(at+Vector3(2.1,0.95,0),8.4,-0.23,-14)
	for i in 8:
		await process_frame
	game.refresh_unit_index()
	game.apply_damage(patient,patient.max_hp*0.71,"bullet",red,enemy)
	for i in 37:
		game.running = true
		game.time += 1.0/30
		game.refresh_unit_index(1.0/30)
		for u in [patient,helper]:
			u._physics_process(1.0/30)
		game.running = false
		await process_frame
	print("BERGUNG ",patient.position-at," ",helper.position-at," ",patient.model.anim.current_animation," ",helper.model.anim.current_animation)
	check(patient.model.anim.current_animation=="field/Dragged" and helper.model.anim.current_animation=="field/Pull","Bergung")
	check(not helper._infantry_detail._stowed.is_empty(),"Hände frei")
	await shot("rescue")
	helper.cmd_stop()
	for u in [patient,helper,tank,enemy]:
		game.remove_object(u)
		u.queue_free()
	await process_frame
	var line := []
	for i in 4:
		var u = game.spawn_unit("shadow_inf",shadow,at+Vector3((i-1.5)*2.1,0,absf(i-1.5)-0.3))
		u.heading = -0.75+i*0.37
		u._apply_position(u.position)
		line.append(u)
	view(at+Vector3(0,1.0,0),12.8,-0.32,-15)
	for i in 8:
		await process_frame
	game.refresh_unit_index()
	load("res://scripts/fx.gd").explosion(at+Vector3(-3.2,0,-3.6),1.6)
	for i in 16:
		game.time += 1.0/30
		for u in line:
			u._animate(1.0/30)
		await process_frame
	print("DRUCKWELLE ",line.map(func(u): return u.model.anim.current_animation))
	check(line[0].model.anim.current_animation=="field/Dive" and line[3].model.anim.current_animation=="field/Brace","Druckwelle")
	await shot("blast")
	for u in line:
		game.remove_object(u)
		u.queue_free()
	await process_frame
	at += Vector3.BACK*14.0
	at.y = game.terrain.ground_y(at.x,at.z)
	var vehicle = game.spawn_unit("red_tank",red,at)
	vehicle.heading = 0.3
	vehicle._animate(0.03)
	view(at+Vector3.UP*1.15,16.0,0.22,-16)
	for i in 8:
		await process_frame
	game.refresh_unit_index()
	vehicle.die(west,null)
	for i in 44:
		game.time += 1.0/30
		await process_frame
		if i==28:
			await shot("hatch")
	await shot("crew")
	for id in ["west_tank","shadow_tank"]:
		var more = game.spawn_unit(id,west if id=="west_tank" else shadow,at)
		more.die(red,null)
	var crew := get_nodes_in_group("tank_crew")
	check(crew.size()==6 and game.units.is_empty(),"Besatzungen aller Parteien")
	for actor in crew:
		check(actor.player.get_meta("formation")._stowed.size()>0,"Unbewaffnete Besatzung")
		actor._process(6.0)
	await process_frame
	check(get_node_count_in_group("tank_crew")==0,"Flucht abgeschlossen")
	# Die Übersicht benutzt eine gemeinsame Animationstextur. Auch hier
	# muss die Haltung nach einem Kamerasprung sichtbar bleiben.
	await _overview(at+Vector3.LEFT*13.0,west,red)
	print("BESATZUNG ",crew.size()," Fehler ",errors)
	quit(errors)

func _overview(at: Vector3, west: int, red: int) -> void:
	var group := []
	for i in 12:
		var u = game.spawn_unit("west_inf",west,at+Vector3((i%4-1.5)*2.65,0,(i/4-1)*2.9))
		u.heading = PI
		u._apply_position(u.position)
		group.append(u)
	var wreck = game.spawn_unit("red_tank",red,at+Vector3(0,0,-10))
	view(at+Vector3.FORWARD*4.0,37.0,0.44,-44)
	for i in 9:
		await process_frame
	game.refresh_unit_index()
	wreck.die(west,null)
	for i in 44:
		if i==28:
			load("res://scripts/fx.gd").explosion(at+Vector3.LEFT*5,1.6)
		game.time += 1.0/30
		for u in group:
			u._animate(1.0/30)
		await process_frame
	check(group[4]._infantry_detail.visible and group[4].model.anim.current_animation=="field/Dive","Übersicht Deckung")
	check(group[6]._infantry_detail.visible and group[6].model.anim.current_animation=="field/Brace","Übersicht Schutz")
	await shot("overview")
