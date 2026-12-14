extends SubViewport
## Eigene Lichtstimmung und Kamera, unabhängig von Sichtweite und Nebel des Gefechts.
const CAST := {"p_mira":"west", "p_funke":"red", "p_asha":"shadow"}
var alive := true
var face_motion
var first_frame := false

func setup(id: String, accent: Color) -> bool:
	var faction: String = CAST[id]
	var scene := load("res://models/units/%s_hero.glb" % faction) as PackedScene
	if scene == null:
		return false
	size = Vector2i(416, 320)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var actor: Node3D = scene.instantiate()
	add_child(actor)
	for part in actor.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as BaseMaterial3D
			if mat and "team" in mat.resource_name.to_lower():
				var uniform := mat.duplicate() as BaseMaterial3D
				uniform.albedo_color = accent.darkened(0.52)
				part.set_surface_override_material(i, uniform)
	face_motion = preload("res://scripts/face_motion.gd").new()
	add_child(face_motion)
	if not face_motion.bind(actor, faction):
		return false
	for anim in actor.find_children("*", "AnimationPlayer", true, false):
		if anim.has_animation("Idle"):
			anim.play("Idle")
	var cam := Camera3D.new()
	add_child(cam)
	cam.near = 0.02
	cam.far = 5.0
	cam.fov = 34.0
	cam.position = Vector3(-0.17, 2.22, 0.91)
	cam.look_at(Vector3(0.05, 2.19, 0.06))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101827").lerp(accent, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ccd9ef")
	env.ambient_light_energy = 0.62
	cam.environment = env
	_light(Vector3(-28, -34, 0), Color("ffe2cf"), 1.65)
	_light(Vector3(-14, 145, 0), Color.WHITE.lerp(accent, 0.48), 2.2)
	RenderingServer.frame_post_draw.connect(_on_drawn, CONNECT_ONE_SHOT)
	return true

func _on_drawn() -> void:
	first_frame = true
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _light(angles: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = energy
