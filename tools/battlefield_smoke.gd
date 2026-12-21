extends "res://tools/graphics_smoke.gd"
## --seed=41 --bild --prefix=feld_ . Vergleich mit gleicher Truppenzahl ohne KI und Wegfindung.
var fx
var troops := []
var origin: Vector3

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0, 0.0)
	prefix = String(current_scene.args.get("prefix", "feld_"))
	fx = load("res://scripts/fx.gd")
	var p: Vector2 = current_scene.starts_all.front()
	origin = game.cell_center(game.world_to_cell(Vector3(p.x, 0, p.y)))
	origin.y = game.terrain.height_at(origin.x,origin.z)
	for faction in ["west","red","shadow"]:
		game.add_player(faction, false, origin)
	await _land()
	if current_scene.args.has("land"):
		quit(1 if errors else 0)
		return
	for i in 3:
		var f: String = game.players[i].faction
		for j in 3:
			var u = game.spawn_unit(f + ["_inf","_at","_hero"][j], i, origin + Vector3((j-1)*1.36,0,0))
			u.body.rotation.y = [-0.32,0.22,2.73][j]
			check(u.model.has("anim"), f + " Animation")
			var gear := u.body.find_children("Tailoring","MeshInstance3D",true,false) as Array
			check(gear.size()==(3 if j==2 else 4), f+" Gürtel, Gamaschen und Kragen")
			for piece in gear:
				check(piece.mesh.get_surface_count()==1 and piece.visibility_range_end<=26.0, f+" Nahdetails")
				check(piece.get_parent().get_parent() is BoneAttachment3D, f+" Gelenkbindung")
			if j < 2:
				check(u.body.find_child("Headwear",true,false)!=null, f+" Kopfbedeckung")
				var detail = u.body.find_child("Formation",true,false)
				check(detail != null and detail.parts.size() >= 10 and detail.mesh.get_surface_count() == 1, f+" Fernmodell")
				check(u.body.find_children("Insignia","MeshInstance3D",true,false).size() == 2, f+" Besätze")
		view(origin + Vector3.UP*1.1, 5.5, 0.08, -10.0)
		for frame in 8:
			await process_frame
		await shot(f)
		for unit in game.units.duplicate():
			game.remove_object(unit)
			unit.queue_free()
		await process_frame
	await _battle()
	print("FELD Fehler ",errors)
	quit(1 if errors else 0)

