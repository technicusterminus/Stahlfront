extends "res://scripts/bodywork.gd"
## Ein einziges Netz pro Ruinenvariante. Maße für ein 10 × 10 großes Fundament,
## die lokale +Z-Seite hat den Treffer abbekommen. Keine Kollisionskörper.
const ASH := Color("#3d3833")
const IRON := Color("#52463d")
const CEMENT := Color("#9c9284")
const OXIDE := Color("#803e2a")
const BLUE := Color("#375578")
const RED := Color("#94382b")
const SAND := Color("#ae7842")
var rng := RandomNumberGenerator.new()

## Ein herausgerissenes Wandfeld mit abgebrochenen Streben und freiliegenden Kanten.
func panel(parent: Node3D,f: String) -> MeshInstance3D:
	var key := "panel/"+f
	if not meshes.has(key):
		var color: Color = {"west":BLUE,"red":RED,"shadow":SAND}[f]
		if f=="red":
			_solid(Vector3.ZERO,Vector3(2.54,0.28,1.52),CEMENT,0.22,0.89,Vector3(0.13,0,0.06))
			for j in 3:
				_solid(Vector3(-0.15+j*0.08,0.15,0.42-j*0.42),Vector3(1.86+0.12*j,0.055,0.38),color.darkened(0.12*j),0.065)
			for x in [-0.62,0.0,0.48]:
				_beam(Vector3(x,0,0.63),Vector3(x+0.09,0.11,1.08-0.31*absf(x)),0.052,OXIDE)
		elif f=="west":
			_solid(Vector3.ZERO,Vector3(2.6,0.11,1.54),color,0.18)
			for j in 6:
				_solid(Vector3(j*0.43-1.08,0.065,0),Vector3(0.092,0.077,1.46),TRIM)
			_solid(Vector3(0,0.12,0.35),Vector3(2.57,0.05,0.19),Color("#cfd8d9"))
		else:
			for j in 7:
				_solid(Vector3(j*0.36-1.08,0,0.045*sin(j*6.8)),Vector3(0.34,0.14,1.34+0.22*cos(j*4.2)),WOOD if j%3==0 else color,0.027)
			_beam(Vector3(-1.06,0.10,-0.63),Vector3(1.08,0.10,0.6),0.104,IRON)
		for side in [-1,1]:
			_solid(Vector3(0,-0.14,side*0.52),Vector3(2.48,0.13,0.12),IRON)
		# Ausgesteifte Rückseite, beim Überschlag von unten zu sehen.
		_beam(Vector3(-1.16,-0.17,-0.47),Vector3(0.25,-0.17,0.49),0.085,OXIDE)
		_beam(Vector3(0.25,-0.17,0.49),Vector3(1.09,-0.23,-0.29),0.082,IRON)
		for x in [-0.95,0.28,1.04]:
			for z in [-0.52,0.52]:
				_solid(Vector3(x,-0.213,z),Vector3(0.14,0.025,0.09),ALLOY,0.018)
	_mount(parent,key,"WallPanel")
	return parent.get_child(-1)

# Die vom Dach fallenden Stücke teilen sich ihre Netze über alle Einstürze.
func shard(parent: Node3D,f: String,kind: int) -> MeshInstance3D:
	var key := "shard/%s/%d" % [f,kind]
	if not meshes.has(key):
		var face: Color = {"west":BLUE,"red":RED,"shadow":SAND}[f]
		if kind==0:
			_solid(Vector3.ZERO,Vector3(1.34,0.12,0.79),face,0.09,0.93,Vector3(0.08,0,0.04))
			for j in [-1,1]:
				_solid(Vector3(0,0.084,j*0.28),Vector3(1.23,0.05,0.047),IRON)
				_solid(Vector3(j*0.52,-0.10,0),Vector3(0.08,0.09,0.86),TRIM)
		elif kind==1:
			_solid(Vector3.ZERO,Vector3(0.79,0.40,0.54),CEMENT if f!="shadow" else WOOD,
				0.19,0.65,Vector3(0.16,0,0.05))
			_beam(Vector3(0,0,0.11),Vector3(-0.54,-0.12,0.08),0.05,IRON)
		else:
			_solid(Vector3.ZERO,Vector3(1.8,0.18,0.07),IRON)
			for j in [-1,1]:
				_solid(Vector3(0,j*0.09,0),Vector3(1.84,0.04,0.17),face)
	_mount(parent,key,"Debris")
	return parent.get_child(-1)

