extends "res://tools/armor_check.gd"
## Die Bodenwelle ist schmaler als ein Radabstand und liegt unter genau einer
## Kette. Die Geometrie kommt aus dem normalen Einheitenbau.
class Ridge:
	var at := Vector3.ZERO
	var amplitude := 0.19
	var samples := 0

	func ground_y(x: float,z: float) -> float:
		samples += 1
		return at.y+amplitude*maxf(0.0,1.0-Vector2(x-at.x,z-at.z).length()/0.46)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	view(at+Vector3.UP,13.0,1.92,-18.0)
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at)
		u.visible = true
		var track = u.model.get("track_visual",u.model.get("track_belt"))
		check(track.springs.size()==2,id+" Federung auf beiden Seiten")
		for side in 2:
			_one_side(id,u,track,side)
		if DisplayServer.get_name()!="headless":
			_ejection(id,u,track)
		print("FEDERN ",id," Achsen ",track.springs[1].stations.size()," Fehler ",errors)
		game.remove_object(u)
		u.queue_free()
		await process_frame
	_clumps()
	print("FAHRWERK Gesamtfehler ",errors)
	quit(1 if errors else 0)

func _run_gear(u,t,ground,nearby := true) -> void:
	if u.model.has("track_visual"):
		t.advance(0.05,0.0,nearby,0.0,ground)
	else:
		t.advance(0.0,0.0,0.05,nearby,ground)

func _one_side(id: String,u,t,side: int) -> void:
	var spring = t.springs[side]
	var n: int = spring.stations.size()
	var expected := 7 if id in ["west_tank","west_laser","red_flame"] else 6
	check(n==expected,id+" Anzahl der Laufrollen")
	var axle := n>>1
	var hill := Ridge.new()
	var rest := _links(u,side)
	var start: Vector3 = u.position
	hill.at = t.to_global(Vector3(spring.x,0,spring.stations[axle]))
	_run_gear(u,t,hill,false)
	check(hill.samples==0,id+" keine Fernabfrage")
	for tick in 9:
		_run_gear(u,t,hill)
	var lift: float = spring.travel[axle]
	check(lift>0.11 and lift<=spring.COMPRESSION,id+" Einfedern")
	check(absf(spring.travel[axle-1])<0.001,id+" unabhängiges Nachbarrad")
	check(absf(t.springs[1-side].travel[axle])<0.001,id+" getrennte Seiten")
	check(u.position==start,id+" keine Verschiebung der Einheit")
	var queries := hill.samples
	_run_gear(u,t,hill)
	check(queries==hill.samples,id+" ruhende Federn")
	if DisplayServer.get_name()!="headless":
		var links := _links(u,side)
		var raised := 0.0
		var tilted := false
		for i in links.size():
			var link := links[i]
			check(link.is_finite(),id+" Gliedtransformation")
			check(link.origin.distance_to(links[(i+1)%links.size()].origin)<0.30,id+" geschlossene Kette")
			if rest[i].origin.y<0.16 and absf(link.origin.z)<1.1:
				raised = maxf(raised,link.origin.y-rest[i].origin.y)
				tilted = tilted or absf(link.basis.z.y)>0.055
		check(raised>0.10 and tilted,id+" Unterlauf und Neigung")
		if u.model.has("track_visual"):
			var k := side*7+6-axle
			var y: float = t._road_wheels.get_instance_transform(k).origin.y
			check(is_equal_approx(y,0.33+lift) and is_equal_approx(t._caps.get_instance_transform(k).origin.y,y),id+" Nabe und Rolle")
		else:
			var hub: Array = t._hubs[side]
			var k: int = hub[4].find(axle)
			check(is_equal_approx(hub[0].get_instance_transform(k).origin.y,hub[3][k].y+lift),id+" federnde Nabe")
			for wheel in t._wheels:
				if wheel[1]==side and wheel[4]==axle:
					check(is_equal_approx(wheel[0].position.y,wheel[3]+lift),id+" importierte Rolle")
	u.position.z += 0.61
	hill.amplitude = 0.0
	_run_gear(u,t,hill)
	check(spring.travel[axle]>0.0 and spring.travel[axle]<lift,id+" gedämpftes Ausfedern")
	for tick in 9:
		_run_gear(u,t,hill)
	check(absf(spring.travel[axle])<0.001,id+" Ruhelage")
	u.position = start

func _ejection(id: String,u,t) -> void:
	var drive = u.model.field_drive
	u.speed_now = 4.0
	drive.step(u,0.05,true)
	var old = game.fx_root.get_node_or_null("TrackMud")
	if old!=null:
		old.advance(game.time+5.0,game.terrain)
	for sample in [[0.0,false,2.0,""],[1.0,true,2.0,""],[0.0,false,10.0,"alpine"]]:
		drive.collect(0.1,0.4,sample[0],sample[1],sample[2],sample[3])
		drive.trails(u,0.1)
		var quiet = game.fx_root.get_node_or_null("TrackMud")
		check(quiet==null or quiet.count==0,id+" kein Schlamm auf trockener Erde, Straßen oder Schnee")
	drive.collect(0.1,0.4,1.0,false,2.0,"")
	t.set_damage(2,0)
	var marks = load("res://scripts/trail_marks.gd").get_or_make()
	var before: int = marks._next
	u._lay_marks(0.2)
	check(marks._next==before+1 and t.to_local(marks.multimesh.get_instance_transform(before).origin).x>0.0,id+" Abdruck nur auf der intakten Seite")
	drive.trails(u,0.1)
	var mud = game.fx_root.get_node_or_null("TrackMud")
	check(mud!=null and mud.count>0,id+" Schlammauswurf")
	if mud!=null:
		for i in mud.count:
			check(t.to_local(mud._pool[i].start).x>0.0,id+" gerissene Kette in Ruhe")
		mud.advance(game.time+5.0,game.terrain)
	t.set_damage(0,0)
	u._lay_marks(0.2)
	check(marks._next==before+3,id+" beide Abdrücke nach Reparatur")
	game.time += 6.0

func _clumps() -> void:
	var batch = load("res://scripts/track_mud.gd").new()
	game.fx_root.add_child(batch)
	var floor_test := Ridge.new()
	floor_test.amplitude = 0.0
	var state: int = game.rng.state
	for i in 64:
		batch.scatter(Vector3.UP*0.18,Vector3.BACK,Vector3.RIGHT,4.0,0.9,1.0,0.0)
	check(game.rng.state==state and batch.count==batch.CAP,"Begrenzte Anzahl und unabhängiger Zufall")
	batch.advance(0.1,floor_test)
	if DisplayServer.get_name()!="headless":
		var p: Vector3 = batch.multimesh.get_instance_transform(0).origin
		check(p.y>0.18 and p.z<0.0,"Steigende Flugbahn nach hinten")
	for tick in range(3,24):
		batch.advance(tick*0.05,floor_test)
	check(batch.count>0 and batch._pool[0].landed>0.0,"Aufprall auf Gelände")
	batch.advance(3.0,floor_test)
	check(batch.count==0 and not batch.is_processing(),"Erde abgeklungen")
	batch.queue_free()
