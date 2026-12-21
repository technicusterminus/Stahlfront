extends Node
## Dieselbe Nacht, drei Blickwinkel. Das nächste Bild beginnt erst, wenn
## die Gruppe den Ort wirklich erreicht. Keine Änderung an den Siegbedingungen.
const Scene = preload("res://scripts/aurelia_scene.gd")
const CUES := {
	"c6": [["advance", "Die Lichter gehen aus", "outage"], ["bombers", "Der Himmel ist frei", "flight"], ["mira", "Brandts Schlüssel", "prism"]],
	"r6": [["bridge", "Ausfall am Brückenkopf", "outage"], ["glass", "Dampf über der Kreuzung", "steam"], ["dome", "Die Kuppel antwortet", "prism"]],
	"s6": [["tunnel", "Ein Puls im Tunnel", "outage"], ["rise", "Lichter im Nebel", "mist"], ["dome", "Unter dem Glas", "prism"]],
	"c7": [["final_east", "Die Suche beginnt", "flight"], ["final_station", "Zwei Höfe melden sich", "route"],
		["final_transfer", "Die Altstadt lebt", "route"], ["cut", "Das letzte Licht", "outage"], ["hold", "Elins Lichtschild", "shield"]],
	"r7": [["final_east", "Rückstau am Schacht", "steam"], ["final_station", "Die Pumpen laufen", "route"],
		["final_transfer", "Luft für den Westen", "steam"], ["chamber", "Die Stadt atmet", "prism"]],
	"s7": [["final_east", "Nebel am Bahnsteig", "mist"], ["final_station", "Offene Türen", "route"],
		["final_transfer", "Lichter im Glasviertel", "route"], ["asha", "Ein Feuer für alle", "lanterns"]]
}
const BLOCKS := ["glasviertel", "altstadt", "ostviertel"]
var runner
var cues: Array
var scene
var button: Button
var phase := -1
var _view := {}
var _shot_time := 0.0
var _last_position := Vector3.ZERO

func setup(r) -> void:
	runner = r
	cues = CUES[r.m.id]
	button = Button.new()
	button.hide()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Acht Sekunden mitfliegen. Bewege die Kamera, um selbst zu übernehmen."
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_toggle)
	r._obj_body.add_child(button)
	set_process(false)

func _index() -> int:
	for i in range(cues.size() - 1, -1, -1):
		if runner.done.has(cues[i][0]):
			return i
	return -1

func _target(block: String) -> float:
	if runner.m.id.ends_with("6"):
		return [1.0, 0.0, 0.0, 0.2][phase + 1]
	if runner.m.id == "c7" and phase >= 3 and not runner.done.has("shield"):
		return 0.2 if block == "ostviertel" and runner.done.has("backup") else 0.0
	if phase >= 3:
		return 1.0
	if block == "ostviertel" and (phase >= 1 or runner.done.has("backup")):
		return 0.8
	if phase == 2:
		return 0.7
	return 0.2

func power(block: String) -> float:
	var f: Dictionary = runner.flags
	if phase < 0 or not f.has("grid_from"):
		return _target(block)
	var distance: float = Game.flat_dist(_origin(), Game.sites[block])
	var elapsed: float = Game.time - f.grid_time - distance / 13.0
	var previous: float = f.grid_from.get(block, 0.2)
	return lerpf(previous, _target(block), smoothstep(0.0, 2.5, elapsed))

func _origin() -> Vector3:
	var cue: Array = cues[phase]
	if cue[2] in ["prism", "shield", "lanterns"] or cue[0] == "cut":
		return Game.sites.kuppel
	if cue[0] == "bombers":
		return runner._pos(["mid", -27, 42])
	if cue[0] == "final_station":
		return Game.sites.metro_ost
	for goal in runner._objs:
		if goal.id == cue[0] and goal.has("mark"):
			return runner._pos(goal.mark)
	return Game.sites.kuppel