func remains(parent: Node3D,f: String,role: String,variant: int) -> MeshInstance3D:
	var key := "ruin/%s/%s/%d" % [f,role,variant]
	if not meshes.has(key):
		rng.seed = key.hash()
		var tint: Color = {"west":BLUE,"red":RED,"shadow":SAND}[f]
		_heap(f,tint)
		var hall := role in ["factory","dock","airfield","supply"]
		match f:
			"west": _frame(hall)
			"red": _masonry(hall)
			"shadow": _shack(hall)
		match role:
			"hq": _command(f)
			"factory","dock","airfield": _gantry(tint)
			"power","supply","super","reclaim": _pipes(tint)
			"defense": _gun(tint)
			_: _shelter(tint)
	_mount(parent,key,"Remains")
	return parent.get_child(-1)

func _heap(f: String,tint: Color) -> void:
	var stone := Color("#997250") if f=="shadow" else CEMENT
	_solid(Vector3(0,-0.11,0),Vector3(8.15,0.54,7.88),ASH,1.26,0.96)
	for i in 12:
		var slope := Vector3(rng.randf_range(-0.31,0.31),rng.randf_range(0,TAU),rng.randf_range(-0.27,0.27))
		var p := Vector3(rng.randf_range(-2.2,2.2),0.29,rng.randf_range(-2.0,2.0))
		_solid(p,Vector3(3.43,0.88,2.57),ASH.lightened(rng.randf()*0.13),0.67,0.64,Vector3(0.33,0,0),slope)
	# Die flache Schuttschürze reicht über die Grundplatte hinaus.
	for i in 128:
		var a := rng.randf_range(0,TAU)
		var dist := sqrt(rng.randf())*5.58
		var size := rng.randf_range(0.18,0.81)*(1.0-0.09*dist)
		var y := 0.06+0.98*clampf(1.15-dist*0.25,0,1)+0.13*size
		var p := Vector3(sin(a)*dist,y,cos(a)*dist)
		var col: Color = [stone,IRON,tint,ASH,stone,TRIM][rng.randi()%6]
		var rot := Vector3(rng.randf_range(-0.7,0.7),a*3,rng.randf_range(-0.4,0.4))
		_solid(p,Vector3(size*1.72,size*0.8,size),col.darkened(rng.randf()*0.4),size*0.32,
			rng.randf_range(0.38,0.94),Vector3(0.29,0,0.1)*size,rot)
	for i in 9:
		var p := Vector3(rng.randf_range(-2.8,2.8),0.63,rng.randf_range(-2.5,2.5))
		var kink := p+Vector3(rng.randf_range(-1,1),rng.randf_range(0.42,1.45),0.31)
		_beam(p,kink,0.095,IRON)
		_beam(kink,kink+Vector3(-0.45,0.22,0.06),0.086,OXIDE)
	# Splitter und Späne gruppieren sich längs der Auswurfrichtung.
	for i in 27:
		var a := rng.randf_range(-PI,PI)
		var ray := Vector3(sin(a),0,cos(a))
		var dist := rng.randf_range(3.35,5.25)
		for j in 6:
			var p := ray*(dist+j*0.29)+ray.cross(Vector3.UP)*rng.randf_range(-0.49,0.49)
			var size := rng.randf_range(0.13,0.32)*(1.0-j*0.125)
			var col := stone if j%3==0 else ASH
			_solid(p+Vector3.UP*0.061,Vector3(size,size*0.48,size*1.52),col,0,0.47,
				ray*size*0.41,Vector3(0.23,a+j,0.26))

# Ausgebrochene Wand mit schrägen, unterschiedlich hohen Bruchflächen.
func _wall(base: Vector3,dir: Vector3,length: float,high: float,low: float,col: Color) -> void:
	var edge := dir.cross(Vector3.UP)*0.20
	var old := base+Vector3.UP*high
	for i in 9:
		var foot := base+dir*length*((i+1)/9.0)
		var top := foot+Vector3.UP*maxf(0.22,lerpf(high,low,(i+1)/9.0)+rng.randf_range(-0.35,0.35))
		var prev := foot-dir*length/9.0
		var inside := (prev+foot+old+top)*0.25
		for s in [-1,1]:
			var e: Vector3 = edge*s
			_tri(old+e,top+e,foot+e,inside,col)
			_tri(old+e,foot+e,prev+e,inside,col)
		_tri(old+edge,old-edge,top-edge,inside,col.lightened(0.13))
		_tri(old+edge,top-edge,top+edge,inside,col.lightened(0.13))
		if i==0 or i==8:
			var a := old if i==0 else top
			var b := prev if i==0 else foot
			_tri(a+edge,b+edge,b-edge,inside,col)
			_tri(a+edge,a-edge,b-edge,inside,col)
		if i%3==1:
			var tip := top+Vector3.UP*rng.randf_range(0.19,0.62)
			_beam(top-Vector3.UP*0.21,tip,0.045,IRON)
			_beam(tip,tip+dir*0.22+Vector3.UP*0.14,0.04,IRON)
		old = top

