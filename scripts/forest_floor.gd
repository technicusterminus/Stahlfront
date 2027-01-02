extends RefCounted
## Eine Rosette pro Standort. Der Fernschnitt teilt sich die äußeren
## Blattspitzen mit der Nahansicht, lässt aber die einzelnen Fiedern weg.
var points := PackedVector3Array()
var normals := PackedVector3Array()
var shades := PackedColorArray()
var coords := PackedVector2Array()
var close := PackedInt32Array()
var distant := PackedInt32Array()

func _point(p: Vector3,n: Vector3,c: Color,uv := Vector2.ZERO) -> int:
	points.append(p)
	normals.append(n.normalized())
	shades.append(c)
	coords.append(uv)
	return points.size()-1

func rosette(dry: bool,tropical: bool) -> ArrayMesh:
	var blades := 17 if dry else 9
	for i in blades:
		var yaw := 2.39996*i
		var out := Vector3(cos(yaw),0,sin(yaw))
		var crosswise := out.cross(Vector3.UP)
		var tier := (i%4)/3.0
		var span := lerpf(0.33,0.87,tier)*(0.65 if dry else 1.0)
		var rise := (0.69-0.21*tier)*(1.0+0.23*cos(5.1*i))
		var radius := 0.022 if dry else (0.121 if tropical else 0.125)
		var base := out*(0.02+0.035*tier)-Vector3.UP*0.055
		var prev := 0
		var start := 0
		var left := 0
		var right := 0
		for j in 8:
			var t := j/7.0
			# Die inneren Blätter stehen aufrecht, äußere hängen im Bogen über.
			var p := base+out*(span*t*t)+Vector3.UP*(rise*t*(1.72-(0.64+0.72*tier)*t))
			p += crosswise*0.065*t*sin(yaw+t*3.1)
			var axis := (out*(2.0*span*t)+Vector3.UP*rise*(1.72-(1.28+1.44*tier)*t)).normalized()
			var n := crosswise.cross(axis)
			var color := Color(0.44,0.52,0.28).lerp(Color(1.0,0.98,0.63),t)
			var width := radius*(0.06+sin(PI*t)*(1.12-0.4*t))
			var edge := crosswise*(width if dry or tropical else 0.011*(1.2-t))
			var fold := sin(i*3.1+t*3.7)*0.43 if tropical else 0.0
			edge += n*width*fold
			var k := _point(p-edge*(0.66 if tropical and (i+3*j)%11==1 else 1.0),n-crosswise*0.37,color,Vector2(0,t))
			_point(p+edge*(0.58 if tropical and (i+5*j)%13==2 else 1.0),n+crosswise*0.37,color,Vector2(1,t))
			if tropical:
				_point(p+n*width*0.16,n-crosswise*fold,color,Vector2(0.5,t))
			if j==0:
				start = k
			elif tropical:
				close.append_array([prev,prev+2,k,k,prev+2,k+2,prev+2,prev+1,k+2,k+2,prev+1,k+1])
			else:
				close.append_array([prev,prev+1,k,k,prev+1,k+1])
			if j==3:
				left = k
				right = k+1
			if not dry and not tropical and j>0 and j<7:
				for side in [-1,1]:
					var across: Vector3 = crosswise*side
					var tip := p+(across+axis*0.51-n*0.22)*width
					var mid := _point(p+across*width*0.48+axis*0.056,n+across*0.28,color)
					var end := _point(tip,n+across*0.51,color.lightened(0.14))
					var root := k+int(side>0)
					close.append_array([root,mid,end,root,end,prev+int(side>0)])
					if j==3:
						if side<0:
							left = end
						else:
							right = end
			if j==7:
				distant.append_array([start,left,right,left,right,k])
			prev = k
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if tropical:
		arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = close
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{0.036:distant})
	return mesh
