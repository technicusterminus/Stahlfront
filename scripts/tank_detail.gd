extends "res://scripts/tank_parts.gd"
## Die Mündung ist der lokale Ursprung des beweglichen Rohres. Blende, Optik
## und Staukorb sitzen am Turm, der Motorraum bleibt auf der Wanne.

static func fit(out: Dictionary,f: String,model: String) -> void:
	if not out.turret:
		return
	var kind := f+"/"+model
	var twin := model=="heavy_tank"
	if out.has("barrel"):
		# Nur die importierte Baugruppe ersetzen, nie das geteilte GLB ändern.
		out.barrel.free()
	if twin:
		# Der alte GLB-Marker liegt unten in der Wanne. Für die Flugdauer
		# der Salve bleibt der bisherige Bezugspunkt erhalten.
		out.range_origin = out.muzzle
		out.muzzle = Vector3(-0.35,0.40,4.84)
	out.field_drive = load("res://scripts/field_drive.gd").new(model,out.muzzle)
	out.gun_cradle = Node3D.new()
	out.gun_cradle.name = "GunCradle"
	out.turret.add_child(out.gun_cradle)
	out.barrel = new().gun(out.gun_cradle,kind,f,model,out.muzzle)
	if twin:
		out.second_barrel = new().gun(out.gun_cradle,kind,f,model,Vector3(0.35,0.40,4.84))
	new().turret(out,kind,f,model)
	load("res://scripts/tank_engine.gd").new().fit(out,f,model)
	load("res://scripts/hull_motion.gd").new().fit(out,f,model)

func gun(t: Node3D,kind: String,f: String,model: String,tip: Vector3) -> MeshInstance3D:
	var key := "gun/"+kind
	var length := tip.z-float({"tank":1.33,"heavy_tank":1.36,"scorpion":0.83}.get(model,1.02))
	if not meshes.has(key):
		if model=="laser_tank":
			_laser(length)
		elif model=="flame_tank":
			_flame(length)
		else:
			_cannon(length,f,model)
	var tube := _attach(t,key,"MainGun" if tip.x<=0.0 else "SecondGun",Transform3D(Basis.IDENTITY,tip))
	tube.visibility_range_end = 0
	return tube

# Alle Maße entlang der Rohrachse relativ zur Mündung.
func _sleeve(back: float,front: float,r: float,c: Color,tip := -1.0,opening := 0.0) -> void:
	_turn(Vector3.FORWARD*back,Vector3.FORWARD*front,r,c,tip,opening,20)

func _cannon(length: float,f: String,model: String) -> void:
	var heavy := model=="heavy_tank"
	var r := 0.108 if heavy else (0.079 if f=="shadow" else 0.088)
	var mantle := 0.22 if f=="west" else (0.31 if f=="shadow" else 0.43)
	var color: Color = PAINT[f].darkened(0.09)
	_sleeve(length,0.012,r*1.41,STEEL,r,r*0.71)
	_sleeve(length,length*0.82,r*1.84,DARK,r*1.68)
	_sleeve(length*0.89,length*0.63,r*1.63,color,r*1.52)
	var evac := length*(0.54 if f=="west" else 0.61)
	var half := length*0.095
	_sleeve(evac+half+0.07,evac+half,r*1.35,STEEL,r*1.8)
	_sleeve(evac+half,evac-half,r*1.79,color.lightened(0.09))
	_sleeve(evac-half,evac-half-0.085,r*1.79,STEEL,r*1.21)
	for z in [evac+half,evac-half+0.042]:
		_sleeve(z,z-0.042,r*1.86,DARK)
		_sleeve(z-0.012,z-0.024,r*1.88,ALLOY)
	if f=="west":
		# Geteilte Thermohülle und schmale Referenzoptik am Rohrende.
		_sleeve(evac-half-0.074,0.34,r*1.34,color,r*1.16)
		for z in [0.39,0.87,1.34]:
			_sleeve(z,z-0.038,r*1.36,DARK)
		_solid(Vector3(0,0.117,-0.149),Vector3(0.103,0.096,0.13),TRIM,0.016,0.86)
		_solid(Vector3(0,0.116,-0.21),Vector3(0.077,0.046,0.018),GLASS)
		_sleeve(mantle,0.048,r*1.36,STEEL,r*1.27)
		_sleeve(0.048,0,r*1.27,ALLOY,r*1.13,r*0.79)
	else:
		# Seitlich offene Mündungsbremse mit durchgehendem Innenrohr.
		var size := r*1.62
		_sleeve(mantle+0.066,mantle,r*1.08,STEEL,size)
		var count := 2 if f=="shadow" else 3
		var pitch := (mantle-0.068)/count
		for i in count:
			var z := mantle-i*pitch
			_sleeve(z,z-0.042,size,DARK if i==0 else STEEL)
		for s in [-1,1]:
			_solid(Vector3(0,s*size*0.8,-mantle*0.5),Vector3(size*1.28,size*0.38,mantle-0.02),TRIM,0.012)
		_sleeve(0.069,0,size,STEEL,size*0.91,r*0.76)
	_sleeve(length*0.805,length*0.79,r*1.69,EDGE)

