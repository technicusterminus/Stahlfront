extends Node3D
## Je ein gemeinsamer Zeichenaufruf für Wasserfächer und Tropfen. Die
## Flugbahnen entstehen auf der GPU und folgen der pausierbaren Spieluhr.
const MAX_DROPS := 224
const MAX_COLUMNS := 20
class Burst:
	var transform: Transform3D
	var drift: Vector3
	var birth: float
	var power: float
	var seed: float
	var column: bool

var bursts: Array[Burst] = []
var columns: Array[Burst] = []
var _drops: MultiMesh
var _jets: MultiMesh
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 312
	_drops = _batch(MAX_DROPS,false)
	_jets = _batch(MAX_COLUMNS,true)

func _batch(limit: int,column: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _sheets(column)
	mm.instance_count = limit
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var span: float = Game.HALF+32.0
	node.custom_aabb = AABB(Vector3(-span,-8,-span),Vector3(2*span,48,2*span))
	node.sorting_offset = 2.0
	add_child(node)
	return mm

func _sheets(column: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 12 if column else 1
	var cols := 6 if column else 1
	var count := 37 if column else 66
	for i in count:
		var noise := Color(float(i)/count,_rng.randf(),_rng.randf(),_rng.randf())
		for y in rows+1:
			for x in cols+1:
				var p := Vector2(float(x)/cols,float(y)/rows)
				st.set_uv(p)
				st.set_color(noise)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x,p.y,0))
		var stride := cols+1
		var start := (rows+1)*stride*i
		for y in rows:
			for x in cols:
				var a := start+y*stride+x
				for idx: int in [a,a+1,a+stride,a+stride,a+1,a+stride+1]:
					st.add_index(idx)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/naval_spray.gdshader")
	mat.set_shader_parameter("curtains",column)
	mat.render_priority = 3 if column else 4
	st.set_material(mat)
	return st.commit()

func bow(tr) -> void:
	if tr.power<0.18:
		return
	var f := Vector3(tr.forward.x,0,tr.forward.y)
	var lateral := Vector3(f.z,0,-f.x)
	var nose: Vector3 = Vector3(tr.pos.x,Game.terrain.WATER_Y+0.07,tr.pos.y)+f*tr.half_hull.y*0.83
	for side in [-1,1]:
		var outward: Vector3 = lateral*side
		_burst(nose+outward*tr.half_hull.x*0.52,Basis(outward,Vector3.UP,f),tr.flow,tr.power,false)

func plume(at: Vector3,power: float,flow: Vector2) -> void:
	var basis := Basis(Vector3.UP,_rng.randf()*TAU)
	var b := _burst(at,basis,flow,power,true)
	if columns.size()>=MAX_COLUMNS:
		columns.pop_front()
	columns.append(b)
	for i in 11:
		_burst(at,basis,flow,power,true)

func _burst(at: Vector3,basis: Basis,flow: Vector2,power: float,column: bool) -> Burst:
	var b := Burst.new()
	b.transform = Transform3D(basis,at)
	b.birth = Game.time
	b.drift = Vector3(flow.x,0,flow.y)
	b.power = power
	b.column = column
	b.seed = _rng.randf()
	if bursts.size()>=MAX_DROPS:
		bursts.pop_front()
	bursts.append(b)
	return b

func advance(now: float) -> void:
	_update(_drops,bursts,now)
	_update(_jets,columns,now)

func _update(mm: MultiMesh,list: Array[Burst],now: float) -> void:
	if list.is_empty() and mm.visible_instance_count==0:
		return
	var used := 0
	for b in list:
		var age := now-b.birth
		if age<0 or age>(3.45 if b.column else 1.15):
			continue
		list[used] = b
		var pose := b.transform
		pose.origin += b.drift*age*0.33
		if Game.is_visible_cell(pose.origin):
			mm.set_instance_transform(used,pose)
			mm.set_instance_custom_data(used,Color(age,b.power,b.seed,float(b.column)))
		else:
			mm.set_instance_custom_data(used,Color.TRANSPARENT)
		used += 1
	list.resize(used)
	mm.visible_instance_count = used
