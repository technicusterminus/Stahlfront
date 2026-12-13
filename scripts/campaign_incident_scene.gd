extends Node3D
## Reine Kulisse. Die Spieluhr bestimmt die Bewegung auch nach einer Ladepause.
const M = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
var _call
var _id: String
var _plane: Node3D
var _cargo: Node3D
var _canopy: Node3D
var _dish: Node3D
var _lamps: Array[MeshInstance3D] = []
var _stones: Array[Node3D] = []
var _settled := 0
var _zone: MeshInstance3D
var _beat := -1
var _metal := M.mat(Color("#566879"), 0.72)
var _light: Material

func setup(panel) -> void:
	_call = panel
	position = panel.point
	_id = panel.runner.m.id
	_light = M.glow(panel._accent, 3.5)
	match _id:
		"c3", "c4", "c5":
			_flyby()
			if _id == "c4":
				_antenna()
			else:
				_drop()
		"r3":
			for i in 16:
				var rock := M.box(self, Vector3.ONE * (0.55 + (i % 4) * 0.32), Vector3.ZERO, M.mat(Color("#786b60"), 0.0))
				_stones.append(rock)
		"r4", "s4":
			_gantry()
		"r5", "s5":
			_antenna()
		"s3":
			var direction: Vector3 = position.direction_to(panel.runner._pos(["mid", -49, 52]))
			for i in 7:
				var base := _ground(direction * (3 + i * 3.5))
				M.cyl(self, 0.06, 0.12, 1.5, base + Vector3.UP * 0.75, _metal)
				_lamps.append(M.sph(self, 0.32, base + Vector3.UP * 1.5, _light))
	_process(0.0)

func _ground(offset: Vector3) -> Vector3:
	offset.y = Game.terrain.ground_y(position.x + offset.x, position.z + offset.z) - position.y
	return offset

func _flyby() -> void:
	_plane = M.build_plane(Color("#3a7192"))
	add_child(_plane)
	for side in [-1, 1]:
		FX.wing_vapor(_plane, Vector3(4.4 * side, 0, -1)).emitting = true
		M.sph(_plane, 0.17, Vector3(4.4 * side, 0, -0.5), _light)

func _drop() -> void:
	_cargo = M.node(self)
	M.box(_cargo, Vector3(2.4, 1.6, 2), Vector3.UP * 0.8, _metal)
	_canopy = M.node(_cargo)
	M.sph(_canopy, 3.0, Vector3.UP * 6, M.mat(Color("#ff902f")), Vector3(1, 0.75, 1), true)
	for side in [-1, 1]:
		M.box(_cargo, Vector3(0.18, 1.68, 2.06), Vector3(side * 0.76, 0.8, 0), _light)
		for end in [-1, 1]:
			M.cyl(_canopy, 0.045, 0.045, 4.7, Vector3(side * 1.5, 3.8, end * 1.5),
				_metal, Vector3(0.24 * end, 0, -0.24 * side), 6)

func _gantry() -> void:
	var width := 6.0 if _id == "r4" else 3.6
	var paint := M.mat(Color("#e89134"))
	for side in [-1, 1]:
		var foot := _ground(Vector3(side * width, 0, 0))
		M.box(self, Vector3(1.5, 1, 2), foot + Vector3.UP * 0.5, _metal)
		M.box(self, Vector3(0.55, 5.6 - foot.y, 0.55), Vector3(foot.x, (5.6 + foot.y) / 2, 0), paint)
		_lamps.append(M.sph(self, 0.3, Vector3(foot.x, 5.9, 0), _light))
	for h in [4.5, 5.6]:
		M.box(self, Vector3(width * 2, 0.22, 0.5), Vector3.UP * h, _metal)
	for i in 8:
		var step := width / 4.0
		M.box(self, Vector3(Vector2(step, 1.1).length(), 0.15, 0.28), Vector3((i - 3.5) * step, 5.05, 0),
			paint, Vector3(0, 0, atan2(1.1, step) * (-1 if i % 2 else 1)))
	_cargo = M.node(self)
	M.box(_cargo, Vector3(1.6, 0.6, 1.2), Vector3.UP * 4.4, paint)
	M.cyl(_cargo, 0.07, 0.07, 2, Vector3.UP * 3.2, _metal)
	M.box(_cargo, Vector3(1.0, 0.35, 1), Vector3.UP * 2.15, _light)

