extends "res://tools/fieldwork_motion.gd"
## Versetzte Bodenwellen nur im Testgelände. Bild und Höhenabfrage verwenden
## dieselben Stützpunkte, kein Eingriff in Federwege oder Kettenglieder.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const CLIPS := ["west_tank","red_heavy","shadow_tank"]
const SPEED := 3.5

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.spectator = true
	game.time = 10.0
	game.rain = 0.88
	game.rain_target = game.rain
	# Tropfen vor der Linse ausblenden, Nässe und Bodenwirkung beibehalten.
	current_scene.get_node("Weather").hide()
	prefix = String(current_scene.args.get("prefix","test_"))
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	_course(at)
	at.y = game.terrain.ground_y(at.x,at.z)
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		seed(104)
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at+Vector3.FORWARD*5.6)
		var k: float = u.body.scale.x
		var size := k*(1.15 if id=="red_heavy" else (0.858 if id=="shadow_tank" else 1.0))
		# Bei sechs Laufrollen liegt das dritte Rad eine halbe Teilung
		# neben der Fahrzeugmitte, bei sieben genau in der Mitte.
		var offset := float({"red_heavy":0.585,"red_tank":0.31,"shadow_tank":0.273}.get(id,0.0))
		u.heading = 0.0
		u.speed_now = SPEED
		var clip: bool = id in CLIPS and not current_scene.args.has("still")
		var file := _open_clip(prefix+id) if clip else null
		for frame in range(-8,FRAMES if clip else 25):
			var z: float = at.z+(frame-24)*SPEED*DT+offset
			u.position = Vector3(at.x,game.terrain.ground_y(at.x,z),z)
			game.time += DT
			view(u.position+Vector3(0,0.91*size,-0.87*size),7.58*size,1.89,-8.5)
			u._animate(DT)
			await process_frame
			if frame<0 or (not clip and frame!=24):
				continue
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if frame==24:
				check(is_equal_approx(game.rain,0.88) and not game.on_road(u.position),id+" nasses Gelände")
				var still := img.duplicate() as Image
				still.resize(1100,647,Image.INTERPOLATE_LANCZOS)
				check(still.save_png("res://.godot/"+prefix+id+".png")==OK,id)
			if clip:
				img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				_write_frame(file,img)
		if clip:
			var bytes := file.get_position()
			file.seek(4)
			file.store_32(bytes-8)
			file.close()
		print("BODEN ",id," Nässe ",game.rain," Fehler ",errors)
		game.remove_object(u)
		u.queue_free()
		# Vor dem nächsten Modell auch die letzten Bodenabdrücke ausblenden.
		game.time += 26.0
		await process_frame
	quit(1 if errors else 0)

func _course(at: Vector3) -> void:
	var t = game.terrain
	var tile: MeshInstance3D = t.get_node("TerrainMesh")
	var data := tile.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var base := roundi(at.z+game.HALF)*int(t.N)+roundi(at.x+game.HALF)
	for z in range(-10,11):
		for x in range(-6,7):
			var slot: int = base+z*t.N+x
			var weight := (1.0-smoothstep(3,6,absf(x)))*(1.0-smoothstep(7,10,absf(z)))
			var bump := 0.0
			if x>0:
				bump = 0.24 if z==0 else (0.15 if z==-3 or z==4 else 0.0)
			elif x<0:
				bump = 0.19 if z==-2 or z==2 else 0.0
			var y := lerpf(t.heights[slot],at.y+0.29+bump,weight)
			t.heights[slot] = y
			points[slot].y = y
	for z in range(-10,11):
		for x in range(-6,7):
			normals[base+z*t.N+x] = t.normal_at(at.x+x,at.z+z)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	tile.mesh = mesh
