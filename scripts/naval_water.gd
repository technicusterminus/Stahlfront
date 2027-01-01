extends Node3D
## Gemeinsame, additive Karte für Bugkämme, Schraubenwasser und Druckwellen.
## Alle Stützpunkte bleiben in Weltkoordinaten, auch bei Kurswechseln.
const LIMIT := 720
const IMPACTS := 20
const LIFETIME := 5.4
const RIPPLE := 4.1

class Trace:
	var pos: Vector2
	var forward: Vector2
	var flow: Vector2
	var birth: float
	var half_hull: Vector2
	var speed: float
	var power: float

var trail: Array[Trace] = []
var hits: Array[Trace] = []
var _target: SubViewport
var _batch: MultiMesh
var _mat: ShaderMaterial
var _air
var _scale: float
var _center: Vector2
var _clock := -1.0
var _used := 0

func setup(t) -> void:
	_mat = t.water_mat
	var res := mini(1536,t.SIZE*4)
	_scale = float(res)/t.SIZE
	_center = Vector2.ONE*res*0.5
	_target = SubViewport.new()
	_target.size = Vector2i.ONE*res
	_target.disable_3d = true
	_target.transparent_bg = true
	_target.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_target)
	var draw := MultiMeshInstance2D.new()
	_batch = MultiMesh.new()
	_batch.transform_format = MultiMesh.TRANSFORM_2D
	_batch.use_custom_data = true
	_batch.mesh = QuadMesh.new()
	_batch.instance_count = 3*LIMIT+IMPACTS
	_batch.visible_instance_count = 0
	_batch.custom_aabb = AABB(Vector3(-res,-res,-1),Vector3(3*res,3*res,2))
	draw.multimesh = _batch
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/wave_stamp.gdshader")
	draw.material = material
	_target.add_child(draw)
	_mat.set_shader_parameter("disturbance_tex",_target.get_texture())
	_air = preload("res://scripts/naval_spray.gd").new()
	add_child(_air)

func record(u) -> void:
	if not Game.is_visible_cell(u.position) or Game.cam.cam.global_position.distance_squared_to(u.position)>185.0*185.0:
		return
	var tr := Trace.new()
	tr.pos = Vector2(u.position.x,u.position.z)
	tr.forward = Vector2(sin(u.heading),cos(u.heading))
	tr.flow = Game.terrain.current.sample(u.position)
	tr.half_hull = u._waterline()
	tr.speed = maxf(0.0,u.speed_now-tr.flow.dot(tr.forward))
	tr.power = smoothstep(0.45,7.0,tr.speed)*clampf(sqrt(tr.half_hull.x),0.60,1.55)
	if tr.power<0.015:
		return
	tr.birth = Game.time
	if trail.size()>=LIMIT:
		trail.pop_front()
	trail.append(tr)
	_air.bow(tr)

func impact(pos: Vector3,size: float) -> void:
	if not Game.is_visible_cell(pos) or Game.cam.cam.global_position.distance_squared_to(pos)>195.0*195.0:
		return
	var tr := Trace.new()
	tr.pos = Vector2(pos.x,pos.z)
	tr.flow = Game.terrain.current.sample(pos)
	tr.birth = Game.time
	tr.power = clampf(size,0.2,3.0)
	if hits.size()>=IMPACTS:
		hits.pop_front()
	hits.append(tr)
	_air.plume(pos,tr.power,tr.flow)

func _process(_delta: float) -> void:
	advance(Game.time)

func advance(now: float) -> void:
	if now==_clock:
		return
	_clock = now
	_mat.set_shader_parameter("water_clock",now)
	while not trail.is_empty() and now-trail[0].birth>=LIFETIME:
		trail.pop_front()
	while not hits.is_empty() and now-hits[0].birth>=RIPPLE:
		hits.pop_front()
	_air.advance(now)
	if trail.is_empty() and hits.is_empty() and _used==0:
		return
	_used = 0
	for tr in trail:
		var age := maxf(0,now-tr.birth)
		var stage := age/LIFETIME
		var axis := tr.forward
		var side := Vector2(axis.y,-axis.x)
		var center := tr.pos+tr.flow*age
		var beam := tr.half_hull.x
		var energy := tr.power*(1.0-smoothstep(0.0,1.0,stage))*exp(-1.65*stage)
		var stern := center-axis*(tr.half_hull.y*0.91)
		var wash := beam*(0.85+stage*2.7)+0.34
		_stamp(stern,side*wash,axis*1.16,Color(0.5,stage,energy*0.39,0))
		# Bei langsamen Rümpfen ist der Winkel breiter. Die Wellen wandern
		# nach außen, während die Turbulenz des Propellers in der Mitte bleibt.
		var bow := center+axis*(tr.half_hull.y*0.94)
		var spread := beam*0.17+age*minf(3.65,0.37*tr.speed+0.12)
		var thickness := 0.48+0.50*beam+1.35*stage
		for s in [-1.0,1.0]:
			_stamp(bow+side*(spread*s),side*thickness,axis*1.34,Color(0,stage,energy*0.52,0))
	for hit in hits:
		var age := maxf(0,now-hit.birth)
		var radius := 0.45+age*(4.8+1.6*hit.power)
		var reach := radius+1.9
		_stamp(hit.pos+hit.flow*age,Vector2.RIGHT*reach,Vector2.DOWN*reach,
			Color(1,age/RIPPLE,hit.power/3.0,radius/reach))
	_batch.visible_instance_count = _used
	_target.render_target_update_mode = SubViewport.UPDATE_ONCE

func _stamp(p: Vector2,across: Vector2,along: Vector2,data: Color) -> void:
	_batch.set_instance_transform_2d(_used,Transform2D(across*(2*_scale),along*(2*_scale),_center+p*_scale))
	_batch.set_instance_custom_data(_used,data)
	_used += 1
