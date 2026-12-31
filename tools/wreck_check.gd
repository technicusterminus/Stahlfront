extends "res://tools/armor_check.gd"
## Echte MultiMesh-Daten brauchen einen Grafiktreiber. Auch die zeitversetzten
## Ereignisse, die ruhende Kette und das Entfernen der Teile prüfen.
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
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	view(at,16.0,1.14,-28)
	await process_frame
	for id in VEHICLES:
		for side in 2:
			var f: String = id.get_slice("_",0)
			var enemy := "red" if f=="west" else "west"
			var u = game.spawn_unit(id,owners[f],at)
			var src = game.spawn_unit(enemy+"_inf",owners[enemy],at+Vector3.RIGHT*6)
			u.heading = 1.87 if side==0 else -0.65
			u._animate(0.03)
			u.visible = true
			u.shield = 0.0
			src.position = u.position+(u.basis.x*5+u.basis.z*3)*(side*2-1)
			var body: Node3D = u.body
			var before := _links(u,1-side)
			var label := "%s/%d " % [id,side]
			u.take_damage(0.58*u.max_hp,src.owner_id,src)
			u.take_damage(0.90*u.max_hp,src.owner_id,src)
			var w = body.get_node_or_null("TankWreck")
			check(w!=null,label+"Wrack fehlt")
			if w==null:
				quit(1)
				return
			check(w.side==side and w.chain.side==side,label+"Trefferseite")
			check(w.chain.indices.size()>=12 and w.chain.indices.size()<before.size()/2,label+"Kettenlänge")
			check(w.flights.size()>=2 and w.flights.size()<=4,label+"Schürzen")
			check(get_node_count_in_group("tank_crew")==2,label+"Besatzung")
			check(body.is_in_group("hot_wreck") and not u.alive,label+"Brand")
			var launch: Vector3 = w.flights[0].node.global_position
			var points: PackedVector3Array = w.chain.points.duplicate()
			# Der Abschuss selbst kann dem Schützen durch Beförderung HP geben.
			# Den Nachbrand separat messen, direkt neben der Wanne.
			src.position = at+Vector3.RIGHT*1.6
			var hp: float = src.hp
			var state: int = game.rng.state
			for i in 8:
				w._process(0.05)
			check(w.blasts==0 and w.flights[0].node.global_position.y>launch.y+0.45,label+"Flug")
			var swing := 0.0
			for i in points.size():
				swing = maxf(swing,(w.chain.points[i]-points[i]).dot(w.outward))
			check(swing>0.38,label+"Kette hebt nicht ab")
			for i in 66:
				w._process(0.05)
			check(not w.is_processing() and not w.top_level,label+"Nachlauf")
			check(w.blasts==(2 if id=="red_heavy" else 1),label+"Nachzündung")
			check((w.turret.get_parent()==w)==(id in ["red_tank","red_heavy"]),label+"Turmsitz")
			check(state==game.rng.state,label+"Simulationszufall")
			check(src.hp==hp,label+"Schaden bei Nachzündung")
			for part in w.flights:
				var p: Vector3 = part.node.global_position
				var diff: float = p.y-game.terrain.ground_y(p.x,p.z)-part.clearance
				check(part.settled and part.impacts>0 and absf(diff)<0.02,label+"Boden "+str(diff))
			var other := _links(u,1-side)
			var moved := _links(u,side)
			var max_error := 0.0
			for i in before.size():
				check(other[i].is_equal_approx(before[i]),label+"Gegenseite")
			for i in w.chain.indices.size():
				var p: Vector3 = w.chain.points[i]
				var q: Vector3 = w.chain.points[i+1]
				max_error = maxf(max_error,absf(p.distance_to(q)-w.chain.pitch))
				var pose: Transform3D = w.chain.view.global_transform*moved[w.chain.indices[i]%moved.size()]
				check(pose.origin.distance_to((p+q)*0.5)<0.01,label+"Glied")
				check(absf(p.y-game.terrain.ground_y(p.x,p.z)-0.078*w.sc)<0.025,label+"Kettenauflage")
			check(max_error<0.035,label+"Bolzenabstand")
			print("WRACK ",label,"Glieder ",points.size()-1," Ausschlag ",snappedf(swing,0.01),
				" Längenfehler ",snappedf(max_error,0.0001)," Fehler ",errors)
			game.remove_object(src)
			src.queue_free()
			if id==VEHICLES.back() and side==1:
				Engine.time_scale = 6.0
				await create_timer(16.0).timeout
				check(is_instance_valid(body) and body.is_in_group("hot_wreck"),label+"Brenndauer")
				await create_timer(16.0).timeout
				check(not is_instance_valid(body) and not is_instance_valid(w),label+"Ablauf")
				Engine.time_scale = 1.0
			for piece in game.fx_root.get_children():
				piece.queue_free()
			game.time += 32.0
			game.field_cover.expire(game.time)
			await process_frame
			check(not is_instance_valid(w) and get_node_count_in_group("loose_panel")==0,label+"Abbau")
	await _salvo(at,owners)
	quit(1 if errors else 0)

# Alle Abschüsse im selben Bild, ohne direkten Aufruf von _process.
# Auch die vereinfachte Darstellung nach Erreichen des Limits muss Deckung geben.
func _salvo(at: Vector3,owners: Dictionary) -> void:
	var limit: int = load("res://scripts/battle_debris.gd").MAX_FIRES
	var bodies := []
	view(at,38.0,0.2,-50)
	for i in limit+1:
		var id: String = VEHICLES[i%VEHICLES.size()]
		var point := at+Vector3((i%4-1.5)*7.0,0,(floori(i/4.0)-1)*7.0)
		point.y = game.terrain.ground_y(point.x,point.z)
		var tank = game.spawn_unit(id,owners[id.get_slice("_",0)],point)
		tank.heading = i*0.57
		tank._animate(0.03)
		tank.visible = true
		var body: Node3D = tank.body
		bodies.append(body)
		var cell: Vector2i = game.world_to_cell(tank.position)
		tank.die(-1,null)
		check(game.field_cover.wrecks.has(cell),id+" Wrackdeckung")
		check(body.has_node("TankWreck")==(i<limit),id+" Detaillimit")
	check(get_node_count_in_group("hot_wreck")==limit,"Brandlimit")
	Engine.time_scale = 2.0
	await create_timer(4.0).timeout
	Engine.time_scale = 1.0
	for i in limit:
		var w = bodies[i].get_node_or_null("TankWreck")
		check(w!=null and w.blasts>0 and not w.is_processing(),"Salve %d" % i)
		if w!=null:
			for piece in w.flights:
				check(piece.settled,"Trümmer schweben %d" % i)
	for piece in game.fx_root.get_children():
		piece.queue_free()
	await process_frame
	check(get_node_count_in_group("hot_wreck")==0 and get_node_count_in_group("loose_panel")==0,"Reste")
	print("SALVE ",limit+1," Panzer, ",limit," detailliert, Fehler ",errors)