func _antenna() -> void:
	var offset := Vector3(5, 0, 3)
	for i in 16:
		if _call.runner._dry(position + offset):
			break
		offset = offset.rotated(Vector3.UP, TAU / 16)
	var base := M.node(self, _ground(offset))
	M.cyl(base, 0.8, 1.6, 1.3, Vector3.UP * 0.65, _metal)
	M.cyl(base, 0.12, 0.42, 6, Vector3.UP * 3.0, _metal)
	_dish = M.node(base, Vector3.UP * 6)
	M.sph(_dish, 1.8, Vector3.ZERO, M.mat(Color("#d5dfdc")), Vector3(1, 1, 0.24)).rotation.x = -0.55
	M.cyl(_dish, 0.09, 0.09, 1.8, Vector3(0, 0.45, 0.8), _metal, Vector3(1.02, 0, 0))
	_lamps.append(M.sph(_dish, 0.3, Vector3(0, 0.9, 1.6), _light))

func _process(_delta: float) -> void:
	var f: Dictionary = _call.runner.flags
	var t: float = Game.time - f.call_start
	var serving: bool = _id in ["c5", "r4"] and f.get("call_choice") == 0 and f.get("call_pulse", 0) < 4
	if _call.runner.finished or (t > 36.0 and not serving):
		queue_free()
		return
	if serving and _zone == null:
		_zone = preload("res://scripts/campaign_stage.gd").boundary(self, _call.RADIUS)
		_zone.material_override.albedo_color = _call._accent
	var beat := int(t * 3)
	var pulse := beat != _beat
	_beat = beat
	if is_instance_valid(_plane):
		var z := (t - 4.0) * 11.0
		_plane.position = Vector3(0.38 * z, 14 + z * z * 0.002, z)
		_plane.rotation = Vector3(-atan(0.004 * z), 0.36, sin(t * 0.75) * 0.33)
		if t > 11.0:
			_plane.queue_free()
	if _canopy != null:
		_cargo.visible = t >= 4.0
		var fall := clampf((t - 4.0) / 7.0, 0, 1)
		_cargo.position = Vector3(sin(fall * TAU) * 1.6, (1 - fall) * 13, 0)
		_cargo.rotation.z = sin(fall * TAU) * 0.12
		_canopy.visible = fall < 1
		_canopy.scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 0.15, fall) * (1 - smoothstep(0.86, 1, fall)))
	elif _cargo != null:
		_cargo.position.x = sin(t * 0.85) * (4.8 if _id == "r4" else 2.6)
		if pulse:
			FX.weld(_cargo.global_position + Vector3.UP * 2)
	if _dish != null:
		_dish.rotation.y = t * (1.6 if _id == "s5" else -0.9)
		if pulse and beat % 9 == 0:
			FX.ring(position, _call._accent, 10, 1.4, 1.0)
	for i in _lamps.size():
		var lit := (beat - i) % 9 == 0 if _id == "s3" else beat % 4 != 0
		_lamps[i].visible = lit
		if lit and pulse and _id == "s3":
			FX.dust(_lamps[i].global_position, 1.8)
	for i in range(_settled, _stones.size()):
		var fall := clampf(t - 0.52 * i, 0, 1.6)
		var rock := _stones[i]
		rock.visible = fall > 0
		if fall > 0:
			var at := _ground(Vector3(i - 8, 0, -10 + fall * 2.5))
			rock.position = at + Vector3.UP * (0.42 + 10 * (1 - fall * fall / 2.56))
			rock.rotation = Vector3(fall * 2, i, fall * i)
			if fall >= 1.6:
				_settled += 1
				if t < 0.52 * i + 1.9:
					FX.dust(at + position, 2.5)
