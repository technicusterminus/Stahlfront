extends "res://scripts/bodywork.gd"
## Kleine, mit den Gelenken bewegte Teile für die Nahansicht.
const CLOTH := {"west":Color("#566573"), "red":Color("#635d41"), "shadow":Color("#91663f")}
const LEATHER := Color("#443832")
const THREAD := Color("#bca77b")

func medical_pack(root: Node3D, faction: String) -> void:
	var chest := root.find_child("Equipment_chest",true,false) as MeshInstance3D
	if chest == null:
		return
	var key := "uniform/"+faction+"/medic"
	if not meshes.has(key):
		var green := Color("#127457")
		_solid(Vector3(0,1.275,-0.202),Vector3(0.354,0.385,0.204),CLOTH[faction],0.062,0.92)
		_solid(Vector3(0,1.28,-0.31),Vector3(0.29,0.26,0.055),green,0.025,0.95)
		_solid(Vector3(0,1.439,-0.221),Vector3(0.328,0.094,0.237),CLOTH[faction].lightened(0.07),0.041,0.86)
		for side in [-1,1]:
			_solid(Vector3(side*0.134,1.265,-0.326),Vector3(0.027,0.342,0.048),LEATHER,0.009)
			_solid(Vector3(side*0.134,1.359,-0.35),Vector3(0.041,0.044,0.01),ALLOY)
			_solid(Vector3(side*0.134,1.359,-0.356),Vector3(0.024,0.027,0.009),TRIM)
			var side_pocket := Vector3(side*0.173,1.235,-0.21)
			_solid(side_pocket,Vector3(0.055,0.203,0.137),CLOTH[faction].darkened(0.18),0.024)
			_solid(side_pocket+Vector3.UP*0.059,Vector3(0.061,0.073,0.15),CLOTH[faction],0.023)
		for sign_ in [-1,1]:
			var mark := Vector3(0,1.28,-0.348) if sign_ < 0 else Vector3(0.09,1.34,0.216)
			var scale_ := 0.75 if sign_ < 0 else 0.54
			_solid(mark-Vector3.BACK*sign_*0.018,Vector3(0.3,0.3,0.035)*scale_,green,0.01)
			_solid(mark,Vector3(0.22,0.075,0.022)*scale_,Color.WHITE)
			_solid(mark,Vector3(0.075,0.22,0.024)*scale_,Color.WHITE)
	_mount(chest,key,"MedicalPack")

func fit(root: Node3D, faction: String, model: String) -> void:
	# Godot ersetzt die Punkte der GLB-Knotennamen durch Unterstriche.
	for bone in ["spine","shin_L","shin_R","chest"]:
		if bone=="chest" and model=="hero":
			continue
		var anchor := root.find_child("Equipment_"+bone,true,false) as MeshInstance3D
		if anchor == null:
			continue
		var key := "uniform/%s/%s" % [faction,bone]
		if not meshes.has(key):
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if bone=="chest":
				_collar(faction)
			elif bone=="spine":
				_belt(faction)
			else:
				_gaiter(faction,1.0 if bone=="shin_L" else -1.0)
		_mount(anchor,key,"Tailoring")
		var detail := anchor.get_node("Tailoring") as MeshInstance3D
		detail.visibility_range_end = 24.0
		detail.visibility_range_end_margin = 2.0
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model in ["inf","inf_at"]:
		var head := root.find_child("Equipment_head",true,false) as MeshInstance3D
		if head == null:
			return
		var key := "uniform/%s/head" % faction
		if not meshes.has(key):
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_headwear(faction)
		_mount(head,key,"Headwear")
		head.get_node("Headwear").visibility_range_end = 24.0

# Elliptische Stoffbahnen. Die Falte sinkt vorn ab und läuft seitlich aus.
func _fold(p: Vector3, radii: Vector2, h: float, tilt: float, sag: float, tint: Color) -> void:
	const STEPS := 32
	const WIDTH := [0.86,0.98,1.0,0.97,0.82]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in WIDTH.size():
		var t := j/4.0
		for i in STEPS:
			var a := TAU*i/STEPS
			var drape := maxf(0.0,cos(a+0.32*sin(p.y*48)))
			var y := tilt*sin(a)-sag*drape*drape+h*(t-0.5)
			y += h*(0.11*sin(3*a+2*t+p.y*37)+0.047*sin(6*a-t))
			var r: float = WIDTH[j]+0.034*sin(3*a+1.7*t+p.y*15)+0.015*cos(8*a+2*t)
			points.append(p+Vector3(r*radii.x*sin(a),y,r*radii.y*cos(a)))
	# Gemeinsame Normalen über die Naht hinweg. Vertiefungen bleiben dunkler.
	for j in WIDTH.size():
		for i in STEPS:
			var k := j*STEPS+i
			var across := points[j*STEPS+(i+1)%STEPS]-points[j*STEPS+posmod(i-1,STEPS)]
			var up := points[k+STEPS if j<4 else k]-points[k-STEPS if j>0 else k]
			normals.append(across.cross(up).normalized())
	st.set_uv(Vector2.ZERO)
	for j in 4:
		for i in STEPS:
			var a := j*STEPS+i
			var b := j*STEPS+(i+1)%STEPS
			for k: int in [a,a+STEPS,b,b,a+STEPS,b+STEPS]:
				st.set_normal(normals[k])
				st.set_color(tint.darkened(0.25*(1.0-sin(PI*floorf(float(k)/STEPS)*0.25))))
				st.add_vertex(points[k])

