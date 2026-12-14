extends "res://scripts/bodywork.gd"
## Kleine, mit den Gelenken bewegte Teile für die Nahansicht.
const CLOTH := {"west":Color("#566573"), "red":Color("#635d41"), "shadow":Color("#91663f")}
const LEATHER := Color("#443832")
const THREAD := Color("#bca77b")

func fit(root: Node3D, faction: String, model: String) -> void:
	# Godot ersetzt die Punkte der GLB-Knotennamen durch Unterstriche.
	for bone in ["spine","shin_L","shin_R"]:
		var anchor := root.find_child("Equipment_"+bone,true,false) as MeshInstance3D
		if anchor == null:
			continue
		var key := "uniform/%s/%s" % [faction,bone]
		if not meshes.has(key):
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			if bone=="spine":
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
		for i in 4:
			_solid(Vector3(0,1.032+i*0.022,0),Vector3(0.365,0.032,0.31),fabric.lightened(0.04*i),0.091,0.97,Vector3.ZERO,Vector3(0,0,0.09-0.05*i))

func _gaiter(f: String, side: float) -> void:
	var x := side*0.113
	var fabric: Color = CLOTH[f]
	var p := Vector3(x,0.308,-0.006)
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
	for s in [-1.0,1.0]:
		if f=="west":
			_beam(Vector3(0,1.717,0.177),Vector3(s*0.098,1.721,0.163),0.014,TRIM)
			_beam(Vector3(s*0.099,1.72,0.163),Vector3(s*0.132,1.695,0.024),0.02,TRIM)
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
