extends "res://tools/fieldwork_motion.gd"
## Am Waldrand auf drei Höhen, immer anhand derselben Baumzellen und Kamerapositionen.

func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.daynight.configure(15.2,0.0)
	game.spectator = true
	game.time = 21.0
	game.set_rain(0.0)
	var t = game.terrain
	if t==null or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var vegetation = load("res://scripts/vegetation.gd")
	prefix = current_scene.args.get("prefix","wald_")
	var score := [-INF,-INF]
	var sites := [Vector3.ZERO,Vector3.ZERO]
	var trees := {}
	var signature := 0
	for c in vegetation.tree_slots:
		trees[c] = true
		for slot in vegetation.tree_slots[c]:
			signature = hash([signature,slot[2]])
	print("WALD ",trees.size()," Signatur ",signature)
	if current_scene.args.has("wood-check"):
		check(str(signature)==str(current_scene.args.get("signature",signature)),"Baumstandorte verändert")
		var count := 0
		var unsafe := 0
		for part in t.get_children():
			if part is not MultiMeshInstance3D or part.multimesh.mesh.resource_name!="Understory":
				continue
			var batch: MultiMesh = part.multimesh
			count += batch.instance_count
			for j in batch.instance_count:
				var pos := batch.get_instance_transform(j).origin
				if game.on_road(pos) or t.normal_at(pos.x,pos.z).y<0.859 or pos.y<t.WATER_Y+0.119 or absf(pos.y-t.height_at(pos.x,pos.z))>0.01:
					unsafe += 1
		print("UNTERHOLZ ",count," Fehler ",unsafe," Nebelbänke ",t._mist_volumes.size())
		check(unsafe==0 and count>0 and count<=vegetation.FLOOR_LIMIT,"Unterholz")
		var mask: Image = t.mat.get_shader_parameter("runoff_tex").get_image()
		check(mask.get_width()==t.N and mask.has_mipmaps(),"Bodenkarte")
		var cell: Vector2i = trees.keys()[0]
		check(mask.get_pixel(2*cell.x+1,2*cell.y+1).g>0.99,"Kronendecke fehlt")
		_check_drainage()
		for setting in [[6.0,0.0,1.0],[15.2,0.85,0.442],[15.2,0.0,0.0]]:
			t.update_mist(setting[0],setting[1])
			for bank in t._mist_volumes:
				if bank.get_meta("bank"):
					check(is_equal_approx(bank.material.density,bank.get_meta("density")*setting[2]),"Nebelstärke")
	for c in trees:
		var p: Vector3 = game.cell_center(c)
		if absf(p.x)>game.HALF-36 or absf(p.z)>game.HALF-36 or game.on_road(p):
			continue
		var stand := 0
		var fore := 0
		for z in range(-4,7):
			for x in range(-4,5):
				if trees.has(c+Vector2i(x,z)):
					if z<0:
						stand += 1
					elif z>0 and absi(x)<=z+1:
						fore += 1
		var v: float = mini(stand,13)-fore*3.0-0.007*p.length()-absf(p.y-2.0)
		var low: float = t.height_at(p.x,p.z+7)
		var shore := 1 if low<t.WATER_Y else 0
		if not shore:
			v -= 2.0*absf(low-p.y)
		if v>score[shore]:
			score[shore] = v
			sites[shore] = p
	check(score[0]>-INF,"Wald fehlt")
	for i in 2:
		if score[i]==-INF:
			continue
		var p: Vector3 = sites[i]
		print("STAND ",i," ",p)
		for j in 3:
			var target := p+Vector3(0,[0.58,2.4,1.0][j],[1.5,0.0,2.0][j])
			view(target,[9.0,22.0,42.0][j],[0.12,-0.23,0.35][j],[-12,-17,-38][j])
			for n in 6:
				await process_frame
			await shot(str(i)+"_"+str(j))
	if current_scene.args.has("wind-clip"):
		check(is_equal_approx(root.get_process_delta_time(),DT),"Aufnahme braucht --fixed-fps 20")
		var focus: Vector3 = sites[0]
		view(focus+Vector3(0,0.82,1.35),10.5,0.12,-12)
		var clip := _open_clip(prefix+"wind")
		for i in 84:
			game.time += DT
			game.rain = 0.81*smoothstep(0.3,2.1,i*DT)
			game.rain_target = game.rain
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			_write_frame(clip,img)
			await process_frame
		var bytes := clip.get_position()
		clip.seek(4)
		clip.store_32(bytes-8)
		clip.close()
		game.rain = 0.0
		game.set_rain(0.0)
		print("WIND 84 Bilder ",bytes," Bytes")
	if current_scene.args.has("wood-check"):
		var p: Vector3 = sites[0]
		if not t._mist_volumes.is_empty():
			# Blick vom freien Wasser zum Ufer, ohne dass ein Bergrücken die
			# Nebelbank verdeckt oder die Kamera außerhalb der Karte steht.
			var best := -INF
			var yaw := 0.0
			for bank in t._mist_volumes:
				for direction in 16:
					var a := TAU*direction/16.0
					var ray := Vector3(sin(a),0,cos(a))
					var grade := 0.0
					for step in range(-4,7):
						var q: Vector3 = bank.position+ray*step*4.0
						var h: float = t.height_at(q.x,q.z)
						if maxf(absf(q.x),absf(q.z))>game.HALF-4.0 or h>2.0+step*0.8 and step>0:
							grade -= 25.0
						elif step>0 and h<t.WATER_Y or step<0 and h>t.WATER_Y:
							grade += 1.0
					if grade>best:
						best = grade
						p = bank.position
						yaw = a
			game.daynight.configure(6.6,0.0)
			view(p+Vector3.UP*0.52,24.0,yaw,-13)
			for frame in 9:
				await process_frame
			await shot("dawn")
		game.rain = 0.9
		game.set_rain(0.9)
		game.daynight.configure(14.2,0.0)
		p = sites[0]
		view(p+Vector3.UP*1.6,18.0,0.28,-17)
		for k in 11:
			t.battle.hit(p)
		for frame in 30:
			game.time += 1.0/60.0
			await process_frame
		check(t.battle._fronts.size()==1 and t.battle._fronts[0].cloud!=null,"Staubwolke")
		await shot("regen")
	print("WALDBILDER Fehler ",errors)
	quit(1 if errors else 0)

func _check_drainage() -> void:
	# Querprofil mit horizontalem Fuß. Mehrere Abflüsse treffen sich unten.
	var h := PackedFloat32Array()
	var normals := PackedVector3Array()
	for z in 8:
		for x in 8:
			h.append(maxf(0.0,5-x))
			normals.append(Vector3(1,1,0).normalized() if x<5 else Vector3.UP)
	var before := hash(h)
	var img: Image = load("res://scripts/erosion.gd").build(8,h,normals,[]).get_image()
	check(img.get_pixel(4,3).r>img.get_pixel(1,3).r,"Abfluss wächst hangabwärts")
	check(img.get_pixel(5,3).b>0.5 and img.get_pixel(6,3).b==0.0,"Ablagerung endet am Hangfuß")
	check(hash(h)==before,"Höhendaten verändert")
