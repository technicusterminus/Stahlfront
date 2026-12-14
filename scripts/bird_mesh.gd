extends RefCounted
## Drei gemeinsam genutzte Netze je Art. Lokale Flugrichtung ist +Z.
static var cache := {}
var st := SurfaceTool.new()

func _start() -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish() -> ArrayMesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.84
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	st.index()
	return st.commit()

# Spindeln mit versetzten Querschnitten für Schnabel, Rumpf und Schwungfedern.
func _shape(a: Vector3, b: Vector3, width: float, depth: float, col: Color, bend := 0.0, rings := 6, sides := 9) -> void:
	var axis := (b-a).normalized()
	var right := Vector3.UP.cross(axis).normalized()
	var up := axis.cross(right)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in rings+1:
		var t := float(i)/rings
		var center := a.lerp(b,t) + Vector3.UP * (4.0*t*(1.0-t)*bend)
		var radius := sin(t*PI)
		for j in sides:
			var phi := TAU*j/sides
			var u := right*cos(phi)
			var v := up*sin(phi)
			points.append(center + (u*width + v*depth)*radius)
			normals.append(((u/width + v/depth)*radius - axis*cos(t*PI)*2.0/a.distance_to(b)).normalized())
	for i in rings:
		for j in sides:
			var k := i*sides+j
			var l := i*sides+(j+1)%sides
			for idx in [k,k+sides,l,l,k+sides,l+sides]:
				st.set_normal(normals[idx])
				st.set_color(col.lightened(0.045) if normals[idx].y>0.3 else col)
				st.add_vertex(points[idx])

func _build(kind: String) -> Array:
	var duck := kind=="duck"
	var eagle := kind=="eagle"
	var gull := kind=="gull"
	var coat: Color = {"crow":Color("252935"),"eagle":Color("684228"),"gull":Color("f1f1ea"),"duck":Color("927259")}[kind]
	var head := Color("184537") if duck else (Color("835937") if eagle else coat)
	var tip := Color("232532") if gull else coat.darkened(0.45)
	var beak := Color("373944") if kind=="crow" else Color("dc9b37")
	_start()
	_shape(Vector3(0,0,-0.25),Vector3(0,0,0.22),0.082,0.089,coat,0.01,9,12)
	_shape(Vector3(0,-0.02,-0.17),Vector3(0,0.023,0.18),0.074,0.078,coat.lightened(0.13),-0.012)
	var z := 0.315 if duck else 0.22
	_shape(Vector3(0,0.02,0.09),Vector3(0,0.052,z),0.055,0.058,coat)
	_shape(Vector3(0,0.043,z-0.104),Vector3(0,0.04,z+0.061),0.054,0.048,head,0.009,8,12)
	if eagle:
		_shape(Vector3(0,0.043,z+0.026),Vector3(0,0.039,z+0.098),0.024,0.016,Color("b7823e"),0.008)
		_shape(Vector3(0,0.054,z+0.076),Vector3(0,0.015,z+0.105),0.013,0.012,Color("37312b"),0.006)
	else:
		_shape(Vector3(0,0.041,z+0.032),Vector3(0,0.019,z+0.128),0.034 if duck else 0.018,0.011 if duck else 0.016,beak,0.004)
	for s in [-1.0,1.0]:
		_shape(Vector3(0.046*s,0.056,z-0.022),Vector3(0.033*s,0.05,z+0.043),0.008,0.013,head.darkened(0.42))
		_shape(Vector3(0.048*s,0.056,z-0.006),Vector3(0.048*s,0.056,z+0.012),0.006,0.008,Color("100d09"),0,4,6)
		if eagle:
			_shape(Vector3(0.044*s,0.073,z-0.036),Vector3(0.032*s,0.061,z+0.043),0.009,0.007,head.lightened(0.14))
	for i in range(-3,4):
		_shape(Vector3(0,0,-0.11),Vector3(i*0.032,0.0,-0.38+absf(i)*0.013),0.035,0.009,tip.lightened(0.018*(i+3)),0.014,5,6)
	var meshes := [_finish()]
	for side in [-1.0,1.0]:
		_start()
		var span := 0.83 if eagle else (0.71 if gull else 0.56)
		var elbow := Vector3(side*span*0.56,0.052,0.045)
		_shape(Vector3.ZERO,elbow,0.112,0.028,coat,0.018)
		var wing := Color("b6c3cd") if gull else coat
		for i in 14:
			var t := i/13.0
			var root := Vector3(0,0.01,0.02).lerp(elbow,minf(1.0,t*1.45))
			var reach := 0.11 + 0.89 * sin(t * 1.57)
			var sweep := lerpf(-0.22,0.08,pow(t,2.6)) if eagle else lerpf(-0.19,-0.055,t*t)
			if gull:
				sweep -= 0.12*t*t
			var end := Vector3(side*span*reach,0.018+0.036*sin(t*PI),sweep)
			var shade := wing.lerp(tip,smoothstep(0.45,0.91,t))
			_shape(root,end,0.047 if i<9 else 0.031,0.011,shade.lightened(0.025*(i%3)),0.012,5,6)
			var covert := root.lerp(end,0.64) + Vector3.UP*0.023
			_shape(root+Vector3.UP*0.012,covert,0.036,0.009,wing.darkened(0.06*(i%4)),0.012,4,5)
			if eagle:
				_shape(covert,end.lerp(root,0.107)+Vector3.UP*0.008,0.002,0.002,Color("966738"),0,3,4)
		_shape(Vector3(side*0.04,0.015,0.05),elbow,0.087,0.031,wing,0.022)
		_shape(elbow,Vector3(side*span*0.92,0.03,0.04 if eagle else -0.07),0.058,0.018,wing,0.014)
		meshes.append(_finish())
	return meshes

func create(kind: String) -> Dictionary:
	if not cache.has(kind):
		cache[kind] = _build(kind)
	var nodes := []
	for mesh in cache[kind]:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		if not nodes.is_empty():
			nodes[0].add_child(part)
		nodes.append(part)
	nodes[0].scale = Vector3.ONE * (2.15 if kind=="eagle" else 1.26)
	return {"node":nodes[0],"wl":nodes[1],"wr":nodes[2]}