func _laser(length: float) -> void:
	_sleeve(length,0.06,0.188,TRIM,0.15)
	for i in 8:
		var rot := Vector3.BACK*(i*PI/4)
		var p := Vector3.UP.rotated(Vector3.BACK,rot.z)*0.178
		_solid(p+Vector3.FORWARD*1.15,Vector3(0.117,0.094,1.14),PAINT.west,0.02,0.86,Vector3.ZERO,rot)
	for z in [1.73,1.63,1.53,0.85,0.74,0.63]:
		_sleeve(z,z-0.046,0.234,STEEL)
	_sleeve(0.58,0.27,0.214,PAINT.west,0.182)
	_sleeve(0.28,0.21,0.19,DARK)
	_sleeve(0.20,0.052,0.195,STEEL,0.212)
	_sleeve(0.06,0,0.215,TRIM,0.2,0.147)
	_sleeve(0.04,0.021,0.142,Color("#2285af"),0.136)
	_sleeve(0.023,0.012,0.085,Color("#54e2ff"))

func _flame(length: float) -> void:
	_sleeve(length,0.064,0.185,STEEL,0.112)
	for i in 6:
		var z := 0.81-i*0.109
		_sleeve(z,z-0.047,0.196,TRIM,0.19)
	for i in 6:
		var angle := i*TAU/6
		var p := Vector3.UP.rotated(Vector3.BACK,angle)*0.191
		_solid(p+Vector3.FORWARD*0.527,Vector3(0.084,0.036,0.58),STEEL,0.011,1,Vector3.ZERO,Vector3.BACK*angle)
	_sleeve(0.25,0.156,0.16,BRASS,0.125)
	_sleeve(0.16,0,0.126,DARK,0.094,0.07)
	_pipe([Vector3(0.16,-0.1,-0.86),Vector3(0.18,-0.168,-0.67),Vector3(0.147,-0.147,-0.18),
		Vector3(0.072,-0.127,-0.10)],0.031,BRASS)
	_turn(Vector3(0.076,-0.126,-0.116),Vector3(0.052,-0.115,-0.009),0.041,STEEL,0.031,0.023,10)

func turret(out: Dictionary,kind: String,f: String,model: String) -> void:
	var key := "turret/"+kind
	if not meshes.has(key):
		var color: Color = PAINT[f]
		var heavy := model=="heavy_tank"
		var pos: Vector3 = out.field_drive.pivot
		pos.x = out.muzzle.x
		for i in (2 if heavy else 1):
			var p := Vector3(-pos.x if i else pos.x,pos.y,pos.z)
			var r := 0.266 if model=="laser_tank" else (0.227 if heavy else 0.204)
			_turn(p-Vector3.BACK*0.2,p+Vector3.BACK*0.18,r*1.19,color,r)
			for j in 4:
				var a := p+Vector3.BACK*(j*0.049+0.031)
				_turn(a,a+Vector3.BACK*0.031,r*(1.17-0.036*j),RUBBER)
			_turn(p+Vector3.BACK*0.207,p+Vector3.BACK*0.256,r*1.05,STEEL,r*0.96,r*0.84)
		if model=="tank" or heavy:
			_command_station(f,heavy)
		if heavy:
			_trunnions()
		_protection(f,model)
	_attach(out.turret,key,"TurretGear")

