extends "res://scripts/bodywork.gd"
## Drehteile mit glatten Mantelflächen, scharfen Stirnkanten und offenen Enden.
## Alle Teile einer Baugruppe landen im selben indizierten Netz.
const DARK := Color("#212527")
const STEEL := Color("#555d60")
const EDGE := Color("#a1a39c")
const SOOT := Color("#101213")
const BRASS := Color("#ab8052")
const RUBBER := Color("#282524")

func _init() -> void:
	super()
	vehicle_edges = true

func _turn(a: Vector3,b: Vector3,r: float,c: Color,end_radius := -1.0,opening := 0.0,steps := 16) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y)<0.99 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	var length := a.distance_to(b)
	var tip := end_radius if end_radius>=0 else r
	var profile := [Vector2.ZERO,Vector2(0,r),Vector2(length,tip),Vector2(length,opening)]
	var tones := [c.darkened(0.18),c,c.lightened(0.07)]
	if opening>0:
		var depth := minf(length*0.94,opening*3.4)
		profile.append(Vector2(length-depth,opening))
		profile.append(Vector2(length-depth,0))
		tones.append(DARK.darkened(0.48))
		tones.append(SOOT)
	st.set_uv(Vector2.ZERO)
	for j in profile.size()-1:
		var p: Vector2 = profile[j]
		var q: Vector2 = profile[j+1]
		var d := (q-p).normalized()
		st.set_color(tones[j])
		var prev := x
		for i in range(1,steps+1):
			var angle := TAU*i/steps
			var next := x*cos(angle)+y*sin(angle) if i<steps else x
			var n0 := prev*d.x-axis*d.y
			var n1 := next*d.x-axis*d.y
			var lo := a+axis*p.x
			var hi := a+axis*q.x
			if p.y>0:
				st.set_normal(n0)
				st.add_vertex(lo+prev*p.y)
				st.add_vertex(hi+prev*q.y)
				st.set_normal(n1)
				st.add_vertex(lo+next*p.y)
			if q.y>0:
				st.set_normal(n1)
				st.add_vertex(lo+next*p.y)
				st.set_normal(n0)
				st.add_vertex(hi+prev*q.y)
				st.set_normal(n1)
				st.add_vertex(hi+next*q.y)
			prev = next

func _pipe(points: Array,r: float,c: Color) -> void:
	for i in points.size()-1:
		var p: Vector3 = points[i]
		var q: Vector3 = points[i+1]
		var ext := (q-p).normalized()*r*0.45
		_turn(p-ext,q+ext,r,c,-1,0,8)

func _bolt(pos: Vector3,normal: Vector3,r := 0.023) -> void:
	_turn(pos-normal*r*0.15,pos+normal*r*0.56,r,EDGE,-1,0,6)

func _attach(parent: Node3D,key: String,label: String,offset := Transform3D.IDENTITY) -> MeshInstance3D:
	_mount(parent,key,label,offset)
	var mesh := parent.get_child(-1) as MeshInstance3D
	mesh.visibility_range_end = 63.0
	mesh.visibility_range_end_margin = 3.0
	return mesh
