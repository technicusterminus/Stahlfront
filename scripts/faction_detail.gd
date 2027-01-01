extends RefCounted
## Die Anbauten sitzen im Modellraum. Maßstab, Auswahlkreis und Baufläche bleiben unverändert.
const M = preload("res://scripts/models.gd")
static var _cache := {}

static func _fabric(pos: Vector3, size: Vector2, team: Color, awning: bool) -> MeshInstance3D:
	var key := "cloth/%s/%s/%s" % [team.to_html(), size, awning]
	if not _cache.has(key):
		var fabric := PlaneMesh.new()
		fabric.orientation = PlaneMesh.FACE_Y if awning else PlaneMesh.FACE_Z
		fabric.size = size
		fabric.subdivide_width = 16
		fabric.subdivide_depth = 9
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/field_cloth.gdshader")
		material.set_shader_parameter("dye", team.lerp(Color("#582020"), 0.34) if not awning else team)
		material.set_shader_parameter("awning", awning)
		material.set_shader_parameter("width", size.x)
		fabric.material = material
		_cache[key] = fabric
	var cloth := MeshInstance3D.new()
	cloth.mesh = _cache[key]
	cloth.position = pos
	cloth.extra_cull_margin = 0.4
	return cloth

static func entrance(root: Node3D, edge: float, faction: String, role: String, team: Color) -> void:
	var major := role in ["hq", "factory", "tech", "super"]
	var steel := M.mat(Color("#394049"), 0.6)
	var trim := M.mat(Color("#c2c9c7"), 0.38)
	var covers: Array[MeshInstance3D] = []
	M._bt.clear()
	match faction:
		"west":
			for sign_x in [-1, 1]:
				var p := Vector3(sign_x * (edge + 0.1), 0, edge + 0.1)
				var h := 3.45 if major else 2.4
				M._bb(Vector3(0.53, 0.4, 0.5), p + Vector3.UP * 0.2, steel)
				M._bb(Vector3(0.34, h, 0.32), p + Vector3.UP * h * 0.5, trim)
				M._bb(Vector3(0.27, h * 0.77, 0.04), p + Vector3(0, h * 0.56, 0.17), steel)
				M._bb(Vector3(0.1, h * 0.59, 0.05), p + Vector3(0, h * 0.56, 0.2), M.glow(Color("#6ccfee"), 1.8))
				M._bb(Vector3(0.35, 0.22, 0.35), p + Vector3.UP * (h - 0.21), M.mat(team))
				M._bb(Vector3(0.87, 0.16, 0.38), p + Vector3(-sign_x * 0.21, h, 0), steel, Vector3(0, 0, sign_x * 0.16))
				M._bb(Vector3(0.39, 0.06, 0.25), p + Vector3(-sign_x * 0.44, h - 0.14, 0), M.glow(Color("#dbffff"), 2.0))
		"red":
			var w := 1.16 if major else 0.86
			for sign_x in [-1, 1]:
				var p := Vector3(sign_x * (edge + 0.05), 0, edge + 0.05)
				M._bc(0.065, 0.086, 4.58, p + Vector3.UP * 2.29, steel)
				M._bc(0.16, 0.28, 0.76, p + Vector3.UP * 0.38, steel)
				M._bc(0.0, 0.105, 0.32, p + Vector3.UP * 4.74, M.mat(Color("#d6a445")))
				M._bb(Vector3(w + 0.18, 0.08, 0.08), p + Vector3(0, 4.36, 0.18), steel)
				M._bb(Vector3(0.1, 0.12, 0.28), p + Vector3(0, 4.36, 0.1), steel)
				covers.append(_fabric(p + Vector3(0, 3.18, 0.22), Vector2(w, 2.35), team, false))
		"shadow":
			var w := minf(edge * 0.8, 2.45 if major else 1.83)
			var p := Vector3(-edge + w * 0.5, 0, edge - 0.66)
			var wood := M.mat(Color("#775637"), 0.0, 0.84)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var foot := p + Vector3(sx * (w * 0.5 - 0.09), 0, sz * 0.65)
					M._bc(0.048, 0.067, 2.49, foot + Vector3.UP * 1.245, wood, Vector3.ZERO, 7)
					M._bc(0.073, 0.071, 0.18, foot + Vector3.UP * 2.2, steel)
				M._bb(Vector3(w, 0.08, 0.09), p + Vector3(0, 2.31, sx * 0.65), wood)
			covers.append(_fabric(p + Vector3.UP * 2.39, Vector2(w, 1.54), team, true))
			M._bc(0.11, 0.09, 0.27, p + Vector3(w * 0.5 - 0.31, 2.11, 0.64), M.glow(Color("#ffb95b"), 1.65))
		_:
			return
	M._flush(root)
	var gate := root.get_child(-1)
	gate.name = "Entrance"
	for cloth in covers:
		gate.add_child(cloth)

