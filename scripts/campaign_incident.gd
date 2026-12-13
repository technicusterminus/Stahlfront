extends PanelContainer
## Ein Funkruf pro Kapitel. Die Welt läuft weiter. Alle Zeitpunkte und die
## Antwort liegen in den Missionsflags, auch beim Laden mitten im Gespräch.
const FX = preload("res://scripts/fx.gd")
const WINDOW := 30.0
const RADIUS := 38.0
const PULSES := [12.0, 30.0, 48.0, 66.0]
const CALLS := {
	"c3": {"after": "pass", "at": ["mid", 0, 0], "speaker": "Mira Tanaka", "title": "Eisregen am Pass",
		"line": "Die Straße friert zu. Wir haben einen Satz Winterketten und genug Blech für die Ladeflächen. Für beides reicht die Zeit nicht.",
		"options": ["Lkw reparieren und 25 % verstärken", "Winterketten · Lkw 35 % schneller"], "rain": 0.72},
	"c4": {"after": "cross", "at": ["mid", 26, 0], "speaker": "Hauptmann Reyes", "title": "Das letzte Signal",
		"line": "Falkes Sender fällt aus. Ich kann die Reserve ans Ufer schicken oder mit ihr die Peilung vorbereiten.",
		"options": ["Vier Helfer ans Nordufer", "Peilung in 16 statt 32 Sekunden"]},
	"c5": {"after": "home", "at": ["me", 0, 14], "speaker": "Dr. Brandt", "title": "Lichter am Lazarett",
		"line": "Die letzte Maschine ist über uns. Was soll sie abwerfen?",
		"options": ["Lazarett · viermal 35 % Heilung", "Baumaterial · 1.500 zusätzliche Credits"]},
	"r3": {"after": "dig", "at": ["mid", -12, 7], "speaker": "Dmitri Karpow", "title": "Nachbeben",
		"line": "Der Schacht gibt nach. Mischa und die Familien sind draußen. Verbände anlegen oder Tragen bauen?",
		"options": ["Verbände · 40 % mehr Leben", "Tragen · Gerettete 45 % schneller"]},
	"r4": {"after": "build", "at": ["mid", -28, 24], "speaker": "Dmitri Karpow", "title": "Hochwasser",
		"line": "Der Regen drückt durch die Fugen. Die Arbeiter können hier eine Werkstatt aufbauen oder die Wagen für die Überfahrt umrüsten.",
		"options": ["Werkstatt · viermal 35 % Reparatur", "Versorgungswagen 50 % schneller"], "rain": 0.9},
	"r5": {"after": "mast2", "at": ["mid", 17, -21], "speaker": "Nastja Petrowa", "title": "Eine zweite Frequenz",
		"line": "Drei Funkwagen warten auf das Abfahrtszeichen. Ich kann sie auf einen Umweg schicken oder den Bahnschutz rufen.",
		"options": ["Falschmeldung · Funkwagen 40 % langsamer", "Drei Helfer an die Fluchtstrecke"]},
	"s3": {"after": "spur2", "at": ["mid", -12, 7], "speaker": "Asha Karim", "title": "Zwei Fährten",
		"line": "Die Wache am Außenposten hört uns. Pip kann sie vom Bunker weglocken oder mit den Fahrern zurückkommen.",
		"options": ["Wache zur ersten Spur locken", "Zwei Buggys zum Tunnel"]},
	"s4": {"after": "convoy_meet", "at": ["path:0.38", 0, 0], "speaker": "Jago Moreau", "title": "Die letzte Ersatzkiste",
		"line": "Die Kiste ist trocken geblieben. Ich kann mit den Teilen die Wagen flicken oder den Generator schneller starten.",
		"options": ["Wagen reparieren und 30 % verstärken", "Generator in 12 statt 22 Sekunden"]},
	"s5": {"after": "kasten2", "at": ["mid", 17, -21], "speaker": "Lena Voss", "title": "Das offene Gleis",
		"line": "Die Leitung zum Bahnhof ist noch offen. Ich kann den Verfolgern einen falschen Treffpunkt nennen oder die Kopie vorbereiten.",
		"options": ["Verfolger zum zweiten Kasten umlenken", "Letzte Kopie in 10 statt 20 Sekunden"]},
}

var runner
var call_data: Dictionary
var point: Vector3
var answers: Array[Button] = []
var _clock: Label
var _meter: ProgressBar
var _message: Label
var _accent: Color