func tick() -> void:
	var next := _index()
	if next > phase:
		var before := {}
		for block in BLOCKS:
			before[block] = power(block)
		phase = next
		runner.flags.grid_time = Game.time
		runner.flags.grid_from = before
		_stage()
		var at := _origin()
		if Game.is_visible_cell(at):
			if cues[phase][2] in ["outage", "steam"]:
				get_parent().react(at)
			if Game.flat_dist(at, Game.cam.position) < 95.0:
				Audio.sfx({"outage": "thunder_far", "flight": "engine_prop", "steam": "engine_tank",
					"mist": "engine_drone", "route": "ready", "prism": "stinger", "shield": "stinger", "lanterns": "ready"}[cues[phase][2]], -9.0)
		print("AURELIA ", runner.m.id, " ", cues[phase][0], " ", cues[phase][2], " t=", int(Game.time - runner.t0))
	if phase >= 0:
		var effect: String = cues[phase][2]
		var limit := 10.0 if effect == "flight" else 28.0
		var active: bool = effect == "shield" or Game.time - runner.flags.grid_time < limit
		button.visible = not _view.is_empty() or (active and Game.is_visible_cell(_origin()))

func restore() -> void:
	phase = _index()
	if phase < 0:
		return
	# Bei älteren Spielständen nur den erreichten Zustand herstellen.
	if not runner.flags.has("grid_time"):
		runner.flags.grid_time = Game.time - 60.0
	_stage()
	tick()

func _stage() -> void:
	_end_shot(true)
	if is_instance_valid(scene):
		scene.queue_free()
	scene = Scene.new()
	add_child(scene)
	scene.setup(cues[phase][2], _origin(), runner.flags.grid_time, runner.m.faction)
	button.text = "Kamerafahrt · " + cues[phase][1]

func _toggle() -> void:
	if get_tree().paused or runner.finished:
		return
	if not _view.is_empty():
		_end_shot(true)
		return
	var cam = Game.cam
	cam.reset_battle_view()
	_view = {"pos": cam.position, "yaw": cam.yaw, "pitch": cam.pitch, "dist": cam.dist_target}
	_last_position = cam.position
	_shot_time = Game.time
	button.text = "Zurück zum Gefecht"
	set_process(true)

func _end_shot(back: bool) -> void:
	if _view.is_empty():
		return
	if back:
		Game.cam.look_at_pos(_view.pos)
	Game.cam.yaw = _view.yaw
	Game.cam.pitch = _view.pitch
	Game.cam.dist_target = _view.dist
	_view.clear()
	button.text = "Kamerafahrt · " + cues[phase][1]
	set_process(false)

func _input(event: InputEvent) -> void:
	if _view.is_empty() or get_tree().paused:
		return
	if event is InputEventKey and event.pressed:
		_end_shot(false)
	elif event is InputEventMouseButton and event.pressed and event.button_index != MOUSE_BUTTON_LEFT:
		_end_shot(false)

func _process(_delta: float) -> void:
	var cam = Game.cam
	var t: float = (Game.time - _shot_time) / 8.0
	if Game.flat_dist(cam.position, _last_position) > 0.05:
		_end_shot(false)
	elif t >= 1.0 or not Game.is_visible_cell(_origin()):
		_end_shot(true)
	else:
		var blend := smoothstep(0, 0.15, t) * (1.0 - smoothstep(0.83, 1, t))
		var aim := _origin()
		var arc := (t - 0.5) * 1.35
		var direction := -1.0 if runner.m.faction == "shadow" else 1.0
		_last_position = _view.pos.lerp(aim, blend)
		cam.look_at_pos(_last_position)
		cam.yaw = lerp_angle(_view.yaw, direction * arc, blend)
		cam.pitch = lerpf(_view.pitch, deg_to_rad(-26.0 - 10.0 * t), blend)
		var wide: bool = cues[phase][2] in ["shield", "prism", "lanterns"]
		cam.dist_target = lerpf(_view.dist, (100.0 if wide else 82.0) - 30.0 * t, blend)

func stop() -> void:
	_end_shot(true)
	button.hide()
