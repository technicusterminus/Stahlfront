extends Node
## Liste der Wiederholungen im Hauptmenü und Steuerleiste während des Abspielens (Pause, Tempo).

const Replay = preload("res://scripts/replay.gd")
const NAMES := {"west": "Westbund", "red": "Rote Allianz", "shadow": "Schattenfront"}

static func open(h) -> void:
	var layer: Control = h._dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	var p = h._center_panel(layer, 760)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(h._label("Wiederholungen", 26, Color(1, 1, 1)))
	v.add_child(h._label("Freie Gefechte und LAN-Partien werden aufgezeichnet. Zum Abspielen ist dieselbe Spielfassung nötig.", 13, Color(0.7, 0.78, 0.88)))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 360)
	v.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var n := 0
	for path in Replay.files():
		var d: Dictionary = Replay.load_file(path)
		if d.is_empty():
			continue
		n += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var secs := int(d["ticks"]) / 60
		var net: Dictionary = d.cfg.get("net", {})
		var factions: Array = net.get("factions", d.cfg.get("solo_factions", []))
		var who: Array = factions.map(func(f): return NAMES.get(f, f))
		var teams: Array = net.get("teams", [])
		var sides := {}
		for i in who.size():
			var team := int(teams[i]) if i < teams.size() else 0
			var key := team if team > 0 else -i - 1
			if not sides.has(key):
				sides[key] = []
			sides[key].append(who[i])
		var matchup: Array = sides.values().map(func(side): return " + ".join(side))
		var old: bool = String(d["version"]) != Replay.version()
		var l = h._label("%s · %d:%02d · %s%s" % [String(d["date"]), secs / 60, secs % 60, " gegen ".join(matchup), "  (andere Spielfassung)" if old else ""], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b = h._button("Abspielen", func():
			layer.queue_free()
			start(h, d), Vector2(110, 34))
		b.disabled = old
		b.modulate = Color(1, 1, 1, 0.4 if old else 1.0)
		row.add_child(b)
	if n == 0:
		list.add_child(h._label("Noch keine Wiederholung vorhanden.", 15))
	v.add_child(h._button("Zurück", layer.queue_free, Vector2(120, 44)))

static func start(h, d: Dictionary, pause_at := -1) -> void:
	if h.menu_layer != null:
		h.menu_layer.queue_free()
		h.menu_layer = null
	Game.lockstep.start_replay(d)
	var cfg: Dictionary = (d["cfg"] as Dictionary).duplicate(true)
	if cfg.has("net"):
		cfg["net"]["me"] = 0
	h.start_requested.emit(cfg)
	if pause_at == 0:
		Game.lockstep.set_replay_speed(0)
	elif pause_at > 0:
		Game.lockstep.replay_forward_to(pause_at)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.position = Vector2(-230, 84)
	h.root.add_child(bar)
	bar.add_child(h._label("WIEDERHOLUNG", 15, Color(1, 0.85, 0.4)))
	for sp in [0, 1, 2, 4, 8]:
		bar.add_child(h._button("Pause" if sp == 0 else "%d×" % sp, func(): Game.lockstep.set_replay_speed(sp), Vector2(62, 32)))
	var seek := HBoxContainer.new()
	seek.add_theme_constant_override("separation", 8)
	seek.set_anchors_preset(Control.PRESET_CENTER_TOP)
	seek.position = Vector2(-230, 124)
	h.root.add_child(seek)
	var duration := ceili(float(d["ticks"]) / Game.lockstep.TPS)
	var clock = h._label("", 15, Color(0.82, 0.9, 1.0))
	seek.add_child(clock)
	var target := HSlider.new()
	target.name = "Vorspulziel"
	target.max_value = duration
	target.step = 1.0
	target.custom_minimum_size.x = 140
	target.tooltip_text = "Zielzeit wählen"
	seek.add_child(target)
	var go = h._button("", func(): _go_to(h.get_tree(), d, int(target.value)), Vector2(155, 32))
	go.name = "Vorspulen"
	seek.add_child(go)
	var refresh := func():
		var current := floori(float(Game.lockstep.tick) / Game.lockstep.TPS)
		clock.text = "%s / %s" % [_time(current), _time(duration)]
		var destination := mini(int(target.value) * Game.lockstep.TPS, int(d["ticks"]))
		go.text = ("Zurück zu %s" if destination < Game.lockstep.tick else "Bis %s vorspulen") % _time(int(target.value))
		go.disabled = destination == Game.lockstep.tick
	target.value_changed.connect(func(_value): refresh.call())
	var timer := Timer.new()
	timer.wait_time = 0.2
	timer.ignore_time_scale = true
	timer.autostart = true
	timer.timeout.connect(refresh)
	seek.add_child(timer)
	refresh.call()

static func _go_to(tree: SceneTree, recording: Dictionary, seconds: int) -> void:
	var destination := mini(seconds * Game.lockstep.TPS, int(recording["ticks"]))
	if destination < Game.lockstep.tick:
		Game.pending_replay_seek = {"recording": recording, "seconds": seconds}
		tree.reload_current_scene.call_deferred()
	elif destination > Game.lockstep.tick:
		Game.lockstep.replay_forward_to(seconds)

static func _time(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]
