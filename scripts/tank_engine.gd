extends "res://scripts/tank_parts.gd"
## Motordeck, Wartungszugänge und Abgasanlage in Wannenkoordinaten.
const M = preload("res://scripts/models.gd")

func fit(out: Dictionary,f: String,model: String) -> void:
	var key := "engine/"+f+"/"+model
	var heavy := model=="heavy_tank"
	var small := model=="scorpion"
	var z := -2.40 if model=="tank" else (-2.32 if heavy else (-1.815 if small else -2.15))
	var y := 1.77 if heavy else (1.135 if model=="tank" else 1.235)
	var w := 1.94 if heavy else (1.359 if small else 1.72)
	out.field_drive.outlet = Vector3(0.624,1.823,z+0.083) if small else Vector3(w*0.235,y-0.195,z-0.26)
	if not meshes.has(key):
		# UV2 trägt nur bei beweglichen Teilen die lokale Drehachse. Dadurch
		# bleiben Gitter und Schrauben fest und der Motor ein einziges Netz.
		st.set_uv2(Vector2.ZERO)
		var color: Color = PAINT[f]
		if f=="west":
			_west(z,model=="laser_tank")
		elif small:
			_open_engine(z)
		elif heavy or model=="flame_tank":
			_drums(z,heavy)
		else:
			# Beim Bären liegt der Staukorb dicht über dem Kühler.
			_vents(Vector3(0,1.323,-1.91),1.52,0.496,6,color)
			for s in [-1,1]:
				_vents(Vector3(s*1.225,1.208,-1.926),0.445,0.385,5,color)
		_rear(z,y,color,w)
	var parent: Node3D = out.get("chassis",out.root)
	var pack := _attach(parent,key,"PowerPack",M._rel(parent,out.root).affine_inverse())
	pack.extra_cull_margin = 0.12
	out.field_drive.engine = pack

func _vents(p: Vector3,w: float,depth: float,count: int,color: Color) -> void:
	_solid(p,Vector3(w,0.092,depth),color,0.041)
	_solid(p+Vector3.UP*0.046,Vector3(w-0.053,0.018,depth-0.051),SOOT,0.023)
	for j in count:
		var z := (j-(count-1)*0.5)*(depth-0.084)/count
		st.set_uv2(Vector2(p.y+0.071,-p.z-z))
		_solid(p+Vector3(0,0.071,z),Vector3(w-0.078,0.019,(depth-0.082)/count*0.92),STEEL,0,
			1,Vector3.ZERO,Vector3(0.52,0,0))
	st.set_uv2(Vector2.ZERO)
	for s in [-1,1]:
		_solid(p+Vector3(s*w*0.24,0.087,0),Vector3(0.021,0.029,depth-0.053),color)

func _fan(p: Vector3,r: float,c: Color) -> void:
	_turn(p-Vector3.UP*0.065,p+Vector3.UP*0.019,r,TRIM,r,0,24)
	_turn(p+Vector3.UP*0.01,p+Vector3.UP*0.059,r,c,r*0.957,r*0.867,32)
	st.set_uv2(Vector2(p.x,p.z))
	for i in 7:
		var a := i*TAU/7
		var point := p+Vector3(sin(a)*r*0.51,0.031,cos(a)*r*0.51)
		_solid(point,Vector3(0.384*r,0.015,0.65*r),Color("#929b9b"),0.008,1,Vector3.ZERO,Vector3(0,a+0.29,0.224))
	st.set_uv2(Vector2.ZERO)
	_turn(p,p+Vector3.UP*0.079,r*0.245,STEEL,r*0.201,0,14)
	_bolt(p+Vector3.UP*0.079,Vector3.UP,r*0.11)
	# Die Schutzgitter stehen über den Flügeln.
	for i in range(-3,4):
		var z := r*0.236*i
		var w := sqrt(r*r*0.88-z*z)
		_solid(p+Vector3(0,0.069,z),Vector3(w*2,0.014,0.012),DARK)
	for i in 8:
		var a := i*TAU/8
		_bolt(p+Vector3(sin(a)*r*0.909,0.059,cos(a)*r*0.909),Vector3.UP,0.013)

