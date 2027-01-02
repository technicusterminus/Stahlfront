extends "res://tools/fieldwork_motion.gd"
## Echte Treffer auf Hauptquartiere und Fabriken mit --fixed-fps 20.
const SITES := ["west_hq","red_hq","shadow_hq","west_factory","red_factory","shadow_factory"]
const LENGTH := 72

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
	game.daynight.configure(15.5,0.0)
	game.rng.seed = 41
	game.spectator = true
	game.time = 10.0
	prefix = String(current_scene.args.get("prefix","ruine_"))
	var start: Vector2 = current_scene.starts_all[0]
	var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
	var at: Vector3 = game.cell_center(cell)
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in SITES:
		if current_scene.args.has("only") and not id.contains(String(current_scene.args.only)):
			continue
		seed(103)
		var f: String = id.get_slice("_",0)
		var enemy := "red" if f=="west" else "west"
		var b = game.spawn_building(id,owners[f],cell,true)
		var src = game.spawn_unit(enemy+"_tank",owners[enemy],at+Vector3(10,0,18))
		src.visible = false
		b.visible = true
		var place: Vector3 = b.position
		var half: float = b.half
		var h: float = b.height
		var hull = b.body.find_child("Hull",true,false)
		print("BAU ",id," Stand ",half," Höhe ",h," Hülle ",hull.get_aabb() if hull else "Struktur")
		view(place+Vector3(0,half*0.52,0),half*5.25,0.56,-24)
		for warm in 6:
			await process_frame
		check(is_equal_approx(root.get_process_delta_time(),DT),"Aufnahme braucht --fixed-fps 20")
		var clip: bool = id.ends_with("_hq") and not current_scene.args.has("still")
		var test_walls: bool = current_scene.args.has("wall-check") and half>=3.0
		var field
		var file := _open_clip(prefix+id) if clip else null
		for i in LENGTH:
			game.time += DT
			if i==6:
				seed(218+SITES.find(id))
				b.take_damage(b.max_hp*1.1,src.owner_id,src)
				check(get_node_count_in_group("fracture")==1 and game.is_free(cell),id+" Bauplatz und Bruch")
			await RenderingServer.frame_post_draw
			if test_walls and i==29:
				field = get_first_node_in_group("wall_fall")
				check(field!=null and field.panels.size()==2,id+" Wandstücke")
				if field!=null:
					for panel in field.panels:
						check(panel.collision_layer==0 and panel.collision_mask>=1<<29,id+" Trümmer isoliert")
						check(panel.linear_velocity.length()>0.3,id+" Flug")
			if test_walls and i==71 and field!=null:
				print("WÄNDE ",id," Landungen ",field.landings)
				check(field.landings==2,id+" Wandkontakt")
				check(game.is_free(cell),id+" Bauplatz frei")
			if clip or i in [3,20,29,39,55]:
				var img := root.get_texture().get_image()
				if i in [3,20,29,39,55]:
					_still(img.duplicate(),id,str(i))
				if clip:
					img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
					img.convert(Image.FORMAT_RGB8)
					_write_frame(file,img)
			await process_frame
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		Engine.time_scale = 4.0
		for frame in 26:
			game.time += DT*4.0
			await process_frame
		Engine.time_scale = 1.0
		view(place+Vector3.UP*half*0.24,half*4.25,0.56,-33)
		for frame in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		_still(root.get_texture().get_image(),id,"ruin")
		check(get_node_count_in_group("fracture")==0,id+" Abbau")
		if test_walls:
			check(get_node_count_in_group("wall_fall")==0,id+" Wandstücke freigegeben")
		print("EINSTURZ ",id," Fehler ",errors)
		game.remove_object(src)
		src.queue_free()
		for piece in game.fx_root.get_children():
			piece.queue_free()
		game.time += 90.0
		await process_frame
	quit(1 if errors else 0)

func _still(img: Image,id: String,phase: String) -> void:
	img.resize(1100,647,Image.INTERPOLATE_LANCZOS)
	check(img.save_png("res://.godot/%s%s_%s.png" % [prefix,id,phase])==OK,id)