func _frame(hall: bool) -> void:
	# Skelett aus Doppel-T-Profilen mit einzelnen Scherben im Fensterband.
	var span := 3.65 if hall else 2.64
	_wall(Vector3(-span,0,-2.62),Vector3.BACK,4.75,2.21,0.34,Color("#687683"))
	for i in 5:
		var p := Vector3((i-2)*span/2.0,0,-2.68)
		var h := rng.randf_range(3.15,3.8) if i<3 else rng.randf_range(0.5,2.0)
		var end := p+Vector3(h*0.055,h,0)
		_beam(p,end,0.14,TRIM)
		for j in [-1,1]:
			var shift := Vector3(0,0,j*0.092)
			_beam(p+shift,end+shift,0.082,ALLOY)
		if i<2:
			_solid(p+Vector3(span/4,2.92,0),Vector3(span/2,0.29,0.32),BLUE,0.03)
			_solid(p+Vector3(span/4,1.39,0),Vector3(span/2,0.18,0.25),ALLOY)
			_solid(p+Vector3(0.35,1.83,0),Vector3(0.44,0.8,0.055),Color("#354d5d"),0,0.25,Vector3(-0.13,0,0))
	_beam(Vector3(-span,3.05,-2.66),Vector3(-span,1.44,1.98),0.23,BLUE)
	_beam(Vector3(-span,1.83,0.83),Vector3(1.43,0.46,3.3),0.22,TRIM)
	_wall(Vector3(span,0,-2.69),Vector3.BACK,5.08,1.36,0.32,CEMENT)

func _masonry(hall: bool) -> void:
	var face := Color("#a49079")
	_wall(Vector3(-3.48,0,-2.91),Vector3.RIGHT,6.7,3.54,0.83,face)
	_wall(Vector3(-3.48,0,-2.91),Vector3.BACK,6.24,3.1,0.24,face)
	_wall(Vector3(3.47,0,2.48),Vector3.FORWARD,4.86,0.34,2.67,face)
	for i in 5:
		var p := Vector3(-3.48+i*1.5,0,-2.61)
		_solid(p+Vector3.UP*(1.71-i*0.26),Vector3(0.45,3.44-i*0.52,0.38),CEMENT,0.04)
	_beam(Vector3(-3.6,3,-2.7),Vector3(0.41,1.56,-2.57),0.28,RED)
	if hall:
		# Aufgerissener Schlot, innen hohl.
		for i in 12:
			var a := i*TAU/12
			var h := rng.randf_range(3.28,4.06)
			var p := Vector3(2.84+0.51*sin(a),h*0.5,-2.56+0.51*cos(a))
			_solid(p,Vector3(0.31,h,0.13),OXIDE,0,1,Vector3.ZERO,Vector3(0,a,0))
			_solid(p+Vector3.UP*(2.63-h*0.5),Vector3(0.31,0.22,0.15),CEMENT,0,1,Vector3.ZERO,Vector3(0,a,0))

func _shack(hall: bool) -> void:
	_wall(Vector3(-3.34,0,-2.7),Vector3.BACK,5.11,1.72,0.26,Color("#aa8154"))
	var span := 3.54 if hall else 2.64
	for i in 5:
		var p := Vector3((i-2)*span/2,0,-2.41)
		var top := p+Vector3(-0.47,rng.randf_range(1.8,3.6),0.28)
		_beam(p,top,0.17,WOOD)
		_beam(top,p+Vector3(-1.2,0.7,0),0.15,ASH)
	for i in 13:
		var p := Vector3(-3+i*0.29,1.54-i*0.064,-1.7)
		var rot := Vector3(0.42,-0.10,-0.21)
		_solid(p,Vector3(0.32,0.08,2.8),SAND if i%4 else OXIDE,0,1,Vector3.ZERO,rot)
		_solid(p+Vector3.UP*0.044,Vector3(0.05,0.08,2.81),IRON,0,1,Vector3.ZERO,rot)
	for i in 9:
		_solid(Vector3(-1.41+i*0.53,0.32,3.71),Vector3(0.48,0.51,0.47),SAND.darkened(0.26),0.17,0.88)

