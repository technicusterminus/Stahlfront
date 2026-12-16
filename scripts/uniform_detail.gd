extends "res://scripts/bodywork.gd"
## Kleine, mit den Gelenken bewegte Teile für die Nahansicht.
const CLOTH := {"west":Color("#566573"), "red":Color("#635d41"), "shadow":Color("#91663f")}
const LEATHER := Color("#443832")
const THREAD := Color("#bca77b")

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
	var last := PackedVector3Array()
	for j in 4:
		var ring := PackedVector3Array()
		var width: float = [0.91,1.0,0.98,0.87][j]
		for i in 28:
			var a := TAU*i/28
			var drape := maxf(0.0,cos(a+0.43*sin(p.y*48)))
			var y := tilt*sin(a)-sag*drape*drape+h*(j/3.0-0.5)
			var r := width+0.034*sin(3*a+0.6*j+p.y*15)
			ring.append(p+Vector3(r*radii.x*sin(a),y,r*radii.y*cos(a)))
		if j>0:
			var shade := tint.darkened(0.16) if j==1 else (tint.lightened(0.045) if j==3 else tint)
			for i in 28:
				var k := (i+1)%28
				var inner := Vector3(p.x,(ring[i].y+last[i].y)*0.5,p.z)
				_tri(last[i],last[k],ring[k],inner,shade)
				_tri(last[i],ring[k],ring[i],inner,shade)
		last = ring

func _collar(f: String) -> void:
	var tint: Color = {"west":Color("#48576b"),"red":Color("#863a30"),"shadow":Color("#9f764a")}[f]
	var wide := f!="west"
	for i in (4 if wide else 3):
		var w := (0.252 if wide else 0.206)-i*0.026
		_fold(Vector3(0,1.487+i*0.028,0.007),Vector2(w,w*0.95),0.064,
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
	_fold(p+Vector3(0,0.105,0.018),Vector2(0.099,0.108),0.072,side*0.018,0.025,fabric)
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
			_fold(Vector3(0,1.598+i*0.025,0.02),Vector2(0.134,0.14),0.045,0.012-i*0.009,0.006,CLOTH[f].lightened(i*0.065))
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
			_beam(Vector3(0,1.696,0.168),Vector3(s*0.098,1.694,0.14),0.007,TRIM)
			_beam(Vector3(s*0.099,1.71,0.133),Vector3(s*0.132,1.695,0.024),0.02,TRIM)
			_beam(Vector3(0,1.615,0.153),Vector3(s*0.078,1.642,0.147),0.017,TRIM)
		elif f=="red":
			_beam(Vector3(s*0.08,1.81,0.112),Vector3(s*0.142,1.765,-0.019),0.023,LEATHER)
			_beam(Vector3(s*0.116,1.735,0.015),Vector3(s*0.081,1.62,0.055),0.015,LEATHER)
			_beam(Vector3(s*0.081,1.62,0.055),Vector3(0,1.578,0.081),0.015,LEATHER)
		else:
			_beam(Vector3(s*0.122,1.737,-0.018),Vector3(s*0.092,1.644,0.074),0.018,CLOTH[f])
			for i in 3:
				var fold := Vector3(s*0.064,1.603+i*0.019,0.128)
				var shade: Color = CLOTH[f].lightened(0.09*i)
				_beam(Vector3(0,1.608+i*0.017,0.144),fold,0.016,shade)
				_beam(fold,Vector3(s*0.105,1.59+i*0.021,0.064),0.016,shade)