func _land() -> void:
	var plants = load("res://scripts/vegetation.gd")
	for family in plants.TREE_COLORS:
		var pair: Array = plants._tree_meshes(family)
		check(pair[0].get_aabb().size.y>2, family+" Stamm")
		if family!="snag":
			var crown: ArrayMesh = pair[1]
			check(crown.get_aabb().size.y>0.5, family+" Krone")
			if family!="palm":
				var channels := crown.surface_get_arrays(0)
				check(channels[Mesh.ARRAY_TEX_UV]!=null, family+" Blattadern")
	var trees: Array = game.terrain.tree_cells
	var at: Vector3 = game.cell_center(trees[trees.size()/2]) if not trees.is_empty() else origin
	at.y = game.terrain.height_at(at.x,at.z)
	for distance in [54.0,18.0]:
		view(at + Vector3.UP*1.4, distance, 0.56,-29)
		for frame in 8:
			await process_frame
		await shot("wald" + str(int(distance)))
		print("WALD ",distance," Dreiecke ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	view(origin+Vector3.UP*0.45, 11.0,0.4,-26)
	await process_frame
	await shot("boden")
	print("LAND ",game.map_spec.get("biome","")," Bäume ", trees.size(), " Seed ",game.terrain.seed_used)

func _battle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 455
	for side in 2:
		for i in 48:
			var pid := 1 if side else (0 if i%2 else 2)
			var point := origin + Vector3((i%12-5.5)*2.35 + rng.randf_range(-0.5,0.5),0,(5.2 + (i/12)*2.35 + rng.randf_range(-1,1)) * (1 if side else -1))
			var u = game.spawn_unit(game.players[pid].faction + ("_at" if i % 5 == 0 else "_inf"),pid,point)
			u.body.rotation.y = PI if side else 0.0
			troops.append(u)
			u.model.anim.play("Walk" if i%3==0 else "Idle")
			u.model.anim.seek(rng.randf()*0.5,true)
	view(origin + Vector3.UP, 59.0, 0.32,-43)
	for frame in 18:
		await process_frame
	await shot("aufmarsch")
	for u in troops:
		_check_detail(u,true)
	var times := []
	for tick in 152:
		var before := Time.get_ticks_usec()
		game.time += 0.033333
		if tick % 3 == 0:
			for j in 4:
				var index := (tick * 13 + j * 29) % 96
				var u = troops[index]
				var target = troops[(index + 48)%96]
				game.on_damaged(target,u.owner_id)
				fx.tracer(u.position+Vector3.UP*1.2,target.position+Vector3.UP)
				fx.impact(target.position+Vector3.UP)
		if tick%14 == 0:
			fx.explosion(origin + Vector3(sin(tick*2.7)*10.0,0.3,cos(tick*0.7)*3.0),1.5)
		await process_frame
		if tick >= 32:
			times.append((Time.get_ticks_usec()-before)/1000.0)
	times.sort()
	print("BILDRATE ",root.size," Median ms ",times[60]," p95 ms ",times[113]," FPS ",1000.0/times[60]," Objekte ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	await shot("schlacht")
	view(origin+Vector3.UP, 36.0, 1.28,-16.0)
	await process_frame
	await shot("front")
	var air = game.terrain.battle
	var banks := 0
	for f in air._fronts:
		if f.cloud != null:
			banks += 1
	print("DUNST ",banks," Spuren ",air._marks.size())
	check(banks > 0 and banks <= air.MAX_FRONTS, "Gefechtsdunst")
	check(not air._marks.is_empty(), "Einschläge")
	game.daynight.configure(19.6,0.0)
	for k in 8:
		game.time += 0.033333
		if k%3 == 0:
			for j in 5:
				var source = troops[(j*17+k*11)%96]
				var target = troops[(j*17+k*11+48)%96]
				fx.tracer(source.position + Vector3.UP*1.2,target.position+Vector3.UP)
		if k == 2:
			fx.explosion(origin+Vector3(-3.2,0.4,1.4),1.75)
		await process_frame
	await shot("abend")
	# Kamera am selben Gefecht testen, ohne die Strategieansicht zu verändern.
	var rig = game.cam
	view(origin+Vector3.UP, 54.0, 1.28,-55)
	rig._shake = 0.0
	rig._apply()
	var original: Transform3D = rig.cam.transform
	var key := InputEventKey.new()
	key.keycode = KEY_F6
	key.pressed = true
	var running: bool = game.running
	game.running = true
	# Der isolierte Schauplatz startet mit der kreisenden Menükamera.
	game.ctrl._unhandled_input(key)
	check(not rig._battle_view, "Keine F6-Fahrt im Menü")
	rig.orbit = false
	game.ctrl._unhandled_input(key)
	game.running = running
	for i in 45:
		rig._advance_battle_view(1.0/30.0)
	rig._apply()
	check(rig.cam.position.length() < 33.0 and rig.cam.position.y > 4.0, "Gefechtskamera")
	await process_frame
	await shot("kino")
	game.running = true
	game.ctrl._unhandled_input(key)
	game.running = running
	for i in 45:
		rig._advance_battle_view(1.0/30.0)
	rig._apply()
	check(rig.cam.transform.is_equal_approx(original), "Kamera zurück")
	rig.toggle_battle_view()
	rig._advance_battle_view(0.5)
	rig.reset_battle_view()
	rig._apply()
	check(rig.cam.transform.is_equal_approx(original), "Übergabe an Filmkamera")
	game.running = true
	game.set_cinematic_view(true)
	game.ctrl._unhandled_input(key)
	check(not rig._battle_view, "Keine F6-Fahrt im Film")
	game.set_cinematic_view(false)
	game.running = running
	game.daynight.configure(15.0,0.0)
	view(troops[0].position+Vector3.UP, 7.5, 0.28,-18)
	for frame in 14:
		await process_frame
	_check_detail(troops[0],false)
	await shot("nah")
	# Aufräumen und isolierte Grenzen ohne laufende Treffer prüfen.
	game.time += 45.0
	air.advance(game.time)
	check(air._marks.is_empty() and air._fronts.is_empty() and not air.is_processing(),"Nachlauf")
	var rng_state = game.rng.state
	game.spectator = false
	game.fog_vis.fill(0)
	for i in 10:
		air.hit(origin)
		air.blast(origin,2.0)
	check(air._marks.is_empty() and air._fronts.is_empty(),"Verdeckter Kampf")
	game.spectator = true
	air.blast(origin + Vector3.UP*12,1.5)
	check(air._marks.is_empty(),"Lufttreffer")
	for i in 3:
		air.hit(origin)
	check(air._fronts.size() == 1 and air._fronts[0].cloud == null,"Einzelne Treffer")
	for i in 50:
		air.blast(origin,1.5)
		air.hit(origin)
	air.advance(game.time+0.2)
	var mid := int(air._image.get_width()/2)
	var point := Vector2i((Vector2(origin.x,origin.z)*float(air._scale)).round())+Vector2i.ONE*mid
	check(air._marks.size() == air.MAX_MARKS and air._image.get_pixelv(point).r > 0.8,"Brandspur am Einschlag")
	game.spectator = false
	air.advance(game.time+0.6)
	check(air._fronts.is_empty(),"Sichtkontakt verloren")
	air.advance(game.time+45)
	check(air._image.get_pixelv(point).r == 0.0 and not air.is_processing(),"Boden erholt")
	check(game.rng.state == rng_state,"Simulationszufall unverändert")

func _check_detail(u, far: bool) -> void:
	var lod = u.body.find_child("Formation",true,false)
	check(lod != null and lod.visible == far, "Detailstufe "+str(far))
	if lod != null:
		for part in lod.parts:
			check(part.is_visible_in_tree() != far, "Doppelte Darstellung")
