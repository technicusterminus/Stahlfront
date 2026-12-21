extends "res://scripts/bodywork.gd"
## Die Raupen der Schweißnähte folgen den Querschnitten der Bugwanne.
## Ein gemeinsames Netz für alle Nahdetails eines Bauteils.
const BEAD := Color("#887d6a")
const IRON := Color("#514f49")

func _weld(a: Vector3,b: Vector3,normal: Vector3,r: float) -> void:
	var direction := (b-a).normalized()
	var across := direction.cross(normal).normalized()
	var up := across.cross(direction)
	var steps := ceili(a.distance_to(b)/0.029)
	var last := PackedVector3Array()
	for i in steps+1:
		var t := float(i)/steps
		var point := a.lerp(b,t)+across*r*0.085*sin(i*1.73)
		var width := r*(0.95+0.07*cos(i*2.7))
		var ridge := width*(0.63+0.18*(i%2))
		var strip := PackedVector3Array([point-across*width,point+up*ridge-across*width*0.42,
			point+up*ridge+across*width*0.42,point+across*width])
		if i>0:
			var inside := point-up*width
			for j in 3:
				var tint := BEAD.darkened(0.13*(i%2)) if j==1 else IRON.darkened(0.22)
				_tri(last[j],last[j+1],strip[j],inside,tint)
				_tri(last[j+1],strip[j+1],strip[j],inside,tint)
		last = strip

func _finish(parent: Node3D,key: String,offset := Transform3D.IDENTITY) -> void:
	_mount(parent,key,"Welds",offset)
	var joints := parent.get_child(-1) as MeshInstance3D
	joints.visibility_range_end = 42.0
	joints.visibility_range_end_margin = 4.0
	joints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func glacis(out: Dictionary,f: String,model: String) -> void:
	var key := "welds/"+f+"/"+model
	if not meshes.has(key):
		var k := 0.82 if model=="scorpion" else (1.15 if model=="heavy_tank" else 1.0)
		var y := 1.57 if model=="heavy_tank" else (1.19 if model=="tank" else 1.27)
		var crown := 0.044 if f=="red" else 0.023
		var width := 0.87 if f=="west" else 1.0
		for side in [-1.0,1.0]:
			var x: float = k*side*width
			var a := Vector3(0,y-0.032+crown,1.92*k)
			var b := Vector3(0.99*x-side*0.17,y-0.032,1.92*k)
			var c := Vector3(0.92*x-side*0.18,y-0.176,2.21*k)
			var d := Vector3(1.04*x-side*0.15,y+0.078,1.56*k)
			_weld(a,b,Vector3(0,1,0.42),0.023)
			_weld(b,c,Vector3.UP,0.018)
			_weld(d,b,Vector3.UP,0.018)
			# Bügel mit zwei angeschweißten Laschen und durchgehendem Bolzen.
			var lug := Vector3(x*0.55,y-0.294,2.39*k)
			for s in [-1.0,1.0]:
				_solid(lug+Vector3(s*0.084,-0.024,0.024),Vector3(0.044,0.115,0.19),IRON,0.012,0.91)
				_beam(lug+Vector3(s*0.08,-0.026,0.10),lug+Vector3(s*0.046,0.054,0.151),0.032,ALLOY)
			_beam(lug+Vector3(-0.15,-0.03,0.081),lug+Vector3(0.15,-0.03,0.081),0.047,TRIM)
			_beam(lug+Vector3(-0.05,0.054,0.151),lug+Vector3(0.05,0.054,0.151),0.037,ALLOY)
		# Aufgesetzte Wartungsklappe folgt der Neigung der Stirnplatte.
		var center := Vector3(0,y+0.042+crown,1.718*k)
		var slope := Vector3(atan(0.11/(0.36*k)),0,0)
		_solid(center,Vector3(0.74*k,0.048,0.29*k),TRIM,0.038,1,Vector3.ZERO,slope)
		_solid(center+Vector3.UP*0.02,Vector3(0.695*k,0.041,0.255*k),PAINT[f].lightened(0.09),0.039,1,Vector3.ZERO,slope)
		for s in [-1.0,1.0]:
			_solid(center+Vector3(s*0.24*k,0.071,-0.078*k),Vector3(0.11,0.045,0.059),IRON,0.012)
			_solid(center+Vector3(s*0.29*k,0.021,0.08*k),Vector3(0.035,0.024,0.035),ALLOY,0.009)
	var parent: Node3D = out.get("chassis",out.root)
	_finish(parent,key,preload("res://scripts/models.gd")._rel(parent,out.root).affine_inverse())

