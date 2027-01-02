extends RefCounted
## Unregelmäßige Rindenringe an Stamm, Aststummeln und Wurzelanläufen.
var st := SurfaceTool.new()

func mesh(stump: bool) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if stump:
		_bough([Vector3(0,-0.13,0),Vector3(0,0.12,0),Vector3(0.03,0.31,0),Vector3(0.042,0.51,0.02)],[0.44,0.33,0.282,0.254],17)
		for i in 7:
			var a := i*TAU/7+0.26*sin(7.7*i)
			var d := Vector3(cos(a),0,sin(a))
			var side := Vector3(d.z,0,-d.x)
			var bend := side*sin(i*4.8)
			_bough([d*0.18+Vector3.UP*(0.26+sin(5.1*i)*0.065),d*0.31+Vector3.UP*0.137,
				d*0.49+bend*0.11+Vector3.UP*(0.059+0.05*cos(i*2.91)),d*(0.78+0.17*sin(i*1.7))+bend*0.12-Vector3.UP*0.064],
				[0.124,0.092,0.048,0.008],7)
		for i in 5:
			var d := Vector3(cos(i*1.17),0,sin(i*1.17))
			_bough([d*0.214+Vector3.UP*0.39,d*0.24+Vector3.UP*(0.55+0.086*cos(4.0*i))],[0.049,0.009],5)
	else:
		_bough([Vector3(-1.35,0.20,0),Vector3(-0.88,0.22,0.03),Vector3(-0.32,0.20,0.04),
			Vector3(0.69,0.19,-0.03),Vector3(1.38,0.155,0.08)],[0.269,0.245,0.216,0.18,0.156],14)
		for i in 5:
			var p := Vector3(-1.06+i*0.493,0.21,0)
			var d := Vector3(0.28,0.23+0.14*cos(3.2*i),0.41*sin(4.5*i+2.0))
			_bough([p,p+d*0.69,p+d+Vector3(0.12,0.09,0)],[0.093,0.058,0.029],7)
	var result := st.commit()
	result.resource_name = "RootStock" if stump else "Windfall"
	return result

func _vertex(pos: Vector3,n: Vector3,uv: Vector2,face := false) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(Vector2(1.0 if face else 0.0,0))
	st.add_vertex(pos)

func _bough(points: Array,radii: Array,sides: int) -> void:
	var axis: Vector3 = points[0].direction_to(points.back())
	var u := axis.cross(Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	var ring := PackedVector3Array()
	var prev := PackedVector3Array()
	var radial := PackedVector3Array()
	var angle := TAU/sides
	for i in sides:
		radial.append(u*cos(i*angle)+v*sin(i*angle))
	var along := 0.0
	for k in points.size():
		ring = PackedVector3Array()
		for i in sides:
			var r: float = radii[k]*(1.0+0.098*sin(7.92*i+0.5*k)+0.061*cos(i*14.5))
			var split := 0.0
			if k==points.size()-1:
				split = r*(0.19*sin(i*1.73)+0.13*cos(i*2.7))
			ring.append(points[k]+radial[i]*r+axis*split)
		if k>0:
			var length: float = points[k].distance_to(points[k-1])
			for i in sides:
				var j := (i+1)%sides
				var a := float(i)/sides
				var b := float(i+1)/sides
				_vertex(prev[i],radial[i],Vector2(a,along))
				_vertex(ring[i],radial[i],Vector2(a,along+length))
				_vertex(prev[j],radial[j],Vector2(b,along))
				_vertex(prev[j],radial[j],Vector2(b,along))
				_vertex(ring[i],radial[i],Vector2(a,along+length))
				_vertex(ring[j],radial[j],Vector2(b,along+length))
			along += length
		if k==0 or k==points.size()-1:
			var normal := -axis if k==0 else axis
			for i in sides:
				_vertex(points[k],normal,Vector2.ZERO,true)
				for j in [i,(i+1)%sides] if k==0 else [(i+1)%sides,i]:
					_vertex(ring[j],normal,Vector2.from_angle(j*angle),true)
		prev = ring