func _command(f: String) -> void:
	match f:
		"west":
			# Beide Hälften des Landedecks behalten ihre Bruchkante.
			for j in [-1,1]:
				var p := Vector3(0.62+j*0.058,1.24-j*0.072,0.71+j*0.09)
				var rot := Vector3(0.29,0.44,-0.17+j*0.17)
				var b := Basis.from_euler(rot)
				_solid(p+b.x*j*0.83,Vector3(1.63,0.25,3.47),BLUE,0.49,1,Vector3.ZERO,rot)
				_solid(p+b*Vector3(j*0.83,0.14,0),Vector3(1.57,0.06,3.26),TRIM,0.43,1,Vector3.ZERO,rot)
				_solid(p+b*Vector3(0.38*j,0.18,0),Vector3(0.18,0.025,1.39),CEMENT,0,1,Vector3.ZERO,rot)
				_solid(p+b*Vector3(0.21*j,0.18,0),Vector3(0.36,0.025,0.16),CEMENT,0,1,Vector3.ZERO,rot)
				for i in 11:
					var a := (i-5)*TAU/24
					_beam(p+b*Vector3(1.39*cos(a)*j,0.18,1.39*sin(a)),p+b*Vector3(1.39*cos(a+0.26)*j,0.18,1.39*sin(a+0.26)),0.057,SAND)
		"red":
			# Abgesprengter Portikus, Säulenstümpfe und gekippter Giebel.
			for i in 6:
				var h: float = [2.26,1.8,0.52,0.33,0.64,0.73][i]
				var p := Vector3(-2.56+i*1.02,0,3.28)
				_solid(p+Vector3.UP*0.16,Vector3(0.63,0.32,0.67),CEMENT,0.04)
				_solid(p+Vector3.UP*h/2,Vector3(0.43,h,0.43),CEMENT,0.13,0.88,Vector3(0.10,0,0))
			_beam(Vector3(-2.73,2.48,3.3),Vector3(1.54,0.48,3.25),0.43,CEMENT)
			_beam(Vector3(-2.73,2.72,3.3),Vector3(1.54,0.72,3.25),0.18,RED)
		"shadow":
			# Abgeknickter Wachturm.
			for side in [-1,1]:
				var p := Vector3(3.0+side*0.52,0,1.81)
				_beam(p,p+Vector3(-0.8,2.97,0.56),0.21,WOOD)
				_beam(p+Vector3.UP*0.24,p+Vector3(-0.8-side*1.04,2.5,0.49),0.12,WOOD)
				var rafter := Vector3(2.18+side*0.63,3.04,1.97-side*0.14)
				_beam(rafter,rafter+Vector3(0.52,-1.62,1.87),0.13,ASH)
			for i in 6:
				var shift := -0.57 if i==2 else (0.32 if i==5 else 0.0)
				var rot := Vector3(0.66,0.22,0.14+0.07*sin(i*3.7))
				var p := Vector3(2.18+i*0.10,3.16-i*0.29,1.97+i*0.35)+Basis.from_euler(rot).x*shift
				_solid(p,Vector3(2.28-2.0*absf(shift),0.13,0.385),
					WOOD.lightened(0.044*(i%3)),0.045,0.96,Vector3.ZERO,rot)
			_beam(Vector3(1.42,3.18,2.27),Vector3(3.47,1.98,3.71),0.095,TRIM)

func _gantry(tint: Color) -> void:
	for i in 2:
		var p := Vector3(-3.6+6.6*i,0,3.37)
		_beam(p,p+Vector3(0.3,2.84-1.6*i,0),0.28,TRIM)
		_beam(p+Vector3(0,0,0.19),p+Vector3(0.3,2.84-1.6*i,0.19),0.085,tint)
	for j in 2:
		_beam(Vector3(-3.36,2.78-j*0.45,3.37),Vector3(2.33,0.75-j*0.45,3.34),0.11,IRON)
	for i in 9:
		var a := Vector3(-3.36+0.632*i,2.78-0.226*i-0.45*(i%2),3.37)
		_beam(a,a+Vector3(0.632,-0.226+0.45*(1 if i%2 else -1),0),0.076,tint)

func _pipes(tint: Color) -> void:
	for i in 3:
		var h := 2.45-i*0.46
		var p := Vector3(-2.8+i*0.85,h*0.5,2.54)
		_solid(p,Vector3(0.68,h,0.68),IRON,0.21,0.94)
		_solid(p+Vector3.UP*h*0.34,Vector3(0.72,0.14,0.72),tint,0.22)

func _gun(tint: Color) -> void:
	_solid(Vector3(0.59,1.24,1.72),Vector3(2.27,1.08,1.9),tint,0.59,0.71)
	_beam(Vector3(0.59,1.42,2),Vector3(-0.68,0.31,4.58),0.28,TRIM)

func _shelter(tint: Color) -> void:
	for i in 5:
		_solid(Vector3(-2.28+i*0.69,1.15-i*0.16,2.92),Vector3(0.73,0.12,2.16),
			tint.darkened(i*0.06),0.04,1,Vector3.ZERO,Vector3(0.51,0,-0.25))
