extends "res://tools/graphics_smoke.gd"
## Reproducible ground-level views. --map=41 --town places a campaign town
## on an open starting plateau to exercise the paved-road material in isolation.
const Maps = preload("res://scripts/maps.gd")

func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	var town := OS.get_cmdline_user_args().has("--town")
	if town:
		var site: Dictionary = load("res://scripts/missions.gd").PORT_SITES[0].duplicate(true)
		site.at = ["me",0,0]
		site.ruin = 0.42
		Maps.presets()[40].sites = [site]
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var t = game.terrain
	if t==null or DisplayServer.get_name()=="headless":
		quit(2)
		return
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.15,0.0)
	game.spectator = true
	game.time = 22.0
	game.set_rain(0.0)
	var args: Dictionary = current_scene.args
	prefix = args.get("prefix","boden_")
	var path := "res://.godot/boden_%s_%s_%s.var" % [args.get("map","0"),t.seed_used,town]
	var veg = load("res://scripts/vegetation.gd")
	var trees := 0
	for c in veg.tree_slots:
		for slot in veg.tree_slots[c]:
			trees = hash([trees,slot[2]])
	var signature := [hash(t.heights),hash(t.blocked),hash(t.sea),hash(t.road_cells),trees]
	var views: Dictionary
	if args.has("reference"):
		views = _pick(t,town)
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_var([signature,views])
		f.close()
	else:
		if not FileAccess.file_exists(path):
			push_error("Zuerst Referenz aufnehmen")
			quit(2)
			return
		var data: Array = FileAccess.open(path,FileAccess.READ).get_var()
		check(signature==data[0],"Änderung an Gelände, Wegen oder Bäumen")
		views = data[1]
		_check_floor(t,views,town)
	print("BODEN ",signature," Kameras ",views)
	for id in views:
		var v: Array = views[id]
		var p: Vector2 = v[0]
		view(Vector3(p.x,t.height_at(p.x,p.y)+0.4,p.y),v[1],v[2],v[3])
		for frame in 7:
			await process_frame
		await shot(id)
	print("BODENBILDER ",views.size()," Fehler ",errors)
	quit(1 if errors else 0)

func _check_floor(t,views: Dictionary,town: bool) -> void:
	var mask: Image = t.mat.get_shader_parameter("ground_detail").get_image()
	var size := mask.get_width()
	check(size==3*t.SIZE and mask.has_mipmaps(),"Bodenkarte")
	var count := {"Scree":0,"ForestLitter":0}
	var nearest := {"Scree":INF,"ForestLitter":INF}
	var invalid := 0
	for node in t.get_children():
		if not node is MultiMeshInstance3D:
			continue
		var mm: MultiMesh = node.multimesh
		var kind := mm.mesh.resource_name
		if not count.has(kind):
			continue
		var center: Vector2 = views.get("halde",[Vector2.ZERO])[0] if kind=="Scree" else views.get("wald",[Vector2.ZERO])[0]
		for i in mm.instance_count:
			var p := mm.get_instance_transform(i).origin
			var v := Vector2(p.x,p.z)
			var c := mask.get_pixel(floori(p.x*3)+size/2,floori(p.z*3)+size/2)
			if not p.is_finite() or absf(t.height_at(p.x,p.z)-p.y)>0.01 or game.on_road(p) or p.y<=0.08 or c.r>=0.16 or c.g>0.0:
				invalid += 1
			nearest[kind] = minf(nearest[kind],v.distance_to(center))
			count[kind] += 1
	var cover = load("res://scripts/ground_cover.gd")
	var unsafe := 0
	for batch in t.rocks.get_children():
		if batch is MultiMeshInstance3D:
			for i in batch.multimesh.instance_count:
				if not t.rocks._edge_free(t,batch.multimesh.get_instance_transform(i).origin):
					unsafe += 1
	check(unsafe==0 and t.rocks.count<=t.rocks.LIMIT,"Felspositionen und Obergrenze")
	check(invalid==0,"Positionen "+str(invalid))
	check(count.Scree<=cover.MAX_STONES and count.ForestLitter<=cover.MAX_LITTER,"Obergrenzen")
	if town:
		check(not t.paved_lines.is_empty(),"Straßen fehlen")
	else:
		check(count.ForestLitter>0 and count.Scree>0,"Bodendetails fehlen")
	var trails := 0
	for z in range(0,size,3):
		for x in range(0,size,3):
			if mask.get_pixel(x,z).r>0.5:
				trails += 1
	check(trails>0,"Keine Wirtschaftswege")
	print("BODENPROBE ",count," Abstand ",nearest," Fehler ",invalid," Wege ",trails)

func _pick(t,town: bool) -> Dictionary:
	var start: Vector2 = current_scene.starts_all[0]
	if town:
		var rng := RandomNumberGenerator.new()
		rng.seed = t.spec.seed*31+11*977
		var yaw := PI*0.5-rng.randf()*TAU
		return {"strasse":[start,19.0,yaw+0.12,-26],"stadt":[start,47.0,yaw-0.44,-48]}
	var first: Vector2 = Maps.layout(t.spec).depots[0][0]
	var axis := start.direction_to(first)
	var az := atan2(axis.x,axis.y)
	var views := {"weg":[start.lerp(first,0.53),16.0,az+PI+0.25,-20],
		"netz":[start.lerp(first,0.71),56.0,az+PI+0.39,-44]}
	if t.spec.name=="Wolfsfjord":
		views.wald = [Vector2(39,133.7),8.0,0.12,-27]
		views.saum = [Vector2(39,133.7),17.0,-0.23,-36]
		views.ufer = [Vector2(129,2.4),10.0,0.18,-33]
	if t.spec.name=="Hohlweg":
		views.grat = [Vector2(-7,-6),26.0,0.88,-22]
	var mask: Image = t.mat.get_shader_parameter("runoff_tex").get_image()
	var best := -INF
	for z in range(24,t.SIZE-24):
		for x in range(24,t.SIZE-24):
			var gravel := mask.get_pixel(x,z).b
			if gravel<0.44:
				continue
			var p := Vector2(x-game.HALF,z-game.HALF)
			var h: float = t.height_at(p.x,p.y)
			if h<0.95 or h>6.0:
				continue
			for j in 8:
				var yaw := j*PI/4+0.11
				var dir := Vector2(sin(yaw),cos(yaw))
				var score := 3.2*gravel
				for d in [-5,-3,3,7,12,16]:
					var q: Vector2 = p+dir*d
					var y: float = t.height_at(q.x,q.y)
					if d>0:
						score -= maxf(0.0,y-h-0.1)*2.5+mask.get_pixel(roundi(q.x)+game.HALF,roundi(q.y)+game.HALF).g*4.0
					else:
						score += clampf(y-h,0.0,7.0)
				if score>best:
					best = score
					views.halde = [p,12.0,yaw+0.12,-21]
					views.fels = [p,24.0,yaw-0.14,-16]
	return views
