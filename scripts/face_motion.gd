extends Node
## Nur die drei Helden besitzen das animierte Gesichtsnetz. Alle Gewichte
## bleiben an der Instanz, auch wenn mehrere Figuren dasselbe GLB nutzen.
var mesh: MeshInstance3D
var player: AudioStreamPlayer
var playback: AudioStreamPlayback
var mood := Vector3.ZERO
var state := Vector3.ZERO
var voice := Vector2.ZERO
var clock := 0.0
var next_blink := 0.0
var indices := PackedInt32Array()
var eyes: ShaderMaterial
var gaze := Vector2.ZERO
var aim := Vector2.ZERO
var fixation := 0.0
var look_rng := RandomNumberGenerator.new()
const OPTICS := {
	"west": [34.0,1.7,0.912,Color("583c2c")],
	"red": [36.0,-0.3,0.8322,Color("475c65")],
	"shadow": [34.0,1.2,1.0374,Color("422b20")],
}
const SHAPES := ["Speak","Round","Smile","Frown","Raise","Blink"]

func bind(body: Node3D, faction: String) -> bool:
	mesh = body.find_child("Portrait",true,false) as MeshInstance3D
	if mesh == null:
		return false
	for key in SHAPES:
		var index := mesh.find_blend_shape_by_name(key)
		if index < 0:
			return false
		indices.append(index)
	next_blink = 1.4+float(body.get_instance_id()%173)*0.01
	look_rng.seed = body.get_instance_id()
	fixation = look_rng.randf_range(0.8,2.0)
	for part in body.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var surface := part.get_active_material(i) as BaseMaterial3D
			if surface == null:
				continue
			var material: ShaderMaterial
			match surface.resource_name:
				"EyeWhite":
					material = ShaderMaterial.new()
					material.shader = preload("res://scripts/hero_eye.gdshader")
					var params: Array = OPTICS[faction]
					material.set_shader_parameter("spacing",params[0])
					material.set_shader_parameter("tilt",params[1])
					material.set_shader_parameter("opening",params[2])
					material.set_shader_parameter("iris",params[3])
					eyes = material
				"PortraitSkin":
					material = ShaderMaterial.new()
					material.shader = preload("res://scripts/hero_skin.gdshader")
					material.set_shader_parameter("complexion",surface.albedo_texture)
					material.set_shader_parameter("relief",surface.normal_texture)
				"SilkHair","DarkHair":
					material = ShaderMaterial.new()
					material.shader = preload("res://scripts/hero_hair.gdshader")
					material.set_shader_parameter("shade",Color("352925") if faction=="west" else Color("402b22"))
					material.set_shader_parameter("base_layer",surface.resource_name=="DarkHair")
				_:
					continue
			part.set_surface_override_material(i,material)
	return eyes != null

func look_at_offset(offset: Vector2) -> void:
	gaze = offset
	eyes.set_shader_parameter("gaze",gaze)

func speak(source: AudioStreamPlayer, emotion: Vector3) -> void:
	player = source
	playback = source.get_stream_playback()
	mood = emotion

func _process(delta: float) -> void:
	clock += delta
	var talking: bool = is_instance_valid(player) and player.playing and Audio.enabled and get_parent().alive and player.get_stream_playback() == playback
	if not talking:
		player = null
		playback = null
	var target := Audio.articulation(player) if talking else Vector2.ZERO
	voice = voice.lerp(target,1.0-exp(-delta*32.0))
	state = state.lerp(mood if talking else Vector3.ZERO,1.0-exp(-delta*7.0))
	var t := clock-next_blink
	var blink := smoothstep(0.0,0.065,t)*(1.0-smoothstep(0.075,0.19,t))
	if t > 0.19:
		next_blink = clock+3.4+sin(clock*2.7)
	if get_parent().alive:
		# Kurze Sakkaden mit stabilen Fixationen, unabhängig vom Zufall der Simulation.
		if clock >= fixation:
			var span := 0.065 if talking else 0.13
			aim = Vector2(look_rng.randf_range(-span,span),look_rng.randf_range(-0.054,0.039))
			if blink > 0.5 or look_rng.randf()<0.25:
				aim = Vector2.ZERO
			fixation = clock+look_rng.randf_range(0.7,2.4)
		if gaze.distance_squared_to(aim)>0.000001:
			look_at_offset(gaze.lerp(aim,1.0-exp(-delta*34.0)))
		pose(voice,state,blink)
	else:
		pose(Vector2.ZERO,Vector3.ZERO,1.0)
		set_process(false)

func pose(sound: Vector2, emotion: Vector3, blink: float) -> void:
	eyes.set_shader_parameter("closure",blink)
	var values := [sound.x,sound.y,maxf(emotion.z,0),maxf(-emotion.z,0),
			maxf(emotion.x,0)+0.08*sound.x,blink]
	for i in indices.size():
		var value := clampf(values[i],0,1)
		if absf(mesh.get_blend_shape_value(indices[i])-value)>0.001:
			mesh.set_blend_shape_value(indices[i],value)