## Pro Seitenteil nur ein gemeinsames Netz. Beide Seiten können sich beim Ausbrennen einzeln lösen.
static func vehicle(out: Dictionary, faction: String, model: String, team: Color) -> void:
	var panels := []
	var tracked := model in ["tank", "laser_tank", "flame_tank", "heavy_tank", "scorpion"]
	if not tracked and model not in ["truck", "technical", "technical_aa", "toxin_truck", "bombtruck"]:
		return
	var dim: Dictionary = M.VEH[model]
	var x: float = dim.w * 0.5 + 0.056
	var y: float = dim.top * 0.65
	var length: float = dim.len * 0.88
	if model == "tank" and faction == "west":
		x = 1.63
		y = 0.86
	elif not tracked:
		x = out.get("foot", Vector2(x, 0)).x + 0.015
		length *= 0.53
		y = 1.25 if model == "truck" else 1.06
	for side in [-1, 1]:
		var key := "panel/%s/%s/%s/%d" % [faction, model, team.to_html(), side]
		var part := MeshInstance3D.new()
		if not _cache.has(key):
			_cache[key] = _panel(faction, team, side, length, tracked)
			# Nur getroffene Schürzen brauchen das feinere Gitter. Beide Netze
			# teilen sich Materialfolge und Befestigungspunkte über alle Fahrzeuge.
			if tracked and DisplayServer.get_name()!="headless" and preload("res://scripts/art_surfaces.gd").active():
				_cache[key].set_meta("deformable",_panel(faction,team,side,length,true,true))
		part.mesh = _cache[key]
		if tracked:
			part.set_meta("intact",part.mesh)
		part.name = "SidePanelL" if side < 0 else "SidePanelR"
		part.position = Vector3(x * side, y, 0 if tracked else -length * 0.48)
		part.visibility_range_end = 87.0
		part.visibility_range_end_margin = 5.0
		var mount: Node3D = out.get("chassis", out.root)
		part.position = M._rel(mount, out.root).affine_inverse() * part.position
		mount.add_child(part)
		if tracked:
			load("res://scripts/armor_joints.gd").new().skirt(part,faction,side,length)
		if side == 1:
			_pennant(out,part,faction,team,length,tracked)
		panels.append(part)
	out.panels = panels

static func _pennant(out: Dictionary, part: Node3D, faction: String, team: Color, length: float, tracked: bool) -> void:
	var key := "pennant/%s/%s" % [faction,team.to_html()]
	if not _cache.has(key):
		var cloth := PlaneMesh.new()
		cloth.orientation = PlaneMesh.FACE_Z
		cloth.size = Vector2(0.86,0.40)
		cloth.subdivide_width = 16
		cloth.subdivide_depth = 5
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/vehicle_pennant.gdshader")
		mat.set_shader_parameter("dye",team)
		mat.set_shader_parameter("style",["west","red","shadow"].find(faction))
		cloth.material = mat
		_cache[key] = cloth
	var flag := MeshInstance3D.new()
	flag.name = "Pennant"
	flag.mesh = _cache[key]
	flag.position = Vector3(0.08,1.68 if tracked else 1.53,-length*0.41-0.43)
	flag.rotation.y = PI*0.5
	flag.extra_cull_margin = 0.45
	flag.visibility_range_end = 72.0
	part.add_child(flag)
	out.pennant = flag

