extends Node3D
## Kulissen der Ostmetro. Film und Spiel verwenden dieselben Orte. Die Kulissen
## lesen nur den Zielzustand und verändern weder Wegfindung noch Missionszufall.
const Models = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const READY := Color("#67ffb4")
const OPEN := Color("#ffd779")
const CROWDED := Color("#ff715b")
var sites := []

func setup(r) -> void:
	for o in r._objs:
		if o.has("metro_posts"):
			for post in o.metro_posts:
				var point: Vector3 = r._pos(post.at)
				var root := Models.node(self, point)
				var wheel: Node3D
				if r.m.id == "c7":
					_shelter(root)
				elif r.m.id == "s7":
					_fire(root, o.id == "contact")
				elif post.t == "count":
					wheel = _pump(root)
				var ring := boundary(root, post.r)
				sites.append({"node": root, "ring": ring, "wheel": wheel, "turning": false, "goal": o, "post": post})
				root.hide()

func refresh(r) -> void:
	var turning := false
	for site in sites:
		var active: bool = r.started and not r.finished and not r.done.has(site.goal.id) and r._visible(site.goal)
		site.node.visible = active or (r._cine and not r.started)
		site.ring.visible = active
		site.turning = false
		if not active:
			continue
		var ready: bool = r._cond(site.post)
		var crowded: bool = site.post.has("max_units") and r._objective_amount(site.post) > site.post.max_units
		var tint := CROWDED if crowded else (READY if ready else OPEN)
		site.ring.material_override.albedo_color = tint
		site.turning = site.wheel != null and ready
		turning = turning or site.turning
	set_process(turning)

func _process(delta: float) -> void:
	for site in sites:
		if site.turning:
			site.wheel.rotate_z(delta * 2.7)

# Der Kreis liegt auf dem Gelände und entspricht exakt der geprüften Reichweite.
static func boundary(parent: Node3D, radius: float) -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 97:
		var angle := TAU * i / 96.0
		for offset in [-0.21, 0.21]:
			var p: Vector3 = Vector3(cos(angle), 0, sin(angle)) * (radius + offset)
			var world := parent.global_position + p
			p.y = Game.terrain.ground_y(world.x, world.z) - world.y + 0.28
			mesh.surface_set_normal(Vector3.UP)
			mesh.surface_add_vertex(p)
	mesh.surface_end()
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	return ring

