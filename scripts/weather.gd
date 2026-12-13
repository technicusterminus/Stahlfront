extends Node3D
## Wetter: Regen (Partikel, Geräusch, grauer Himmel, nasser Boden). Spielwirkung: Game.ground_speed_mult
## bremst Bodeneinheiten abseits von Straßen. Die Regenstärke (Game.rain, 0..1) läuft sanft auf Game.rain_target zu.

var parts: GPUParticles3D
var snd: AudioStreamPlayer
# Tropfen dürfen die Zufallsfolge für Missionsstart und Verstärkungen nicht verschieben.
var _rain_rng := RandomNumberGenerator.new()

## Auftreffende Tropfen: Ringe auf dem Wasser, kleine Spritzer am Boden. Jede Instanz trägt ihre Startzeit,
## das Aufgehen und Verblassen rechnet die Grafikkarte; hier wird nur neu gesetzt, was abgelaufen ist. Nur Optik.
const HITS := 1600
const HIT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float now = 0.0;
uniform float bright = 1.0;
varying flat vec4 hit;   // x Startzeit, y Dauer, z Wasser (1) oder Boden (0), w Deckkraft
varying flat float age;
void vertex() {
	hit = INSTANCE_CUSTOM;
	age = (now - hit.x) / max(hit.y, 0.01);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	if (age < 0.0 || age > 1.0) {
		size = 0.0;
	}
	vec3 p;
	if (hit.z > 0.5) {
		p = at + vec3(VERTEX.x, 0.0, VERTEX.y) * size;
	} else {
		p = at + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * (VERTEX.y + 0.3)) * size;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = 0.0;
	if (hit.z > 0.5) {
		float r = length(q);
		float outer = smoothstep(0.16, 0.0, abs(r - age * 0.82));
		float inner = smoothstep(0.12, 0.0, abs(r - max(age - 0.3, 0.0) * 0.82)) * step(0.3, age) * 0.6;
		a = max(outer, inner) * (1.0 - age);
	} else {
		// Tröpfchen springen ungleichmässig im Bogen nach aussen, am Aufschlag bleibt kurz ein heller Fleck
		for (int i = 0; i < 6; i++) {
			float h1 = fract(sin(hit.x * 91.7 + float(i) * 12.99) * 4375.5);
			float h2 = fract(sin(hit.x * 47.3 + float(i) * 78.23) * 2468.1);
			float up = 0.5 + h2 * 1.0;
			vec2 c = vec2((h1 * 2.0 - 1.0) * age * 0.8, 0.6 - up * 4.0 * age * (1.0 - age));
			a = max(a, smoothstep(0.07 + h2 * 0.09, 0.02, length(q - c)) * (0.5 + h1 * 0.5));
		}
		a = max(a, smoothstep(0.35, 0.0, length((q - vec2(0.0, 0.6)) * vec2(1.0, 2.2))) * (1.0 - age) * 0.6);
		a *= 1.0 - age * age;
	}
	ALBEDO = vec3(0.80, 0.87, 0.95) * bright;
	ALPHA = a * hit.w;
}
"""
var hits: MultiMeshInstance3D
var _hit_mat: ShaderMaterial
var _hit_end := PackedFloat32Array()
var _now := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	parts = GPUParticles3D.new()
	parts.amount = 5200
	parts.lifetime = 1.05
	parts.visibility_aabb = AABB(Vector3(-100, -60, -100), Vector3(200, 65, 200))
	parts.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(48, 0.5, 48)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 30.0
	pm.initial_velocity_max = 38.0
	pm.gravity = Vector3(0, -12, 0)
	parts.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.72)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.85, 0.95, 0.42)
	var streak := Image.create(8, 32, false, Image.FORMAT_RGBA8)
	for y in streak.get_height():
		for x in streak.get_width():
			var side := 1.0 - absf((x + 0.5) / streak.get_width() * 2.0 - 1.0)
			var tip := sin(PI * (y + 0.5) / streak.get_height())
			streak.set_pixel(x, y, Color(1.0, 1.0, 1.0, side * tip))
	mat.albedo_texture = ImageTexture.create_from_image(streak)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.no_depth_test = false
	q.material = mat
	parts.draw_pass_1 = q
	parts.emitting = false
	add_child(parts)
	_make_hits()
	snd = AudioStreamPlayer.new()
	var st = load("res://audio/sfx/rain.wav")
	if st is AudioStreamWAV:
		var w := st.duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = roundi(w.get_length() * w.mix_rate)
		st = w
	snd.stream = st
	snd.volume_db = -80.0
	add_child(snd)

func _process(delta: float) -> void:
	var diff: float = Game.rain_target - Game.rain
	Game.rain += clampf(diff, -0.12 * delta, 0.12 * delta)
	var r: float = Game.rain
	RenderingServer.global_shader_parameter_set("wetness", r)
	var on: bool = r > 0.02
	if parts.emitting != on:
		parts.emitting = on
	parts.amount_ratio = clampf(r, 0.05, 1.0)
	if Game.cam != null:
		var c: Vector3 = Game.cam.position
		parts.global_position = Vector3(c.x, c.y + 26.0 + Game.cam.dist * 0.3, c.z)
		(parts.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(30.0 + Game.cam.dist * 0.5, 0.5, 30.0 + Game.cam.dist * 0.5)
	_update_hits(delta, r)
	var audible: bool = on and Audio.enabled and snd.stream != null
	if audible and not snd.playing:
		snd.play()
	if not audible and snd.playing:
		snd.stop()
	snd.volume_db = linear_to_db(maxf(r * 0.32, 0.001)) if audible else -80.0

func _make_hits() -> void:
	var sh := Shader.new()
	sh.code = HIT_SHADER
	_hit_mat = ShaderMaterial.new()
	_hit_mat.shader = sh
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = _hit_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = HITS
	mm.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 300, 4000))
	hits = MultiMeshInstance3D.new()
	hits.multimesh = mm
	hits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hits.visible = false
	add_child(hits)
	_hit_end.resize(HITS)
	for i in HITS:
		mm.set_instance_custom_data(i, Color(-10.0, 0.1, 0.0, 0.0))
		_hit_end[i] = _rain_rng.randf() * 0.8

func _update_hits(delta: float, r: float) -> void:
	var on: bool = r > 0.05 and Game.cam != null and Game.terrain != null
	hits.visible = on
	if not on:
		return
	_now += delta
	_hit_mat.set_shader_parameter("now", _now)
	if Game.daynight != null:
		_hit_mat.set_shader_parameter("bright", lerpf(0.85, 0.42, Game.daynight.night_amount(Game.daynight.hour)))
	var mm := hits.multimesh
	var c: Vector3 = Game.cam.position
	var reach: float = 14.0 + Game.cam.dist * 0.75
	var lim: float = Game.HALF - 1.0
	var water: float = Game.terrain.WATER_Y
	for i in int(HITS * clampf(r, 0.0, 1.0)):
		if _now < _hit_end[i]:
			continue
		var x: float = clampf(c.x + _rain_rng.randf_range(-reach, reach), -lim, lim)
		var z: float = clampf(c.z + _rain_rng.randf_range(-reach, reach), -lim, lim)
		var y: float = Game.terrain.height_at(x, z)
		var wet: bool = y < water - 0.05
		var dur: float = _rain_rng.randf_range(0.6, 0.95) if wet else _rain_rng.randf_range(0.22, 0.34)
		var size: float = _rain_rng.randf_range(0.8, 1.6) if wet else _rain_rng.randf_range(0.55, 1.0)
		var at := Vector3(x, (water + 0.06) if wet else (y + 0.04), z)
		var seen: float = 1.0 if Game.is_visible_cell(at) else 0.4
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
		mm.set_instance_custom_data(i, Color(_now, dur, 1.0 if wet else 0.0, (0.4 if wet else 0.6) * seen))
		_hit_end[i] = _now + dur + _rain_rng.randf() * 0.12