func _collar(f: String) -> void:
	var tint: Color = {"west":Color("#48576b"),"red":Color("#863a30"),"shadow":Color("#9f764a")}[f]
	var wide := f!="west"
	for i in (4 if wide else 3):
		var w := (0.191 if wide else 0.163)-i*0.021
		_fold(Vector3(0,1.464+i*0.026,0.007),Vector2(w,w*0.88),0.063,
			(-0.026 if f=="shadow" else 0.012)+0.012*sin(i*2.0),0.053 if wide else 0.032,tint.lightened(i*0.019))
	for side in [-1,1]:
		var top := Vector3(side*0.142,1.467,0.139)
		var low := Vector3(side*0.125,1.17,0.155)
		_beam(top,low,0.036,LEATHER)
		_solid(top.lerp(low,0.60),Vector3(0.055,0.044,0.048),ALLOY,0.006)
		_solid(top.lerp(low,0.60)+Vector3.BACK*0.01,Vector3(0.031,0.021,0.032),LEATHER)

func _belt(f: String) -> void:
	var fabric: Color = CLOTH[f]
	_solid(Vector3(0,1.018,0),Vector3(0.355,0.067,0.287),fabric,0.086,0.94)
	_solid(Vector3(0,0.979,0.158),Vector3(0.076,0.054,0.019),ALLOY,0.006)
	_solid(Vector3(0,0.979,0.169),Vector3(0.05,0.029,0.008),TRIM)
	for side in [-1.0,1.0]:
		var x: float = side*0.108
		var p := Vector3(x,0.961,0.135)
		_solid(p,Vector3(0.094,0.124,0.071),fabric.darkened(0.24),0.017,1.06)
		_solid(p+Vector3(0,0.034,0.009),Vector3(0.1,0.059,0.078),fabric,0.016,0.95)
		_solid(p+Vector3(0,0.019,0.05),Vector3(0.021,0.056,0.009),LEATHER)
		_solid(p+Vector3(0,0.006,0.056),Vector3(0.015,0.012,0.005),THREAD)
		var rear := Vector3(x*0.67,0.976,-0.153)
		_solid(rear,Vector3(0.116,0.097,0.056),fabric,0.018)
		_solid(rear,Vector3(0.022,0.10,0.065),LEATHER)
	# Kurzer, schräg auslaufender Überwurf über der Hüfte.
	if f=="shadow":
		for i in 3:
			_fold(Vector3(0,1.032+i*0.032,0),Vector2(0.192,0.17),0.056,0.025-i*0.018,0.014,fabric.lightened(0.04*i))

func _gaiter(f: String, side: float) -> void:
	var x := side*0.113
	var fabric: Color = CLOTH[f]
	var p := Vector3(x,0.308,-0.006)
	_fold(p+Vector3(0,0.105,0.018),Vector2(0.088,0.097),0.054,side*0.018,0.018,fabric)
	_fold(p+Vector3(0,-0.102,0),Vector2(0.085,0.09),0.06,-side*0.011,0.009,fabric.darkened(0.21))
	_solid(p,Vector3(0.144,0.203,0.154),fabric.darkened(0.22),0.05,1.13,Vector3(0,0,0.019))
	for i in 3:
		var band := p+Vector3(0,0.073-i*0.064,0.015-i*0.007)
		var w := 0.173-0.009*i
		_solid(band,Vector3(w,0.023,w+0.005),fabric if f=="shadow" else TRIM,0.048,1.02,Vector3.ZERO,Vector3(0.04,0,side*(0.11 if i%2 else -0.08)))
		if i!=1:
			_solid(band+Vector3(side*w*0.35,0,w*0.45),Vector3(0.022,0.025,0.012),ALLOY)
	if f=="west":
		_solid(p+Vector3(0,0.022,0.086),Vector3(0.086,0.155,0.032),fabric.lightened(0.22),0.014,1.23,Vector3(0,0,0.014))
		_solid(p+Vector3(0,0.057,0.114),Vector3(0.063,0.012,0.008),TRIM)

func _headwear(f: String) -> void:
	if f=="shadow":
		for i in 3:
			_fold(Vector3(0,1.598+i*0.025,0.02),Vector2(0.118,0.138),0.058,0.019-i*0.014,0.003,CLOTH[f].lightened(i*0.065))
	else:
		for s in [-1,1]:
			# Schmale Einsätze entlang des Schalenprofils
			var width := 0.129 if f=="west" else 0.136
			var last := Vector3.ZERO
			for point in [Vector3(0.83,1.774,-0.56),Vector3(0.8,1.806,-0.45),Vector3(0.67,1.837,-0.31),Vector3(0.46,1.857,-0.17)]:
				var next := Vector3(s*width*point.x,point.y,point.z*0.153-0.009)
				if last!=Vector3.ZERO:
					_beam(last,next,0.007,TRIM)
				last = next
			_beam(Vector3(s*0.127,1.75,0.02),Vector3(s*0.109,1.68,0.058),0.014,LEATHER)
	for s in [-1.0,1.0]:
		if f=="west":
			_beam(Vector3(s*0.089,1.78,0.115),Vector3(s*0.132,1.725,0.024),0.018,TRIM)
			_beam(Vector3(s*0.112,1.689,0.025),Vector3(s*0.068,1.607,0.062),0.013,LEATHER)
			_beam(Vector3(s*0.068,1.607,0.062),Vector3(0,1.564,0.09),0.013,LEATHER)
		elif f=="red":
			_beam(Vector3(s*0.08,1.81,0.112),Vector3(s*0.142,1.765,-0.019),0.023,LEATHER)
			_beam(Vector3(s*0.116,1.735,0.015),Vector3(s*0.081,1.62,0.055),0.015,LEATHER)
			_beam(Vector3(s*0.081,1.62,0.055),Vector3(0,1.578,0.081),0.015,LEATHER)
		else:
			_beam(Vector3(s*0.122,1.737,-0.018),Vector3(s*0.092,1.644,0.074),0.018,CLOTH[f])