func _light(parent: Node3D, at: Vector3, tint: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = 11.0
	light.light_energy = 3.0
	light.position = at
	parent.add_child(light)

func _shelter(p: Node3D) -> void:
	var cloth := Models.mat(Color("#cad7d6"), 0.0, 0.9)
	var blue := Models.mat(Color("#15667f"))
	var lamp := Models.mat(Color("#59e9fe"), 0.1, 0.5, 1.2)
	var steel := Models.mat(Color("#475763"))
	Models.box(p, Vector3(5.6, 2.9, 4), Vector3(0, 1.2, 0), blue)
	Models.box(p, Vector3(2.8, 0.85, 3.98), Vector3(0, 2.95, 0), blue)
	Models.box(p, Vector3(5.7, 0.32, 4.1), Vector3(0, 0.3, 0), steel)
	for side in [-1, 1]:
		Models.box(p, Vector3(3.5, 0.22, 4.6), Vector3(side * 1.45, 3.15, 0), cloth, Vector3(0, 0, -side * 0.41))
		Models.box(p, Vector3(0.14, 2.7, 0.14), Vector3(side * 2.6, 1.32, 2.1), steel)
		Models.box(p, Vector3(1.05, 0.63, 0.14), Vector3(side * 1.78, 1.7, 2.05), lamp)
		for z in [-1.7, 0, 1.7]:
			Models.box(p, Vector3(3.54, 0.26, 0.075), Vector3(side * 1.45, 3.15, z), steel, Vector3(0, 0, -side * 0.41))
			Models.box(p, Vector3(0.1, 2.75, 0.075), Vector3(side * 2.81, 1.3, z), steel)
	Models.box(p, Vector3(1.8, 2.5, 0.12), Vector3(0, 1.2, 2), Models.mat(Color("#10212c")))
	for length in [Vector3(1.6, 0.4, 0.2), Vector3(0.4, 1.6, 0.2)]:
		Models.box(p, length, Vector3(0, 1.55, 2.12), lamp)
	for pos in [Vector3(-2, 0.4, 2.8), Vector3(-2.1, 1.16, 2.8), Vector3(-3.6, 0.4, 2.5)]:
		Models.box(p, Vector3(1.4, 0.72, 0.95), pos, cloth)
		for x in [-0.45, 0.45]:
			Models.box(p, Vector3(0.12, 0.76, 0.99), pos + Vector3(x, 0, 0), blue)
	_light(p, Vector3(0, 3.6, 3.6), Color("#86eaff"))

func _pump(p: Node3D) -> Node3D:
	var iron := Models.mat(Color("#46525b"), 0.72)
	var enamel := Models.mat(Color("#a03021"))
	var brass := Models.mat(Color("#d18a43"), 0.56, 0.42, 0.15)
	var chrome := Models.mat(Color("#aec2c9"), 0.74, 0.38)
	var dark := Models.mat(Color("#212936"))
	Models.box(p, Vector3(6, 1.1, 4), Vector3(0, 0.35, 0), iron)
	for side in [-1, 1]:
		Models.cyl(p, 0.86, 0.86, 4.2, Vector3(1.9 * side, 2.7, 0), enamel)
		Models.cyl(p, 0.68, 0.8, 0.42, Vector3(1.9 * side, 5.03, 0), iron)
		Models.cyl(p, 0.45, 0.45, 0.42, Vector3(1.9 * side, 5.41, 0), dark)
		Models.cyl(p, 0.34, 0.34, 2.5, Vector3(3.2 * side, 2.25, 0), chrome)
		Models.cyl(p, 0.34, 0.34, 1.4, Vector3(3.55 * side, 1.28, 0), iron, Vector3(0, 0, PI / 2))
		Models.cyl(p, 0.34, 0.34, 1.8, Vector3(4.2 * side, 0.64, 0), iron)
		Models.cyl(p, 0.34, 0.34, 1.4, Vector3(2.75 * side, 3.25, 0), iron, Vector3(0, 0, PI / 2))
		for height in [1.2, 3.9, 4.8]:
			Models.cyl(p, 0.95, 0.95, 0.17, Vector3(1.9 * side, height, 0), chrome)
		Models.box(p, Vector3(0.22, 1.72, 0.14), Vector3(side * 2.18, 2.55, 0.82), Models.mat(Color("#ffbe63"), 0.2, 0.5, 1.1))
	Models.cyl(p, 0.42, 0.42, 4.1, Vector3(0, 3.4, 0), iron, Vector3(0, 0, PI / 2))
	var wheel := Models.node(p, Vector3(0, 2.6, 1.25))
	Models.cyl(wheel, 1.62, 1.62, 0.35, Vector3.ZERO, brass, Vector3(PI / 2, 0, 0), 32)
	Models.cyl(wheel, 1.46, 1.46, 0.39, Vector3.ZERO, dark, Vector3(PI / 2, 0, 0), 32)
	for i in 4:
		Models.box(wheel, Vector3(3.1, 0.13, 0.2), Vector3(0, 0, 0.26), brass, Vector3(0, 0, PI * i / 4))
	Models.cyl(wheel, 0.4, 0.4, 0.5, Vector3(0, 0, 0.35), chrome, Vector3(PI / 2, 0, 0), 8)
	Models.cyl(wheel, 0.18, 0.18, 0.6, Vector3(0, 1.23, 0.56), enamel, Vector3(PI / 2, 0, 0))
	_light(p, Vector3(0, 4, 4), Color("#ffa764"))
	return wheel

func _fire(p: Node3D, gate: bool) -> void:
	var stone := Models.mat(Color("#716457"), 0.0, 0.9)
	var wood := Models.mat(Color("#513425"), 0.0, 0.85)
	for i in 12:
		var angle := TAU * i / 12.0
		Models.box(p, Vector3(0.7, 0.7, 0.86), Vector3(cos(angle) * 1.8, 0.3, sin(angle) * 1.8), stone, Vector3(0, -angle, 0))
	for i in 3:
		var angle := TAU * i / 3.0
		Models.cyl(p, 0.29, 0.31, 3.9, Vector3(cos(angle) * 3.8, 0.36, sin(angle) * 3.8), wood, Vector3(PI / 2, -angle, 0))
	var cloth := Models.mat(Color("#d16535"), 0.0, 0.8)
	if gate:
		for x in [-2.7, 2.7]:
			Models.cyl(p, 0.21, 0.32, 5.8, Vector3(x, 2.55, -5), wood)
			Models.box(p, Vector3(1.25, 2.15, 0.12), Vector3(x * 0.65, 3.35, -5), cloth)
		Models.box(p, Vector3(7.2, 0.37, 0.48), Vector3(0, 4.6, -5), wood)
	else:
		for i in 12:
			var angle := TAU * i / 12.0
			Models.box(p, Vector3(0.45, 1.5, 0.74), Vector3(-4 + cos(angle) * 1.45, 0.6, -4 + sin(angle) * 1.45), stone, Vector3(0, -angle, 0))
		for x in [-5.45, -2.55]:
			Models.cyl(p, 0.12, 0.12, 3.5, Vector3(x, 1.65, -4), wood)
		Models.cyl(p, 0.18, 0.18, 3.8, Vector3(-4, 3.3, -4), wood, Vector3(0, 0, PI / 2))
		Models.cyl(p, 0.04, 0.04, 1.4, Vector3(-4, 2.6, -4), wood)
		Models.cyl(p, 0.42, 0.32, 0.65, Vector3(-4, 1.8, -4), cloth)
	FX.flame(p, Vector3.UP * 0.4, 1.7, false)
	_light(p, Vector3.UP * 2.3, Color("#ff964b"))
