extends RefCounted
## Zaunfelder bleiben im MultiMesh ihrer Kachel. Nur gebrochene Felder erhalten
## ein eigenes, gemeinsam gezeichnetes Holzgerippe aus Pfählen und Splittern.
var slots := {}
var broken := {}
var _near := {}
var _wood: BoxMesh

func register(mm: MultiMesh, index: int, pose: Transform3D, material: Material) -> void:
	var p := pose.origin
	var key := Vector2i(roundi(p.x*100.0),roundi(p.z*100.0))
	slots[key] = [mm,index,pose,material]
	var cell := Game.world_to_cell(p)
	for z in range(-1,2):
		for x in range(-1,2):
			_near.get_or_add(cell+Vector2i(x,z),[]).append(key)

func crush(at: Vector3, direction: Vector3) -> void:
	var cell := Game.world_to_cell(at)
	if not _near.has(cell) or not Game.is_visible_cell(at):
		return
	direction.y = 0.0
	for key in _near[cell]:
		if not broken.has(key) and _touches(key,at,0.96):
			_snap(key,direction.normalized()*0.72,false)

func blast(at: Vector3, radius: float) -> void:
	for key in slots:
		if broken.has(key) or not _touches(key,at,radius):
			continue
		var away: Vector3 = slots[key][2].origin-at
		away.y = 0.0
		_snap(key,away.normalized()*clampf(radius*0.68,1.15,3.8),false)

func _touches(key: Vector2i, at: Vector3, radius: float) -> bool:
	var pose: Transform3D = slots[key][2]
	var line := pose.basis.x*1.05
	var p := at-pose.origin
	p.y = 0.0
	var q := line*clampf(p.dot(line)/line.length_squared(),-1.0,1.0)
	return p.distance_squared_to(q) <= radius*radius

func restore(saved: Dictionary) -> void:
	for key in saved:
		if slots.has(key):
			_snap(key,saved[key],true)

func _snap(key: Vector2i, push: Vector3, instant: bool) -> void:
	var slot: Array = slots[key]
	var pose: Transform3D = slot[2]
	var root := pose.origin
	broken[key] = push
	slot[0].set_instance_transform(slot[1],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.001),root-Vector3.UP*2.0))
	if _wood == null:
		_wood = BoxMesh.new()
		_wood.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _wood
	mm.instance_count = 8
	var splinters := MultiMeshInstance3D.new()
	splinters.multimesh = mm
	splinters.material_override = slot[3]
	splinters.visibility_range_end = 145.0
	splinters.position = root
	Game.terrain.add_child(splinters)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var flight := []
	for i in 8:
		var side := -1.0 if i%2==0 else 1.0
		var post := pose.basis.x*1.05*side
		var scale_y := pose.basis.y.length()
		var tint := rng.randf_range(0.42,0.86)
		mm.set_instance_color(i,Color(tint,tint*0.91,tint*0.82))
		if i<2:
			var h := rng.randf_range(0.22,0.53)*scale_y
			var foot := post+Vector3.UP*(_height(root+post)-root.y+h*0.5-0.09)
			var slope := Basis(Vector3.FORWARD,rng.randf_range(-0.49,0.49))
			mm.set_instance_transform(i,Transform3D(slope.scaled_local(Vector3(0.14,h+0.18,0.14)),foot))
			continue
		var pole := i<4
		var start := post*(1.0 if pole else 0.5)+pose.basis.y*(0.78 if pole else (0.95 if i<6 else 0.55))
		var size := Vector3(0.76*scale_y,0.14,0.14) if pole else Vector3(1.04,0.09,0.072)
		var rot := pose.basis.orthonormalized()
		if pole:
			rot = rot*Basis(Vector3.BACK,PI*0.5)
		var end := start+push*rng.randf_range(0.53,1.27)+Vector3(rng.randf_range(-0.62,0.62),0,rng.randf_range(-0.8,0.8))
		var yaw := rng.randf_range(-PI,PI)
		var axis := Basis(Vector3.UP,yaw).x*size.x*0.5
		var left := _height(root+end-axis)
		var right := _height(root+end+axis)
		end.y = (left+right)*0.5+size.y*0.48-root.y
		var rest := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,atan2(right-left,size.x))
		var duration := rng.randf_range(0.51,0.78)+push.length()*0.085
		flight.append([i,start,end,rot,rest,size,duration,side])
	var move := func(time: float):
		for f in flight:
			var t := minf(1.0,time/f[6])
			var p: Vector3 = f[1].lerp(f[2],t)
			p.y += 4.9*f[6]*f[6]*t*(1.0-t)
			var spin: Basis = f[3].slerp(f[4],t)*Basis(Vector3.BACK,f[7]*TAU*t)
			mm.set_instance_transform(f[0],Transform3D(spin.scaled_local(f[5]),p))
	if instant:
		move.call(1.15)
	else:
		move.call(0.0)
		splinters.create_tween().tween_method(move,0.0,1.15,1.15)

func _height(p: Vector3) -> float:
	var t = Game.terrain
	var base: float = t.height_at(p.x,p.z) if t.craters.original.is_empty() else t.sample_height(t.craters.original,p.x,p.z)
	return base+t.battle.scars.offset(p)
