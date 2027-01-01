extends RefCounted
## Mittlere Oberflächenströmung auf dem 2-m-Raster. Die Karten haben einen
## einheitlichen Wasserspiegel, deshalb liefern die Wasserläufe die Fließachse.
const Hand = preload("res://scripts/handmaps.gd")
const Maps = preload("res://scripts/maps.gd")
const RANGE := 2.0
## Dieselben vier Wellenzüge wie in water.gdshader, jeweils Richtung,
## Wellenzahl und Amplitude. Die Spieluhr hält beide Seiten synchron.
const WAVES := [Vector4(0.94,0.34,0.286,0.15),Vector4(-0.45,0.89,0.449,0.10),
	Vector4(0.62,-0.78,0.785,0.06),Vector4(-0.88,-0.47,1.257,0.035)]
var n: int
var velocity := PackedVector2Array()
var swell := PackedFloat32Array()
var texture: ImageTexture

func setup(t) -> void:
	n = t.SIZE/2
	velocity.resize(n*n)
	swell.resize(n*n)
	var pixels := PackedColorArray()
	pixels.resize(n*n)
	var depth := PackedFloat32Array()
	depth.resize(n*n)
	var edges := PackedFloat32Array()
	edges.resize(n*n)
	var lines: Array = []
	if t.spec.has("hand"):
		for w in Hand.shape(t.spec).waters:
			if w[2]<=14.0 and w[0].distance_to(w[1])>4.0*w[2]:
				lines.append([w[0],w[1],w[2]])
	else:
		for seg in t._ctx.segs:
			lines.append([seg[0],seg[1],t._ctx.chw])
	var h: PackedFloat32Array = t.heights
	for y in n:
		for x in n:
			var i := y*n+x
			depth[i] = maxf(0,t.WATER_Y-h[(2*y+1)*t.N+2*x+1])
			if depth[i]<=0.0:
				continue
			edges[i] = 18.0
			if x>0:
				edges[i] = minf(edges[i],edges[i-1]+2.0)
			if y>0:
				edges[i] = minf(edges[i],edges[i-n]+2.0)
	for y in range(n-1,-1,-1):
		for x in range(n-1,-1,-1):
			var i := y*n+x
			if x<n-1:
				edges[i] = minf(edges[i],edges[i+1]+2.0)
			if y<n-1:
				edges[i] = minf(edges[i],edges[i+n]+2.0)
	for y in n:
		for x in n:
			var i := y*n+x
			pixels[i] = Color(0.5,0.5,0,0)
			if depth[i]<=0.0:
				continue
			var p := Vector2(2*x+1-n,2*y+1-n)
			var v := _channel(p,t._ctx,lines)
			var strength := v.length()
			# Schwache Winddrift und langsame Umwälzung im offenen See.
			var drift := Vector2(0.16,0.05)+Vector2(-p.y,p.x).limit_length(45)*0.004
			v += drift*(1.0-smoothstep(0.0,0.85,strength))
			var bank := Vector2(edges[y*n+mini(x+1,n-1)]-edges[y*n+maxi(0,x-1)],
				edges[mini(y+1,n-1)*n+x]-edges[maxi(0,y-1)*n+x]).normalized()
			if v.dot(bank)<0.0:
				v -= bank*v.dot(bank)*(1.0-smoothstep(1.0,8.0,edges[i]))
			v *= smoothstep(0.0,1.15,depth[i])*(0.15+0.85*smoothstep(0,8,edges[i]))
			velocity[i] = v.limit_length(RANGE)
			swell[i] = (0.25+0.65*smoothstep(0.0,17.0,edges[i]))*(1.0-0.45*smoothstep(0.35,1.6,v.length()))*smoothstep(0.0,1.4,depth[i])
			pixels[i] = Color(0.5+velocity[i].x/(2*RANGE),0.5+velocity[i].y/(2*RANGE),
				minf(depth[i]/4.0,1.0),swell[i])
	if DisplayServer.get_name()!="headless":
		var image := Image.create_from_data(n,n,false,Image.FORMAT_RGBAF,pixels.to_byte_array())
		image.convert(Image.FORMAT_RGBAH)
		texture = ImageTexture.create_from_image(image)
		t.water_mat.set_shader_parameter("current_map",texture)

