extends "res://tools/graphics_smoke.gd"
## Am Ausgangsstand mit --reference speichern, danach mit denselben Kameras vergleichen.

func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var t = game.terrain
	if t==null or DisplayServer.get_name()=="headless":
		quit(2)
		return
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.85,0.0)
	game.spectator = true
	game.time = 22.0
	game.set_rain(0.0)
	var args: Dictionary = current_scene.args
	prefix = args.get("prefix","grat_")
	var path := "res://.godot/grat_%s_%s.var" % [args.get("map","0"),t.seed_used]
	var signature := [hash(t.blocked),hash(t.sea),hash(t.road_cells),hash(t.tree_cells)]
	var views := []
	if args.has("reference"):
		views = _pick(t)
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_var([signature,views])
		f.close()
	else:
		if not FileAccess.file_exists(path):
			push_error("Zuerst Referenz aufnehmen")
			quit(2)
			return
		var data: Array = FileAccess.open(path,FileAccess.READ).get_var()
		check(signature==data[0],"Gesperrte Felder, Wasserwege, Straßen oder Baumzellen abweichend")
		_check_margin(t)
		views = data[1]
	if args.has("rock-check"):
		check(t.rocks.polygons>0 and t.rocks.guarded>0,"Recast")
		check(t.rocks.count>0 and t.rocks.count<=t.rocks.LIMIT,"Felsbudget")
		for batch in t.rocks.get_children():
			if batch is MultiMeshInstance3D:
				for k in batch.multimesh.instance_count:
					var pos: Vector3 = batch.multimesh.get_instance_transform(k).origin
					check(t.rocks._edge_free(t,pos),"Fels auf einem Weg")
	print("RASTER ",signature," KAMERAS ",views)
	for i in views.size():
		var v: Array = views[i]
		view(v[0],v[1],v[2],v[3])
		for frame in 7:
			await process_frame
		await shot(str(i))
	print("GRATE ",views.size()," Fehler ",errors)
	quit(1 if errors else 0)

func _check_margin(t) -> void:
	var belt: MeshInstance3D = t.get_node("DistantRidges")
	var surface := belt.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var width: int = 4*t.SIZE
	var invalid := 0
	for i in vertices.size():
		var v := vertices[i]
		if not v.is_finite() or not normals[i].is_finite() or normals[i].y<=0.0:
			invalid += 1
		var border := maxf(absf(v.x),absf(v.z))
		if i<width:
			var j: int = (roundi(v.z)+game.HALF)*t.N+roundi(v.x)+game.HALF
			if border!=game.HALF or v.y!=t.heights[j]:
				invalid += 1
		elif border<=game.HALF:
			invalid += 1
	check(invalid==0,"Lücken am Kartenrand oder ungültige Normalen "+str(invalid))
	check(surface[Mesh.ARRAY_INDEX].size()==6*(vertices.size()-width),"Dreiecke im Hintergrund")

func _pick(t) -> Array:
	var best := [-INF,-INF,-INF]
	var sites := [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	var yaw := [0.0,0.0,0.0]
	# Gipfel im Landesinneren, Felswand mit offenem Vorland und Kartenrand.
	for z in range(-game.HALF+2,game.HALF-1,2):
		for x in range(-game.HALF+2,game.HALF-1,2):
			var h: float = t.height_at(x,z)
			if h<5.4:
				continue
			var p := Vector3(x,h,z)
			var edge: float = game.HALF-maxi(absi(x),absi(z))
			var n: Vector3 = t.normal_at(x,z)
			var index := 2 if edge<=8 else (0 if n.y>0.63 else 1)
			if index!=2 and edge<24 or index==2 and edge!=4:
				continue
			var merit := minf(17.0,h)-0.011*p.length()
			if index==0:
				merit += n.y*2
			elif index==1:
				merit = 10.0-absf(h-8.5)*0.45-4.0*n.y
			if merit+6<best[index]:
				continue
			for j in 8:
				var a := j*PI/4+0.19
				var dir := Vector3(sin(a),0,cos(a))
				if index==1 and dir.dot(n)<0.48:
					continue
				var value := merit
				for d in [9,20,35,54]:
					var q: Vector3 = p+dir*d
					if maxf(absf(q.x),absf(q.z))>game.HALF-5 or t.height_at(q.x,q.z)>h*0.68+d*0.15:
						value -= 24.0
						break
					value += clampf((h-t.height_at(q.x,q.z))*0.099,0.0,1.08)
				value += sin(a)*0.39+cos(a)*0.31
				if value>best[index]:
					best[index] = value
					sites[index] = p
					yaw[index] = a
	var views := []
	for i in 3:
		if best[i]<-10.0:
			continue
		var p: Vector3 = sites[i]
		var a: float = yaw[i]
		if i==0:
			views.append([p*Vector3(1,0.62,1),44.0,a,-12])
			views.append([p*Vector3(1,0.62,1),68.0,a-0.42,-36])
		elif i==1:
			views.append([p,26.0,a,-11])
			views.append([p-Vector3.UP*2.7,42.0,a+0.22,-24])
		else:
			views.append([p*Vector3(1,0.88,1),62.0,a,-11])
	return views
