extends "res://tools/graphics_smoke.gd"
## Echte Gebäude, tödliche Treffer aus allen Himmelsrichtungen, Wiederaufbau.
var center: Vector2i
var owners := {}
var checked := 0
var landed := 0
var designs := {}

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	center = game.world_to_cell(Vector3(start.x,0,start.y))
	var at: Vector3 = game.cell_center(center)
	view(at,24,0.65,-27)
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	var defs = root.get_node("Defs")
	for d in defs.buildings.values():
		var count := 4 if d.role in ["hq","factory"] else 1
		for i in count:
			await _strike(d,i)
	check(checked==defs.buildings.size()+18,"Anzahl Gebäude und Richtungen")
	check(designs.size()==defs.buildings.size(),"Getrennte Ruinenmodelle")
	print("EINSTURZ ",checked," Treffer, ",designs.size()," Modelle, ",landed," Landungen, Fehler ",errors)
	quit(1 if errors else 0)

func _strike(d: Dictionary,side: int) -> void:
	var label := "%s/%d " % [d.id,side]
	var enemy := "red" if d.faction=="west" else "west"
	var b = game.spawn_building(d.id,owners[d.faction],center,true)
	b.visible = true
	var gate: Node3D = b.body.get_node("Entrance")
	check(gate.get_child_count()==int({"west":0,"red":2,"shadow":1}[d.faction]),label+"Stoff am Eingang")
	var direction: Vector3 = [Vector3.BACK,Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT][side]
	var src = game.spawn_unit(enemy+"_inf",owners[enemy],b.to_global(direction*12))
	var cells: Array = b.cells.duplicate()
	b.take_damage(b.max_hp*1.1,src.owner_id,src)
	var w = get_first_node_in_group("building_ruin")
	check(w!=null and w.joints.size()==6,label+"Abschnitte")
	if w==null or w.joints.size()!=6:
		quit(1)
		return
	w.set_process(false)
	check(w.sections.is_ancestor_of(gate),label+"Tor folgt dem Einsturz")
	check(not b.alive and game.buildings.is_empty(),label+"Gebäudeliste")
	check(cells.all(func(c): return game.is_free(c)),label+"Bauplatz")
	check(w.front.is_equal_approx(direction),label+"Trefferrichtung")
	var remnant := w.find_child("Remains",true,false) as MeshInstance3D
	check(remnant!=null and remnant.mesh.get_surface_count()==1,label+"Ruine")
	if remnant!=null:
		if side==0:
			designs[remnant.mesh.get_instance_id()] = true
		check(remnant.mesh.get_aabb().size.y>2.0,label+"Silhouette")
	var hp: float = src.hp
	var state: int = game.rng.state
	var initial: int = w.flights.size()
	w._process(0.20)
	check(not w.joints[0].basis.is_equal_approx(Basis.IDENTITY),label+"Front kippt")
	check(w.joints[1].basis.is_equal_approx(Basis.IDENTITY),label+"Rückwand hält")
	for i in 9:
		w._process(0.1)
	check(w.joints[4].basis.y.dot(w.right)<0.0 and w.joints[5].basis.y.dot(w.right)>0.0,label+"Dach knickt ein")
	for i in 13:
		w._process(0.1)
	check(w.impacts==63 and w.flights.size()>initial and initial>=4,label+"Bruchfolge")
	check(state==game.rng.state and src.hp==hp,label+"Nachschaden oder Simulationszufall")
	await process_frame
	check(not is_instance_valid(w.sections),label+"Abbau der Segmente")
	for i in 18:
		w._process(0.1)
	for flight in w.flights:
		var p: Vector3 = flight.node.global_position
		var h: float = game.terrain.ground_y(p.x,p.z)+flight.clearance
		check(flight.settled and flight.impacts>0 and absf(p.y-h)<0.02,label+"Bodenkontakt")
		landed += int(flight.settled)
	# Neuer Bau räumt nur die überlappende Ruine weg.
	var next = game.spawn_building(d.id,owners[d.faction],center,false)
	check(w.is_queued_for_deletion(),label+"Wiederaufbau")
	next._remove(false)
	game.remove_object(src)
	src.queue_free()
	for node in game.fx_root.get_children():
		node.queue_free()
	await process_frame
	check(not is_instance_valid(w) and get_node_count_in_group("building_ruin")==0,label+"Reste")
	checked += 1
	print("BRUCH ",label,"Fehler ",errors)
