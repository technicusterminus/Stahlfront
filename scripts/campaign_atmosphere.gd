extends Node
## Sichtbare Gefechte stören nur die unmittelbare Umgebung. Die dauerhafte
## Stromversorgung von Aurelia richtet sich dagegen nach den erreichten Zielen.
const FACADE = preload("res://shaders/building.gdshader")
const CITY = preload("res://scripts/aurelia_sequence.gd")
var runner
var city
var districts := []
var _last_hit := -1.0
var _quiet_until := 0.0
var _night := false

func setup(r) -> void:
	runner = r
	Game.world.get_node("Folk").prepare_paths()
	var sites := Game.world.get_node("Sites") as Node3D
	for site in sites.get_children():
		var walls := []
		var lamps := []
		for piece in site.find_children("*", "MeshInstance3D", true, false):
			var mat = piece.material_override
			if mat is ShaderMaterial and mat.shader == FACADE:
				walls.append(mat)
			if piece.has_meta("street_lamp"):
				lamps.append(piece)
		if walls.is_empty() and lamps.is_empty():
			continue
		districts.append({"name": String(site.name), "pos": site.global_position, "walls": walls, "lamps": lamps,
			"off": Game.fog_material(Color("#313b49"), 0.4), "on": Game.fog_material(Color("#ffd388"), 0.3, 3.5),
			"trip": -100.0, "power": -1.0})
	if CITY.CUES.has(r.m.id) and Game.sites.has("kuppel"):
		city = CITY.new()
		add_child(city)
		city.setup(r)
	_update_grid()

func _update_grid() -> void:
	var night: bool = Game.daynight.night_amount(Game.daynight.hour) > 0.3
	for d in districts:
		var power: float = city.power(d.name) if city != null else 1.0
		var age: float = Game.time - d.trip
		power *= 0.18 + 0.82 * smoothstep(2.0, 8.0, age)
		power = snappedf(power, 0.025)
		if power == d.power and _night == night:
			continue
		d.power = power
		for mat in d.walls:
			mat.set_shader_parameter("grid_power", power)
		for i in d.lamps.size():
			d.lamps[i].material_override = d.on if night and power * d.lamps.size() > i else d.off
	_night = night

func react(pos: Vector3) -> void:
	Game.world.get_node("Folk").shelter(pos)
	Game.world.get_node("Animals").startle(pos)
	for d in districts:
		if Game.flat_dist(pos, d.pos) < 36.0 and Game.time - d.trip > 12.0:
			d.trip = Game.time

func tick() -> void:
	if Game.last_combat_t > _last_hit and Game.time >= _quiet_until:
		_last_hit = Game.last_combat_t
		if Game.time - _last_hit < 1.0 and Game.is_visible_cell(Game.last_combat_pos):
			_quiet_until = Game.time + 3.5
			react(Game.last_combat_pos)
	if city != null:
		city.tick()
	_update_grid()

func restore() -> void:
	_last_hit = Game.last_combat_t
	if city != null:
		city.restore()
	_update_grid()

func stop() -> void:
	if city != null:
		city.stop()