func _command_station(f: String,heavy: bool) -> void:
	var west := f=="west"
	var color: Color = PAINT[f]
	var base := Vector3(0.38,0.70,-0.36) if west else (Vector3(0.60,0.89,-0.30) if heavy else Vector3(0.45,0.865,-0.25))
	# Kranz mit einzelnen Winkelspiegeln, Scharnier und Lukengriff.
	_turn(base-Vector3.UP*0.105,base+Vector3.UP*0.09,0.325,TRIM,0.314)
	_turn(base+Vector3.UP*0.084,base+Vector3.UP*0.137,0.34,color,0.318)
	_turn(base+Vector3.UP*0.128,base+Vector3.UP*0.175,0.249,color.lightened(0.07),0.225)
	for i in 10:
		var a := i*TAU/10
		var p := base+Vector3(sin(a)*0.314,0.033,cos(a)*0.314)
		_solid(p,Vector3(0.144,0.071,0.035),GLASS,0.007,1,Vector3.ZERO,Vector3.UP*a)
	_turn(base+Vector3(-0.175,0.17,-0.188),base+Vector3(0.175,0.17,-0.188),0.036,STEEL,-1,0,10)
	_pipe([base+Vector3(-0.092,0.16,0.075),base+Vector3(-0.092,0.222,0.075),
		base+Vector3(0.092,0.222,0.075),base+Vector3(0.092,0.16,0.075)],0.016,STEEL)
	var sight := Vector3(-0.43,0.726,0.187) if west else (Vector3(-0.60,1.14,-0.10) if heavy else Vector3(-0.55,0.79,0.6))
	_turn(sight-Vector3.UP*0.138,sight+Vector3.UP*0.08,0.217,TRIM,0.205)
	_solid(sight+Vector3.UP*0.16,Vector3(0.427,0.282,0.452),color,0.08,0.91)
	_solid(sight+Vector3(0,0.16,0.212),Vector3(0.354,0.21,0.081),DARK,0.024)
	_solid(sight+Vector3(0,0.17,0.26),Vector3(0.268,0.14,0.023),GLASS)
	_solid(sight+Vector3(0,0.29,0.059),Vector3(0.44,0.042,0.53),color.lightened(0.11),0.046)
	# Lafette, Munitionskasten und Schutzschild der Sekundärwaffe.
	var mount := base+Vector3(0,0.311,0.294) if west or heavy else Vector3(0.45,1.0,0.158)
	_turn(mount-Vector3.UP*0.25,mount,0.076,STEEL,0.05,0,10)
	_solid(mount,Vector3(0.16,0.14,0.454),DARK,0.021)
	_solid(mount+Vector3(0.163,0.001,-0.065),Vector3(0.201,0.201,0.32),color,0.026)
	_solid(mount+Vector3(0.163,0.082,-0.065),Vector3(0.212,0.032,0.331),STEEL,0.024)
	_solid(mount+Vector3(-0.124,0.068,0.1),Vector3(0.07,0.272,0.263),color,0.018,0.76,Vector3(-0.023,0,0))
	_turn(mount+Vector3.BACK*0.2,mount+Vector3.BACK*0.524,0.058,STEEL,0.048,0,12)
	_turn(mount+Vector3.BACK*0.52,mount+Vector3.BACK*1.024,0.03,DARK,0.026,0,10)
	_turn(mount+Vector3.BACK*1.019,mount+Vector3.BACK*1.112,0.042,STEEL,0.042,0.029,10)
	for i in 4:
		var p := mount+Vector3.BACK*(0.262+i*0.066)
		_turn(p,p+Vector3.BACK*0.019,0.06,DARK,-1,0,10)

func _trunnions() -> void:
	for side in [-1,1]:
		var axis: Vector3 = Vector3.RIGHT*side
		var pivot := Vector3(0.728*side,0.4,1.45)
		_turn(pivot-axis*0.085,pivot+axis*0.035,0.376,TRIM,0.361,0,24)
		_turn(pivot+axis*0.034,pivot+axis*0.069,0.321,PAINT.red,0.303,0,24)
		_turn(pivot+axis*0.068,pivot+axis*0.099,0.163,STEEL,0.131)
		for i in 8:
			var angle := i*TAU/8
			_bolt(pivot+axis*0.069+Vector3(0,sin(angle)*0.231,cos(angle)*0.231),axis,0.032)
		_solid(Vector3(side*0.386,0.718,1.4),Vector3(0.714,0.149,0.542),PAINT.red,0.073,0.955)
		_solid(Vector3(side*0.386,0.79,1.4),Vector3(0.634,0.022,0.391),STEEL,0.046)
	# Gepanzerter Sockel unter dem Kommandantenvisier.
	_solid(Vector3(-0.60,0.98,-0.1),Vector3(0.703,0.402,0.692),PAINT.red,0.089,0.94)
	for s in [-1,1]:
		_solid(Vector3(-0.60+s*0.341,0.99,-0.1),Vector3(0.034,0.091,0.421),GLASS)
	_solid(Vector3(-0.60,1.015,0.236),Vector3(0.495,0.081,0.037),GLASS)