func setup(r) -> void:
	runner = r
	call_data = CALLS[r.m.id]
	point = r._pos(call_data.at)
	if r.m.id in ["r4", "s4"]:
		point = _gantry_site(point, 6.0 if r.m.id == "r4" else 3.6)
	_accent = preload("res://scripts/campaign_chronicle.gd").STYLES[r.m.faction][1]
	name = "Funkentscheidung"
	hide()
	add_theme_stylebox_override("panel", r._style(Color("#0a141df6"), _accent))
	custom_minimum_size.x = 346
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	var head := HBoxContainer.new()
	stack.add_child(head)
	var face := TextureRect.new()
	face.texture = r._portrait(r.PORTRAITS[call_data.speaker])
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.custom_minimum_size = Vector2(48, 48)
	head.add_child(face)
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	who.add_child(r._lbl(call_data.speaker.to_upper(), 12, _accent))
	who.add_child(r._lbl(call_data.title, 18, Color.WHITE))
	var focus := Button.new()
	focus.text = "⌖"
	focus.tooltip_text = "Schauplatz zeigen"
	focus.custom_minimum_size.x = 36
	focus.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus.pressed.connect(func(): Game.cam.look_at_pos(point))
	head.add_child(focus)
	_message = r._lbl(call_data.line, 15)
	stack.add_child(_message)
	for i in 2:
		var button := Button.new()
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.text = call_data.options[i]
		button.custom_minimum_size.y = 36
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed"]:
			var strength := float({"normal": 0.10, "hover": 0.25, "pressed": 0.40}[state])
			var frame: StyleBoxFlat = r._style(Color("#09141c").lerp(_accent, strength), Color(_accent, strength * 2.4))
			frame.set_corner_radius_all(3)
			frame.content_margin_top = 5
			frame.content_margin_bottom = 5
			frame.border_width_left = 3
			button.add_theme_stylebox_override(state, frame)
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(answer.bind(i))
		stack.add_child(button)
		answers.append(button)
	_clock = r._lbl("", 13, _accent)
	stack.add_child(_clock)
	_meter = ProgressBar.new()
	_meter.max_value = WINDOW
	_meter.show_percentage = false
	_meter.custom_minimum_size.y = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = _accent
	_meter.add_theme_stylebox_override("fill", fill)
	stack.add_child(_meter)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _gantry_site(origin: Vector3, width: float) -> Vector3:
	# Beide Füße müssen am Ufer stehen, auch wenn die Straße direkt am Wasser verläuft.
	for radius in range(0, 21, 2):
		for i in 16:
			var p := origin + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16) * radius
			var side := Vector3.RIGHT * width
			if runner._dry(p) and runner._dry(p - side) and runner._dry(p + side):
				p.y = Game.terrain.ground_y(p.x, p.z)
				return p
	return origin

func _modify(group: Array, speed: float, health: float) -> void:
	for unit in group:
		if speed != 1.0:
			unit.def = unit.def.duplicate()
			unit.def.speed *= speed
		if health != 1.0:
			unit.max_hp *= health
			unit.hp = unit.max_hp
		FX.sparkle(unit.position, _accent)

func _support(key: String, count: int, at: Array) -> void:
	runner._do({"do": "spawn", "side": "me", "def": key, "n": count, "at": at, "tag": "army", "spread": 6.0})

# Die Missionsdefinition wird nach dem Laden frisch erzeugt. Nur Änderungen
# an ihr wiederholen, niemals Guthaben, Einheiten oder Heilung erneut vergeben.
func _configure(choice: int) -> void:
	var id: String = runner.m.id
	if choice == 1 and id in ["c4", "s4", "s5"]:
		var change: Array = {"c4": ["bearing", 16.0], "s4": ["repair", 12.0], "s5": ["copy3", 10.0]}[id]
		for goal in runner._objs:
			if goal.id == change[0]:
				goal.c.s = change[1]
				if id == "s4":
					goal.text = goal.text.replace("22 Sekunden", "12 Sekunden")
	if id == "s5" and choice == 0:
		for ev in runner.m.events:
			if ev.get("diversion") == "warning":
				ev.do[0].text = "FALSCHE FÄHRTE · DIE VERFOLGER DREHEN AB"
			elif ev.get("diversion") == "pursuit":
				for wave in ev.do:
					wave.erase("attack_tag")
					wave.attack_at = call_data.at