func _west(z: float,laser: bool) -> void:
	var y := 1.38 if laser else 1.238
	var p := Vector3(0,y,z+0.507)
	_solid(p,Vector3(1.68,0.128,0.875),PAINT.west,0.081,0.964)
	for side in [-1,1]:
		_fan(p+Vector3(side*0.384,0.088,0),0.333,PAINT.west.lightened(0.18))
		_vents(p+Vector3(side*1.07,-0.05,0.087),0.411,0.79,10,PAINT.west)
		for end in [-1,1]:
			var edge := p+Vector3(side*0.719,0.071,end*0.364)
			_solid(edge,Vector3(0.123,0.053,0.079),TRIM,0.011)
			_bolt(edge+Vector3.UP*0.028,Vector3.UP)
	_solid(p+Vector3.UP*0.065,Vector3(0.063,0.051,0.85),STEEL)

func _drums(z: float,heavy: bool) -> void:
	var r := 0.309 if heavy else 0.277
	var y := 1.85 if heavy else 1.372
	var back := z-0.295 if heavy else z-0.063
	var length := 1.421 if heavy else 1.021
	for side in [-1,1]:
		var start := Vector3(side*(1.0 if heavy else 0.901),y,back)
		var end := start+Vector3.BACK*length
		_turn(start,end,r,PAINT.red,-1,0,24)
		_turn(start,start-Vector3.BACK*0.035,r*0.96,STEEL,r*0.895)
		_turn(start-Vector3.BACK*0.034,start-Vector3.BACK*0.044,r*0.8,PAINT.red.darkened(0.18))
		for t in [0.045,0.265,0.735,0.955]:
			var p := start.lerp(end,t)
			_turn(p-Vector3.BACK*0.027,p+Vector3.BACK*0.027,r+0.013,TRIM,-1,0,20)
			_turn(p,p+Vector3.BACK*0.021,r+0.016,STEEL if heavy else Color("#bc4532"),-1,0,20)
		var cap := start.lerp(end,0.15)+Vector3.UP*r
		_turn(cap-Vector3.UP*0.022,cap+Vector3.UP*0.045,0.062,TRIM,-1,0,10)
		_solid(cap+Vector3.UP*0.042,Vector3(0.105,0.024,0.024),ALLOY)
		var p := start-Vector3.BACK*0.06
		_turn(p+Vector3.BACK*0.051,p-Vector3.BACK*0.047,0.099,TRIM,0.079,0,8)
		_pipe([p,p-Vector3.BACK*0.091,p+Vector3(-side*0.187,-0.226,-0.104),
			p+Vector3(-side*0.28,-0.26,0.37)],0.038,RUBBER)
	if heavy:
		_vents(Vector3(0,1.92,-2.262),1.37,0.38,4,PAINT.red)
		for side in [-1,1]:
			_vents(Vector3(side*1.46,1.355,-1.645),0.421,1.179,13,PAINT.red)
	else:
		_vents(Vector3(0,1.387,-1.775),0.969,0.77,9,PAINT.red)