func _protection(f: String,model: String) -> void:
	var heavy := model=="heavy_tank"
	var small := model=="scorpion"
	var color: Color = PAINT[f]
	var wide := model=="tank" or heavy
	var half := (1.09 if heavy else 1.01) if wide else (0.71 if small else 0.859)
	var depth := (1.33 if wide else (0.80 if small else 0.97))
	var h := 0.438 if heavy else 0.315
	for s in [-1,1]:
		# Stirnmodule folgen der Wölbung des Turms. Zwischenräume lassen die
		# Befestigungsschiene und die Kontur der Grundpanzerung sichtbar.
		var count := 2 if small else 3
		var a0 := 0.745 if heavy else (0.445 if f=="red" and wide else 0.48)
		for i in count:
			var a: float = s*(a0+i*(0.30 if heavy else (0.272 if f=="red" and wide else 0.349)))
			var p := Vector3((half+0.034)*sin(a),h,(depth+0.035)*cos(a))
			var size := Vector3((0.357 if heavy else 0.383)*half,0.42 if heavy else 0.345,0.216)
			if f=="red" and model=="tank":
				size.x *= 0.78
			var rot := Vector3(-0.285,a,0)
			_solid(p,size,color.lightened(0.035*i),0.047,0.94,Vector3.ZERO,rot)
			var n := Basis.from_euler(rot).z
			var edge := p+n*0.111
			_solid(edge,Vector3(size.x*0.81,size.y*0.76,0.025),color.darkened(0.19),0.009,1,Vector3.ZERO,rot)
			for sign_ in [-1,1]:
				_bolt(edge+n*0.018+Basis.from_euler(rot)*Vector3(sign_*size.x*0.301,0.064,0),n,0.018)
		var rack := Vector3(s*(half-0.042),h+0.142,-depth*0.44)
		if small and s==1:
			rack.y += 0.089
		var axis := Vector3(0.736*s,0.69,0.29).normalized()
		_solid(rack,Vector3(0.245,0.172,0.548),TRIM,0.038)
		for j in 3:
			var foot := rack+Vector3(0,0,(j-1)*0.167)
			_turn(foot,foot+axis*0.284,0.069,STEEL,0.075,0,10)
			_turn(foot+axis*0.25,foot+axis*0.319,0.081,TRIM,0.08,0.059,12)
		var a := Vector3(s*half*0.72,h+0.156,-depth*0.86)
		_pipe([a,a+Vector3(0,0.126,-0.172),a+Vector3(-s*0.25,0.126,-0.172),
			a+Vector3(-s*0.25,0,0)],0.022,STEEL)
	# Gepäck am Turmheck. Bei Rot liegen die Gurte über dem vorhandenen Staukorb.
	var z := -depth-0.114 if not wide else (-1.555 if f=="red" else -1.397)
	var y := 0.623 if heavy else (0.395 if f=="red" and wide else 0.507)
	var back := Vector3(0,y,z)
	var w := 0.98 if small else 1.32
	_solid(back,Vector3(w,0.308,0.34),color.darkened(0.24),0.058)
	for i in 3:
		var box := back+Vector3((i-1)*w*0.321,0.046,-0.094)
		_solid(box,Vector3(w*0.307,0.304,0.335),color,0.055,0.95)
		_solid(box+Vector3(0,0.113,0),Vector3(w*0.312,0.044,0.342),STEEL,0.024)
		_solid(box+Vector3(0,0.036,-0.177),Vector3(0.067,0.092,0.032),ALLOY,0.006)
		if small:
			_turn(box+Vector3(-0.153,0.265,0),box+Vector3(0.153,0.265,0),0.094,Color("#9a7951"),-1,0,10)
			_turn(box+Vector3(-0.033,0.265,0),box+Vector3(0.033,0.265,0),0.103,RUBBER,-1,0,10)