func answer(choice: int) -> void:
	var f: Dictionary = runner.flags
	if get_tree().paused or choice not in [0, 1] or runner.finished or not f.has("call_start") or f.has("call_choice"):
		return
	f.call_choice = choice
	f.call_answer = Game.time
	_configure(choice)
	var first := choice == 0
	match runner.m.id:
		"c3", "s4":
			var west: bool = runner.m.id == "c3"
			if first or west:
				_modify(runner._alive("convoy" if west else "transport"), 1.0 if first else 1.35, (1.25 if west else 1.3) if first else 1.0)
		"c4":
			if first:
				_support("inf", 4, call_data.at)
		"c5":
			if not first:
				Game.players[0].credits += 1500
		"r3":
			_modify(runner._alive("rescued") + runner._alive("mischa"), 1.0 if first else 1.45, 1.4 if first else 1.0)
		"r4":
			if not first:
				_modify(runner._alive("convoy"), 1.5, 1.0)
		"s3":
			if first:
				runner._do({"do": "convoy", "tag": "a1_guard", "to": ["mid", -49, 52]})
				Game.reveals.append({"pos": runner._pos(["mid", -49, 52]), "radius": 38.0, "until": Game.time + 65.0, "pid": 0})
			else:
				_support("buggy", 2, call_data.at)
	Audio.sfx("ready")
	print("FUNK ", runner.m.id, " Wahl ", choice + 1, " t=", int(Game.time - runner.t0))
	_display()

func _consequence() -> void:
	var f: Dictionary = runner.flags
	if runner.m.id == "r5" and not f.has("call_vans") and runner.tag_total.has("transport"):
		f.call_vans = true
		if f.call_choice == 0:
			_modify(runner._alive("transport"), 0.6, 1.0)
		else:
			_support("inf", 3, ["path:0.72", 0, 0])
		print("FUNK r5 Funkwagen ", runner._alive("transport").size())
	if runner.m.id in ["c5", "r4"] and f.call_choice == 0:
		var pulse: int = f.get("call_pulse", 0)
		if pulse >= PULSES.size() or Game.time - f.call_answer < PULSES[pulse]:
			return
		f.call_pulse = pulse + 1
		for u in runner._mine(func(unit): return not unit.flying and not unit.naval):
			if Game.flat_dist(u.position, point) <= RADIUS and u.hp < u.max_hp:
				u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.35)
				FX.sparkle(u.position, _accent)
		FX.ring(point, _accent, RADIUS, 1.5)
		print("FUNK ", runner.m.id, " Versorgung ", pulse + 1)

func _display() -> void:
	var f: Dictionary = runner.flags
	var chosen := f.has("call_choice")
	var supply: bool = runner.m.id in ["c5", "r4"] and f.get("call_choice") == 0 and f.get("call_pulse", 0) < 4
	visible = not runner.finished and f.has("call_start") and (not chosen or supply or Game.time - f.call_answer < 6.0)
	if not visible:
		return
	for button in answers:
		button.visible = not chosen
	_clock.visible = not chosen
	_meter.visible = not chosen
	if supply:
		var pulse: int = f.get("call_pulse", 0)
		_message.text = "Bodentruppen im Kreis sammeln · +35 %% Leben\nVersorgung %d/4 in %s" % [pulse + 1, runner._clock(PULSES[pulse] - (Game.time - f.call_answer))]
	elif chosen:
		_message.text = "✓  " + call_data.options[f.call_choice]
	else:
		_meter.value = maxf(0, WINDOW - (Game.time - f.call_start))
		_clock.text = "Ohne Antwort gilt die erste Wahl in " + runner._clock(_meter.value)

func restore() -> void:
	if runner.flags.has("call_choice"):
		_configure(runner.flags.call_choice)
	if runner.flags.has("call_start"):
		_stage()
	_display()

func _stage() -> void:
	var scene := preload("res://scripts/campaign_incident_scene.gd").new()
	runner.add_child(scene)
	scene.setup(self)

func tick() -> void:
	var f: Dictionary = runner.flags
	if not runner.done.has(call_data.after):
		return
	if not f.has("call_start"):
		f.call_start = Game.time
		_stage()
		if call_data.has("rain"):
			f.call_weather = Game.rain_target
			Game.set_rain(call_data.rain)
		Audio.sfx("ui_click")
		print("FUNK ", runner.m.id, " eingegangen t=", int(Game.time - runner.t0))
	var elapsed: float = Game.time - f.call_start
	if f.has("call_weather") and elapsed >= 65.0:
		Game.set_rain(f.call_weather)
		f.erase("call_weather")
	if not f.has("call_choice") and elapsed >= WINDOW:
		answer(0)
	if f.has("call_choice"):
		_consequence()
	_display()