static func _plate(size: Vector3,pos: Vector3,mat: Material,rot: Vector3,dense: bool) -> void:
	if not dense:
		M._bb(size,pos,mat,rot)
		return
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_height = 6
	box.subdivide_depth = 10
	M._acc(box,Transform3D(Basis.from_euler(rot),pos),mat)

static func _panel(faction: String, team: Color, side: int, length: float, tracked: bool,dense := false) -> ArrayMesh:
	var frame := M.mat(Color("#2d3033"), 0.48, 0.67)
	var bolt := M.mat(Color("#b9afa0"), 0.52)
	var paint := M.mat(team.lerp(Color("#403c37"), 0.37), 0.16, 0.5)
	var plate := M.hard("industrial", {"west": Color("#748796"), "red": Color("#706a51"), "shadow": Color("#9a6c44")}[faction])
	var count := (6 if faction != "shadow" else 5) if tracked else 3
	var pitch := length / count
	var h := 0.38 if tracked else 0.28
	M._bt.clear()
	M._bb(Vector3(0.22, h * 0.58, length), Vector3(-side * 0.097, 0, 0), frame)
	if side == 1:
		var base := Vector3(0.08,0,-length*0.41)
		var height := 1.9 if tracked else 1.75
		M._bc(0.017,0.031,height,base+Vector3.UP*height*0.5,frame)
		M._bc(0.062,0.085,0.36,base+Vector3.UP*0.19,bolt)
		M._bc(0.033,0.033,0.06,base+Vector3.UP*height,paint)
	# Das Gepäck wird mit der Schürze zusammen gebacken und löst sich mit ihr.
	var kit := Vector3(side*0.09,h*0.53,-length*0.275)
	if faction == "west":
		M._bb(Vector3(0.29,0.26,0.71),kit,frame)
		M._bb(Vector3(0.31,0.07,0.73),kit+Vector3.UP*0.14,plate)
		M._bb(Vector3(0.025,0.06,0.42),kit+Vector3(side*0.15,0,0),paint)
	elif faction == "red":
		for i in [-1,1]:
			var pack := kit+Vector3(0,0,i*0.19)
			M._bb(Vector3(0.26,0.39,0.33),pack,plate)
			M._bb(Vector3(0.07,0.055,0.19),pack+Vector3.UP*0.23,frame)
			for slope in [-1,1]:
				M._bb(Vector3(0.035,0.035,0.34),pack+Vector3(side*0.13,0,0),frame,Vector3(slope*0.85,0,0))
	else:
		M._bc(0.16,0.18,0.76,kit,M.olive(),Vector3(PI/2,0,0),12)
		M._bc(0.09,0.09,0.78,kit,frame,Vector3(PI/2,0,0),12)
	for i in [-1,1]:
		var strap := kit+Vector3(0,0,i*0.235)
		if faction == "shadow":
			M._bc(0.184,0.184,0.055,strap,paint,Vector3(PI/2,0,0),12)
		else:
			M._bb(Vector3(0.33,0.038,0.06),strap+Vector3.UP*(0.19 if faction == "west" else 0.2),bolt)
			M._bb(Vector3(0.045,0.36,0.06),strap+Vector3(side*0.16,0.015,0),bolt)
	for i in count:
		var z := pitch * (i - (count - 1.0) * 0.5)
		var y := 0.055*sin(4.0*i) if faction=="shadow" else 0.0
		_segment(faction,side,count,i,Vector3(side*0.036,y,z),pitch,h,dense,plate,frame,paint,bolt)
	return _finish_panel()