func _open_engine(z: float) -> void:
	# Freiliegende Zylinderbänke, Krümmer, Leitungen und Luftfilter des Skorpions.
	var deck := Vector3(0,1.36,z+0.32)
	_solid(deck,Vector3(1.568,0.148,0.767),DARK,0.093)
	for s in [-1,1]:
		st.set_uv2(Vector2(3.0,0))
		var p := deck+Vector3(s*0.284,0.128,0)
		var roll: float = -s*0.32
		_solid(p,Vector3(0.368,0.211,0.663),STEEL,0.049,0.89,Vector3.ZERO,Vector3(0,0,roll))
		for j in 3:
			var head := p+Vector3(s*0.032,0.097,(j-1)*0.191)
			_solid(head,Vector3(0.317,0.083,0.162),Color("#824e34"),0.028,0.85,Vector3.ZERO,Vector3(0,0,roll))
			_bolt(head+Vector3(0,0.044,0),Vector3.UP)
			_pipe([head+Vector3(s*0.108,-0.074,0),head+Vector3(s*0.239,-0.063,0),
				head+Vector3(s*0.288,-0.145,-0.053)],0.041,BRASS.darkened(0.26))
		var stack := deck+Vector3(s*0.624,0.078,-0.237)
		_turn(stack,stack+Vector3.UP*0.316,0.118,STEEL,0.104)
		_turn(stack+Vector3.UP*0.21,stack+Vector3.UP*0.385,0.079,DARK,0.072,0.056)
		for h in [0.066,0.249]:
			_turn(stack+Vector3.UP*h,stack+Vector3.UP*(h+0.037),0.127,TRIM)
		_pipe([stack,stack+Vector3.BACK*0.47,stack+Vector3(0,0.056,0.53)],0.055,STEEL)
		st.set_uv2(Vector2.ZERO)
		_vents(deck+Vector3(s*0.966,-0.282,0.103),0.353,0.655,7,PAINT.shadow)
	st.set_uv2(Vector2(3.0,0))
	_pipe([deck+Vector3(0,0.061,-0.325),deck+Vector3(0,0.277,-0.207),
		deck+Vector3(0,0.281,0.224),deck+Vector3(0,0.069,0.355)],0.062,RUBBER)
	# Sichtbare Riemenscheibe am hinteren Ende der Zylinderbänke.
	var pulley := deck+Vector3(0,0.151,-0.406)
	_turn(pulley+Vector3.BACK*0.115,pulley,0.145,RUBBER,0.148,0,24)
	st.set_uv2(Vector2(-3.0,pulley.y))
	_turn(pulley,pulley+Vector3.FORWARD*0.036,0.126,STEEL,0.116,0,18)
	for i in 3:
		var axis := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/3)
		_beam(pulley+Vector3.FORWARD*0.045,pulley+Vector3.FORWARD*0.045+axis*0.105,0.026,EDGE)
	_bolt(pulley+Vector3.FORWARD*0.049,Vector3.FORWARD,0.047)
	st.set_uv2(Vector2.ZERO)
	for x in [-0.71,0.71]:
		var a := deck+Vector3(x,0,-0.364)
		_pipe([a,a+Vector3.UP*0.212,a+Vector3(0,0.237,0.645),a+Vector3.BACK*0.726],0.024,STEEL)

func _rear(z: float,y: float,color: Color,w: float) -> void:
	var p := Vector3(0,y-0.23,z)
	_solid(p,Vector3(w,0.464,0.24),color,0.083,0.958,Vector3(0,0,0.044))
	for s in [-1,1]:
		var exhaust := p+Vector3(w*s*0.235,0.035,-0.123)
		_solid(exhaust,Vector3(w*0.385,0.24,0.084),SOOT,0.014)
		for i in 4:
			st.set_uv2(Vector2(-exhaust.y-i*0.055+0.081,-exhaust.z+0.078))
			_solid(exhaust+Vector3(0,i*0.055-0.081,-0.078),Vector3(w*0.377,0.024,0.114),
				STEEL.darkened(0.24),0.01,1,Vector3.ZERO,Vector3(-0.49,0,0))
		st.set_uv2(Vector2.ZERO)
		var edge := p+Vector3(s*w*0.445,-0.113,-0.113)
		_solid(edge,Vector3(0.123,0.139,0.092),TRIM,0.016)
		_solid(edge-Vector3.BACK*0.047,Vector3(0.098,0.071,0.027),Color("#b64229"))
		for i in 3:
			_bolt(p+Vector3(s*w*(0.08+i*0.157),-0.156,-0.121),Vector3.FORWARD)
