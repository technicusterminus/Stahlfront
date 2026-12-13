extends Node3D
## Lokale, rein optische Szenen. Bewegung und Licht folgen der Spieluhr.
const M = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const COLORS := {"west": Color("#64dcff"), "red": Color("#ff9953"), "shadow": Color("#ffd376")}
var kind: String
var start: float
var hue: Color
var parts: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var _shell: MeshInstance3D
var _crown: Node3D
var _contact := {}
var _trails := []
var _step := -1

func setup(effect: String, at: Vector3, stamp: float, faction: String) -> void:
	position = at
	kind = effect
	start = stamp
	hue = COLORS[faction]
	if Game.time - start > 50 and kind not in ["prism", "shield"]:
		queue_free()
		return
	match kind:
		"prism", "shield": _dome()
		"flight": _rescue()
		"lanterns": _lanterns()
		_: _street()
	_process(0.0)

func _lamp(p: Node3D, at: Vector3, color: Color, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = radius
	light.light_color = color
	light.light_energy = 0
	p.add_child(light)
	lights.append(light)

func _dome() -> void:
	if kind == "shield":
		for goal in Game.mission._objs:
			if goal.id == "shield":
				_contact = goal.c
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/prism_shell.gdshader")
	mat.set_shader_parameter("hue", hue)
	_shell = MeshInstance3D.new()
	var surface := SphereMesh.new()
	surface.is_hemisphere = true
	surface.radius = 1.0
	surface.height = 1.0
	surface.radial_segments = 72
	_shell.mesh = surface
	_shell.material_override = mat
	_shell.position.y = 1.4
	add_child(_shell)
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown = M.node(self)
	var glass := M.glow(hue, 2.2)
	for i in 12:
		var rib := M.node(_crown)
		rib.rotation.y = TAU * i / 12.0
		var shard := M.node(rib, Vector3(0, 0, 5.5))
		M.cyl(shard, 0, 0.55, 3.5, Vector3.UP * 1.75, glass, Vector3.ZERO, 4)
		M.cyl(shard, 0.55, 0, 1.8, Vector3.DOWN * 0.9, glass, Vector3.ZERO, 4)
		parts.append(shard)
	_lamp(self, Vector3.UP * 12, hue, 32)

func _rescue() -> void:
	for i in 3:
		var plane := M.build_plane(Color("#588cab"))
		add_child(plane)
		parts.append(plane)
		for side in [-1, 1]:
			_trails.append(FX.wing_vapor(plane, Vector3(side * 4.4, 0, -1)))
			M.sph(plane, 0.16, Vector3(side * 4.4, 0, -0.5), M.glow(hue, 4.0))
		_lamp(plane, Vector3(0, -1.5, 1), hue, 25)

func _lanterns() -> void:
	var paper := M.mat(Color("#ff9238"), 0.0, 0.8, 1.2)
	for i in 32:
		var lantern := M.node(self)
		M.cyl(lantern, 0.39, 0.31, 0.96, Vector3.ZERO, paper, Vector3.ZERO, 8)
		M.sph(lantern, 0.22, Vector3.DOWN * 0.43, M.glow(Color("#ffdc82"), 3.5))
		parts.append(lantern)
	_lamp(self, Vector3(0, 4, 11), hue, 18)

func _street() -> void:
	var towards: Vector3 = Game.sites.kuppel - position
	towards.y = 0
	if towards.length() < 4.0:
		towards = Vector3.RIGHT * 30.0
	var side := towards.normalized().cross(Vector3.UP)
	for i in 12:
		var frac := i / 11.0
		var offset := towards.limit_length(46.0) * (frac - 0.34) + side * (6.5 if i % 2 else -6.5)
		var p := position + offset
		var cell := Game.nearest_free(Game.world_to_cell(p), 5, false)
		p = Game.cell_center(cell)
		p.y = Game.terrain.ground_y(p.x, p.z)
		var root := M.node(self, p - position)
		parts.append(root)
		var metal := M.mat(Color("#465469"), 0.7)
		if kind in ["steam", "mist"] and i % 2 == 0:
			M.cyl(root, 1.2, 1.5, 0.33, Vector3.UP * 0.12, metal)
			for j in range(-2, 3):
				M.box(root, Vector3(1.7, 0.12, 0.1), Vector3(0, 0.29, j * 0.35), M.dark())
			var plume := FX.smoke_column(root, Vector3.UP * 0.45)
			plume.name = "Vapour"
			plume.emitting = false
			plume.amount = 16
			plume.speed_scale = 1.8 if kind == "steam" else 0.68
			var fog := MeshInstance3D.new()
			fog.name = "Haze"
			var quad := QuadMesh.new()
			quad.size = Vector2(18, 5) if kind == "mist" else Vector2(6, 13)
			fog.mesh = quad
			fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/street_mist.gdshader")
			mat.set_shader_parameter("steam", kind == "steam")
			fog.material_override = mat
			root.add_child(fog)
		M.cyl(root, 0.12, 0.22, 1.6, Vector3.UP * 0.8, metal)
		M.cyl(root, 0.24, 0.24, 0.58, Vector3.UP * 1.65, M.glow(hue, 4.0)).name = "Lens"
		if i % 3 == 0:
			_lamp(root, Vector3.UP * 2, hue, 12)

func _process(_delta: float) -> void:
	var t: float = Game.time - start
	if t > 36 and kind not in ["prism", "shield", "lanterns"]:
		queue_free()
		return
	visible = Game.is_visible_cell(position)
	var step := int(t * 2)
	match kind:
		"prism", "shield":
			var rise := smoothstep(0, 7, t)
			var shield := kind == "shield"
			# Die Kontaktzeit kann abbrechen. Erst der tatsächliche Abschluss
			# lässt den Schild und die Lichter der Stadt dauerhaft stehen.
			if shield:
				var mission = Game.mission
				var contact: float = Game.time - mission.flags.get(_contact.key, Game.time)
				rise = 1.0 if mission.done.has("shield") else clampf(contact / _contact.s, 0.0, 1.0)
				_crown.visible = rise > 0.0
			_shell.scale = Vector3(1, 0.8, 1) * (10.5 + (14.0 if shield else 5.0) * rise)
			_shell.material_override.set_shader_parameter("elapsed", t)
			var intensity := 0.86 if shield else 0.48 * (1 - 0.82 * smoothstep(15, 29, t))
			_shell.material_override.set_shader_parameter("energy", rise * intensity)
			_crown.position.y = 5 + rise * (10 if shield else 7)
			_crown.rotation.y = 0.16 * t
			for i in parts.size():
				parts[i].position.y = sin(t * 1.8 + i * PI / 3) * 0.9
				parts[i].rotation.x = 1.25 * (1 - rise) + 0.25
			lights[0].light_energy = 5.0 * rise
		"flight":
			for i in parts.size():
				var z := (t - 5.7 - i * 0.67) * 12
				var wing := parts[i]
				wing.position = Vector3(0.3 * z + [0, -12, 12][i], 15 + z * z * 0.0014, z)
				wing.rotation = Vector3(-atan(z * 0.0028), 0.29, sin(t * 0.7) * 0.32)
				wing.visible = Game.is_visible_cell(wing.global_position)
				for k in 2:
					_trails[2 * i + k].emitting = wing.visible and visible
				lights[i].light_energy = 3.5
			if t > 14:
				queue_free()
		"lanterns":
			lights[0].light_energy = 3.0 + 0.28 * sin(t * 5.5)
			for i in parts.size():
				var age := t - i * 0.68
				var a := i * 2.4
				parts[i].visible = age >= 0 and age < 28
				parts[i].position = Vector3(13 * cos(a) + age * 0.55, 1 + age * (1.1 + i % 4 * 0.18), 13 * sin(a) + sin(age))
				parts[i].rotation.z = 0.17 * sin(age + i)
			if t > 50:
				queue_free()
		_:
			for i in parts.size():
				var root := parts[i]
				root.visible = Game.is_visible_cell(root.global_position)
				var age := t - i * 0.72
				var on := age < 0 if kind == "outage" else age > 0
				root.get_node("Lens").visible = on
				if i % 3 == 0:
					lights[i / 3].light_energy = 2.4 if on else 0.0
				if kind in ["mist", "steam"] and i % 2 == 0:
					root.get_node("Vapour").emitting = age > 0 and age < 15 and root.visible and visible
					var fog := root.get_node("Haze") as MeshInstance3D
					fog.position = Vector3(0.25 * age, 1.4 + 0.3 * sin(age + i), 0.0) if kind == "mist" else Vector3(0, 5.5, 0)
					fog.material_override.set_shader_parameter("age", age)
				if step != _step and age >= 0 and age < 0.5 and root.visible and visible:
					if kind == "outage":
						FX.weld(root.global_position + Vector3.UP * 1.6)
					else:
						FX.sparkle(root.global_position, hue)
	_step = step
