extends Node3D
## Lokale Bewegungen eines bereits freigegebenen Gebäudes. Die sechs Abschnitte
## teilen sich das unveränderte Gebäudenetz, nur ihre Gelenke bewegen sich.
const FX = preload("res://scripts/fx.gd")
const Flight = preload("res://scripts/wreck_flight.gd")
const Rubble = preload("res://scripts/ruin_mesh.gd")
const LIMIT := 4
const DISTANCE := 115.0
const DELAYS := {
	"west": [0.02,0.44,0.18,0.34,0.13,0.27],
	"red": [0.03,0.37,0.32,0.38,0.10,0.15],
	"shadow": [0.01,0.48,0.10,0.21,0.25,0.38]
}
var sections: Node3D
var joints: Array[Node3D] = []
var flights := []
var rng := RandomNumberGenerator.new()
var front := Vector3.BACK
var right := Vector3.RIGHT
var faction: String
var half: float
var height: float
var roof: float
var duration: float
var elapsed := 0.0
var accumulator := 0.0
var impacts := 0
var cells: Array

func prepare(b,attacker,dur: float) -> bool:
	set_process(false)
	duration = dur
	cells = b.cells.duplicate()
	add_to_group("building_ruin")
	half = b.half
	height = maxf(b.height,2.0)
	faction = b.def.faction
	# Antennen und Schornsteine bestimmen nicht die Höhe der Traufe.
	roof = minf(height*0.64,half*(0.90 if faction=="red" else 0.74))
	rng.seed = int(b.get_meta("nid",0))*353+String(b.def.id).hash()
	if is_instance_valid(attacker) and attacker is Node3D and attacker.is_inside_tree():
		var v := to_local(attacker.global_position)
		if absf(v.x)>absf(v.z):
			front = Vector3.RIGHT*signf(v.x)
		elif absf(v.z)>0.01:
			front = Vector3.BACK*signf(v.z)
	right = Vector3.UP.cross(front)
	var detailed: bool = b.complete and split(b.body)
	for anim in b.model.get("anims",[]):
		if anim.t=="walk" and not anim.get("vehicle",false):
			# Die Wachposten dürfen nicht mit dem Fundament versinken.
			if not detailed or not _escape(anim.n):
				anim.n.hide()
	return detailed

func _escape(worker: Node3D) -> bool:
	var start := worker.global_position
	var dir := (start-global_position).slide(Vector3.UP).normalized()
	if dir.is_zero_approx():
		return false
	var cell := Game.world_to_cell(start)
	var last := start
	for angle in [0.0,0.61,-0.61,1.15,-1.15]:
		var ray := dir.rotated(Vector3.UP,angle)
		for i in range(1,13):
			var p := start+ray*(i*0.68)
			if maxf(absf(p.x),absf(p.z))>=Game.HALF-1:
				break
			var target := Game.world_to_cell(p)
			if not Game.is_free(target) or not Game.line_clear(cell,target):
				break
			p.y = Game.terrain.ground_y(p.x,p.z)
			if absf(p.y-start.y)>1.3:
				break
			last = p
		if last.distance_to(start)>1.6:
			break
	if last.distance_to(start)<1.6:
		return false
	worker.reparent(self,true)
	worker.global_rotation = Vector3(0,atan2(last.x-start.x,last.z-start.z),0)
	if worker.has_meta("ap"):
		var player: AnimationPlayer = worker.get_meta("ap")
		player.play("Walk",0.08)
		player.speed_scale = 2.45
	var pieces := worker.find_children("*","MeshInstance3D",true,false)
	for mesh in pieces:
		mesh.material_overlay = null
	var run := worker.create_tween()
	run.tween_method(func(t: float):
		var p := start.lerp(last,t)
		p.y = Game.terrain.ground_y(p.x,p.z)
		worker.global_position = p
		for mesh in pieces:
			mesh.transparency = smoothstep(0.74,1.0,t)
		worker.visible = Game.is_visible_cell(p)
	,0.0,1.0,last.distance_to(start)/3.7)
	run.tween_callback(worker.queue_free)
	return true

func split(body: Node3D) -> bool:
	set_process(false)
	if Game.cam==null or get_tree().get_node_count_in_group("fracture")>=LIMIT \
			or Game.cam.cam.global_position.distance_squared_to(global_position)>DISTANCE*DISTANCE:
		return false
	var hull := body.find_child("Hull",true,false) as MeshInstance3D
	var structure := body.get_node_or_null("Structure")
	if structure==null and (hull==null or hull.mesh==null or not hull.visible):
		return false
	sections = Node3D.new()
	add_child(sections)
	sections.transform = body.transform
	sections.add_to_group("fracture")
	for label in ["FrontBack","Flanks","Roof"]:
		var pair := Node3D.new()
		pair.name = label
		sections.add_child(pair)
		for j in 2:
			var joint := Node3D.new()
			pair.add_child(joint)
			joints.append(joint)
	if structure!=null:
		for piece in structure.get_children():
			if piece is Node3D:
				var pos: Vector3 = piece.position
				if piece is MeshInstance3D:
					pos = piece.transform*piece.get_aabb().get_center()
				_attach(piece,pos)
	else:
		_cut(body,hull,false)
	var crown := body.get_node_or_null("Crown") as MeshInstance3D
	if crown:
		_cut(body,crown,true)
	# Tor, Radar und Geschützturm geben mit ihrer jeweiligen Auflage nach.
	for label in ["Entrance","Turret","Spin"]:
		var part := body.find_child(label,true,false) as Node3D
		if part:
			var pos := body.to_local(part.global_position)
			if label=="Entrance":
				pos = Vector3.BACK*half
			else:
				pos.y = roof+0.1
			_attach(part,pos)
	_eject(0)
	set_process(true)
	return true