## Aufbauten ausschließlich für die drei prozeduralen Türme. Die importierten
## Panzer haben ihre eigenen Kommandantenkuppeln und Zieloptiken.
func cupola(parent: Node3D,f: String,model: String) -> void:
	var key := "cupola/"+f+"/"+model
	if not meshes.has(key):
		var paint: Color = PAINT.get(f,IRON)
		var hatch := Vector3(0.35,0.78,-0.30)
		_solid(hatch,Vector3(0.47,0.048,0.47),TRIM,0.136)
		_solid(hatch+Vector3.UP*0.033,Vector3(0.45,0.054,0.45),paint,0.131,0.91)
		_beam(hatch+Vector3(-0.15,0,-0.21),hatch+Vector3(0.15,0,-0.21),0.065,IRON)
		for i in 7:
			var angle := (i-3)*0.63
			var p := hatch+Vector3(sin(angle)*0.23,-0.071,cos(angle)*0.23)
			_solid(p,Vector3(0.114,0.091,0.062),IRON,0.009,1,Vector3.ZERO,Vector3.UP*angle)
			_solid(p,Vector3(0.083,0.053,0.078),GLASS,0.004,1,Vector3.ZERO,Vector3.UP*angle)
		var sight := Vector3(-0.29,0.569,0.21)
		_solid(sight,Vector3(0.38,0.15,0.46),TRIM,0.052,0.88)
		_solid(sight+Vector3.UP*0.132,Vector3(0.35,0.195,0.37),paint,0.039,0.88)
		_solid(sight+Vector3(0,0.139,0.186),Vector3(0.252,0.097,0.02),GLASS,0.009)
		_solid(sight+Vector3(0,0.201,0.18),Vector3(0.34,0.026,0.17),IRON,0.014)
		var k := 0.82 if model=="scorpion" else 1.0
		for side in [-1,1]:
			var x: float = k*side
			_weld(Vector3(0.68*x,0.537,0.42*k),Vector3(0.68*x,0.537,-0.46*k),Vector3.UP,0.016)
			var grip := Vector3(0.51*x,0.63,0.214*k)
			_beam(grip-Vector3.BACK*0.17,grip+Vector3.BACK*0.17,0.028,IRON)
			for end in [-1,1]:
				var tip: Vector3 = grip+Vector3.BACK*end*0.17
				_beam(tip,tip-Vector3.UP*0.105,0.031,IRON)
			if model=="scorpion":
				# Haltebänder und Verschlüsse der seitlichen Staukiste.
				var strap := Vector3(0.82,0.50,-0.2+side*0.245)
				_solid(strap,Vector3(0.373,0.023,0.065),TRIM,0.008)
				_solid(strap+Vector3(0.18,-0.17,0),Vector3(0.03,0.35,0.065),TRIM,0.005)
				_solid(strap+Vector3(0.198,-0.105,0),Vector3(0.036,0.08,0.094),ALLOY,0.009)
	_finish(parent,key)
	parent.get_child(-1).name = "TurretFittings"

func skirt(part: MeshInstance3D,f: String,side: int,length: float) -> void:
	var key := "joints/%s/%d/%s" % [f,side,length]
	if not meshes.has(key):
		var count := 5 if f=="shadow" else 6
		var pitch := length/count
		var outward := Vector3.RIGHT*side
		for i in count:
			var z := pitch*(i-0.5*(count-1))
			var p := outward*(0.124 if f=="red" else 0.077)+Vector3(0,0.157,z)
			if f=="shadow":
				p += Vector3(0,0.055*sin(4.0*i)+0.029,0)
			_weld(p-Vector3.BACK*(pitch*0.39),p+Vector3.BACK*(pitch*0.39),outward,0.014)
			for end in [-1.0,1.0]:
				var hinge := p+outward*0.01+Vector3(0,0.034,pitch*0.26*end)
				_solid(hinge,Vector3(0.044,0.087,0.066),TRIM,0.01)
				_solid(hinge+outward*0.015,Vector3(0.034,0.041,0.109),IRON.lightened(0.12),0.012)
	_finish(part,key)