func _channel(p: Vector2,ctx: Dictionary,lines: Array) -> Vector2:
	var q: Vector2 = p/ctx.scale
	var river := Vector2.ZERO
	if ctx.layout>=4 and Maps.sea_dist(p,ctx)>8.0:
		return river
	match ctx.layout:
		4:
			return Vector2(-p.y,p.x).normalized()*0.43
		5:
			return Vector2.DOWN*1.52 if absf(absf(q.x)-41.0)<16.0 else Vector2.ZERO
		6:
			var incoming := Vector2(-0.18*signf(p.x),signf(p.y))
			if p.x*p.y>0:
				incoming = Vector2(signf(p.x),-0.18*signf(p.y))
			return incoming*0.68
		7:
			# Dieselbe Vierteldrehung wie in Maps._region_dist. Die Strömung
			# folgt dem Knick beider Schenkel bis ins innere Hafenbecken.
			var flip := -1.0 if q.x<0.0 else 1.0
			var arm := q*flip
			var turn := arm.y<0.0
			if turn:
				arm = Vector2(-arm.y,arm.x)
			var bend := smoothstep(-6.0,6.0,(41.0-arm.y)-(arm.x-15.0))
			var v := Vector2.LEFT.lerp(Vector2.UP,bend).normalized()
			return (Vector2(v.y,-v.x) if turn else v)*flip*1.12
		8:
			var t := minf(1,absf(q.y)/81.0)
			var slope := (41.0*PI/81.0)*cos(PI*t)*signf(q.x*q.y)
			return Vector2(slope,1.0).normalized()*1.62
	var weights := 0.0
	for line in lines:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
		var w := 1.0-smoothstep(line[2]*0.55,line[2]+6.0,d)
		if w<=0.0:
			continue
		var along := (b-a).normalized()
		# Der Uferkanal ist bereits ein zusammenhängender, geordneter Linienzug.
		if ctx.layout!=3 and (along.y< -0.001 or (absf(along.y)<=0.001 and along.x<0)):
			along = -along
		river += along*w
		weights += w
	var channel := 1.0 if ctx.R<0 or ctx.layout==3 else smoothstep(0.46*ctx.R,ctx.R+3.0,p.length())
	return river*(1.55*channel/maxf(1,weights))

func sample(at: Vector3) -> Vector2:
	var p := (Vector2(at.x,at.z)+Vector2.ONE*(n-1))*0.5
	if p.x<0 or p.y<0 or p.x>=n-1 or p.y>=n-1:
		return Vector2.ZERO
	var i := int(p.y)*n+int(p.x)
	var f := p-p.floor()
	return velocity[i].lerp(velocity[i+1],f.x).lerp(velocity[i+n].lerp(velocity[i+n+1],f.x),f.y)

## Mittelwert und Neigung der Wellen über der ganzen Wasserlinie. Ein
## langer Rumpf überspannt die kleinen Kämme, ein Jetski folgt ihnen.
func support(at: Vector3,heading: float,hull: Vector2,clock: float) -> Vector3:
	var center := Vector2(at.x,at.z)
	var p := (center+Vector2.ONE*(n-1))*0.5
	if p.x<0 or p.y<0 or p.x>=n-1 or p.y>=n-1:
		return Vector3.ZERO
	var i := int(p.y)*n+int(p.x)
	var f := p-p.floor()
	var factor := lerpf(lerpf(swell[i],swell[i+1],f.x),lerpf(swell[i+n],swell[i+n+1],f.x),f.y)
	var forward := Vector2(sin(heading),cos(heading))
	var across := Vector2(forward.y,-forward.x)
	var result := Vector3.ZERO
	for wave: Vector4 in WAVES:
		var k := Vector2(wave.x,wave.y)*wave.z
		var phase := center.dot(k)+clock*sqrt(9.8*wave.z)*0.3
		var span := k.dot(across)
		var length := k.dot(forward)
		var scale := wave.w*_sinc(span*hull.x)*_sinc(length*hull.y)
		result += Vector3(-length*cos(phase),sin(phase),span*cos(phase))*scale
	return result*factor

static func _sinc(x: float) -> float:
	return 1.0 if absf(x)<0.0001 else sin(x)/x

## Ein Teil der Querströmung wird durch Gegensteuern kompensiert.
func steer(at: Vector3,drive: Vector3) -> Vector3:
	var speed := drive.length()
	if speed<0.1:
		return drive
	var flow := sample(at)
	var dir := drive/speed
	var drift := Vector3(flow.x,0,flow.y)
	var thrust := drift.dot(dir)
	var cross := drift-dir*thrust
	return drive+dir*clampf(thrust,-speed*0.16,speed*0.16)+cross.limit_length(speed*0.25)*0.24