func _attach(piece: Node3D,pos: Vector3) -> void:
	var x := pos.dot(right)
	var z := pos.dot(front)
	var index := (0 if z>0 else 1) if absf(z)>absf(x) else (2 if x>0 else 3)
	if pos.y>roof:
		index = 4 if x>0 else 5
	piece.reparent(joints[index],true)

func _cut(body: Node3D,source: MeshInstance3D,painted: bool) -> void:
	var origin := body.global_transform.affine_inverse()*source.global_transform
	var materials := []
	for i in source.mesh.get_surface_count():
		var base := source.get_active_material(i)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/fracture.gdshader")
		mat.set_shader_parameter("to_building",origin)
		mat.set_shader_parameter("front",front)
		mat.set_shader_parameter("roof",roof)
		mat.set_shader_parameter("vertex_paint",painted)
		var tint := Color("#756659")
		if base is BaseMaterial3D:
			tint = base.albedo_color
			if base.albedo_texture!=null:
				mat.set_shader_parameter("paint",base.albedo_texture)
		elif base is ShaderMaterial and base.get_shader_parameter("base_col") is Color:
			tint = base.get_shader_parameter("base_col")
		mat.set_shader_parameter("tint",tint)
		materials.append(mat)
	for i in joints.size():
		var part := MeshInstance3D.new()
		part.mesh = source.mesh
		joints[i].add_child(part)
		part.transform = origin
		for j in materials.size():
			part.set_surface_override_material(j,materials[j])
		part.set_instance_shader_parameter("section",float(i))
		part.create_tween().tween_method(func(t: float): part.set_instance_shader_parameter("heat",t),1.0,0.0,duration*0.8)
	source.hide()

func _direction(index: int) -> Vector3:
	match index:
		0: return front
		1: return -front
		2,4: return right
		_: return -right

func _fold(i: int,t: float) -> void:
	var out := _direction(i)
	var cap := i>=4
	var edge := out*half*(0.59 if cap else 0.71)
	var pivot := edge+Vector3.UP*(roof if cap else 0.0)
	var tilt := Vector3.UP.cross(out)
	var angle := -0.75 if cap else (1.22 if i==0 else 0.77)
	if i==1:
		angle = -0.58
	var drop := t*t
	var swing := sin(t*PI*0.5)*t
	var rot := Basis(tilt,angle*swing)*Basis(Vector3.UP,(0.14 if i%2 else -0.13)*swing)
	var drift := out*(0.19 if cap else 0.076)*half*swing
	if cap:
		# Die Dachmitte knickt zuerst ein, danach bricht das Auflager weg.
		drift.y = -roof*0.58*drop-height*0.92*pow(t,5)
	else:
		drift.y = -roof*(0.14*drop+1.08*pow(t,4))
	joints[i].transform = Transform3D(rot,pivot-rot*pivot+drift)
	if t>=0.69 and (impacts & (1<<i))==0:
		impacts |= 1<<i
		if i==0 and is_in_group("building_ruin"):
			preload("res://scripts/wall_fall.gd").launch(self)
		var point := to_global(edge*(0.48 if cap else 1.15))
		point.y = Game.terrain.ground_y(point.x,point.z)+0.13
		FX.dust(point,clampf(half*(0.38 if cap else 0.26),0.46,2.0))
		if i==4 and Game.is_visible_cell(point):
			Game.cam.shake(0.13*half,point)
			_eject(1)

func _eject(wave: int) -> void:
	var count := (6 if wave==0 else 4) if half>=4 else (4 if wave==0 else 2)
	for i in count:
		var kind := (i+wave)%3
		var part := Rubble.new().shard(self,faction,kind)
		var s := clampf(half*0.21,0.48,1.04)*rng.randf_range(0.58,1.08)
		var dir := front.rotated(Vector3.UP,lerpf(-1.32,1.32,float(i)/(count-1))+rng.randf_range(-0.15,0.15))
		if wave==1:
			dir = -dir
		var y := roof*rng.randf_range(0.42,0.94) if wave==0 else roof*0.68
		part.position = dir*half*(0.65 if wave==0 else 0.33)+Vector3.UP*y
		part.scale = Vector3.ONE*s
		part.rotation = Vector3(1.46,atan2(dir.x,dir.z),rng.randf_range(-1.2,1.2))
		var v := global_basis*dir*rng.randf_range(2.42,5.25)+Vector3.UP*rng.randf_range(2.1,5.6)
		var spin := Vector3.UP*rng.randf_range(-4.2,4.2)+Vector3.UP.cross(global_basis*dir)*rng.randf_range(4.0,9.0)
		var ground := Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*s)
		flights.append(Flight.new(part,v,spin,ground,0.19 if kind==1 else 0.115,false))

func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(sections):
		var phase := elapsed/duration
		for i in joints.size():
			var start: float = DELAYS[faction][i]
			var t := clampf((phase-start)/(0.52 if i>=4 else 0.47),0,1)
			_fold(i,t)
		if phase>=1.0:
			sections.queue_free()
	accumulator += minf(delta,0.25)
	while accumulator>=Flight.DT:
		accumulator -= Flight.DT
		for flight in flights:
			flight.step()
	if not is_instance_valid(sections) and flights.all(func(f): return f.settled):
		set_process(false)