# Lose Segmente übernehmen Profil, Streben und Befestigungen des Originals.
# Der Drehpunkt liegt jeweils in der Mitte des abgerissenen Blechs.
static func wreck_plate(faction: String,side: int,count: int,i: int,pitch: float) -> ArrayMesh:
	var key := "scrap/%s/%d/%d/%s" % [faction,side,i,pitch]
	if not _cache.has(key):
		var color: Color = {"west":Color("#596673"),"red":Color("#655f48"),"shadow":Color("#885330")}[faction]
		var paint: Color = {"west":Color("#344868"),"red":Color("#803429"),"shadow":Color("#967041")}[faction]
		M._bt.clear()
		_segment(faction,side,count,i,Vector3.ZERO,pitch,0.38,false,M.mat(color,0.46,0.76),
			M.mat(Color("#302c29"),0.54,0.8),M.mat(paint,0.36,0.7),M.mat(Color("#928578"),0.62,0.69),true)
		_cache[key] = _finish_panel()
	return _cache[key]

static func _segment(faction: String,side: int,count: int,i: int,p: Vector3,pitch: float,h: float,
		dense: bool,plate: Material,frame: Material,paint: Material,bolt: Material,loose := false) -> void:
	if faction == "shadow":
		_plate(Vector3(0.09, h * 1.34, pitch * 0.94), p, plate if i % 2 == 0 else M.olive(), Vector3(0.115 * cos(i), 0, 0.09 * side),dense)
		for ridge in 3:
			M._bb(Vector3(0.032, h * 1.14, 0.032), p + Vector3(side * 0.054, 0, (ridge-1) * 0.11), frame)
		M._bb(Vector3(0.038, 0.064, pitch * 0.96), p + Vector3(side * 0.071, 0.07, 0), paint if i % 2 else bolt)
	elif faction == "west":
		_plate(Vector3(0.11, h, pitch * 0.95), p, paint if i == count - 2 else plate, Vector3(0, 0, side * 0.16),dense)
		M._bb(Vector3(0.04, 0.032, pitch * 0.86), p + Vector3(side * 0.066, h * 0.21, 0), frame if loose else M.glow(Color("#73d7ff"), 1.2))
		if i == count - 2:
			for j in [-1, 1]:
				M._bb(Vector3(0.038, 0.034, 0.21), p + Vector3(side * 0.077, j * 0.046 - 0.04, 0), bolt, Vector3(j * 0.46, 0, 0))
	else:
		_plate(Vector3(0.16, h * 1.22, pitch * 0.9), p, plate, Vector3(-0.11, 0, 0),dense)
		_plate(Vector3(0.034, h * 0.75, pitch * 0.69), p + Vector3(side * 0.085, 0, 0), paint if i in [0, count - 1] else frame,Vector3.ZERO,dense)
		for rib in [-1, 0, 1]:
			M._bb(Vector3(0.035, 0.032, pitch * 0.57), p + Vector3(side * 0.11, rib * 0.067, 0), plate)
	for end in [-1, 1]:
		M._bc(0.026, 0.026, 0.035, p + Vector3(side * (0.083 if faction != "red" else 0.115), -h * 0.31, pitch * 0.35 * end), bolt, Vector3(0, 0, PI / 2), 6)
		if loose:
			# Ausgerissene Laschen und Schrauben auf der freigelegten Innenseite.
			var lug := Vector3(-side*0.075,0.036,end*pitch*0.29)
			M._bb(Vector3(0.066,h*0.86,0.07),lug,frame,Vector3(0.13*end,0,0.18*side))
			M._bc(0.032,0.042,0.063,lug+Vector3(-side*0.043,0.064,0),bolt,Vector3(0,0,PI/2),6)
			M._bb(Vector3(0.05,0.034,pitch*0.92),Vector3(-side*0.065,end*h*0.35,0),frame)

static func _finish_panel() -> ArrayMesh:
	var temp := Node3D.new()
	M._flush(temp)
	var mesh: ArrayMesh = temp.get_child(0).mesh
	temp.free()
	return mesh
