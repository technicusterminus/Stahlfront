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
const SHAPES := ["Speak","Round","Smile","Frown","Raise","Blink"]

func bind(body: Node3D) -> bool:
	mesh = body.find_child("Portrait",true,false) as MeshInstance3D
	if mesh == null:
		return false
	for key in SHAPES:
		var index := mesh.find_blend_shape_by_name(key)
		if index < 0:
			return false
		indices.append(index)
	next_blink = 1.4+float(body.get_instance_id()%173)*0.01
	return true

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
		pose(voice,state,blink)
	else:
		pose(Vector2.ZERO,Vector3.ZERO,1.0)
		set_process(false)

func pose(sound: Vector2, emotion: Vector3, blink: float) -> void:
	var values := [sound.x,sound.y,maxf(emotion.z,0),maxf(-emotion.z,0),
			maxf(emotion.x,0)+0.08*sound.x,blink]
	for i in indices.size():
		var value := clampf(values[i],0,1)
		if absf(mesh.get_blend_shape_value(indices[i])-value)>0.001:
			mesh.set_blend_shape_value(indices[i],value)
