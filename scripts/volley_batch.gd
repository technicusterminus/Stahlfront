extends MultiMeshInstance3D
## Ein gemeinsamer Ringpuffer für kleine, entfernte Effekte. Die Nahansicht
## behält die einzelnen Emitter. Nur der zuletzt beschriebene Teil wird gezeichnet.
const LIMIT := 1536
const FLASH := 0
const IMPACT := 1
const DUST := 2
const LINE := 3
var _cursor := 0
var _clock := 0.0
var _last := 0.0

func _ready() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.use_colors = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = LIMIT
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-Game.HALF,-50,-Game.HALF),Vector3(Game.HALF*2,150,Game.HALF*2))
	multimesh = batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/volley_batch.gdshader")
	m.set_shader_parameter("fog_tex",Game.fog_tex)
	material_override = m
	set_process(false)

func put(kind: int, pos: Vector3, color: Color, size: float, axis := Vector3.UP) -> void:
	set_process(true)
	_last = _clock
	var basis := Basis.IDENTITY
	if kind == LINE:
		basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
		basis.y = axis
	multimesh.set_instance_transform(_cursor,Transform3D(basis,pos))
	multimesh.set_instance_color(_cursor,color)
	multimesh.set_instance_custom_data(_cursor,Color(_clock,kind,size,fposmod(float(_cursor)*2.39996,TAU)))
	if _cursor >= multimesh.visible_instance_count:
		multimesh.visible_instance_count = _cursor+1
	_cursor = (_cursor+1)%LIMIT

func _process(delta: float) -> void:
	# Auch ein bei niedriger Bildrate gebündelter Stoß soll einmal sichtbar sein.
	material_override.set_shader_parameter("clock",_clock)
	_clock += delta
	if _clock-_last > 1.1:
		multimesh.visible_instance_count = 0
		_cursor = 0
		_clock = 0.0
		set_process(false)
