extends RefCounted
## Optionen: Lautstärke von Musik und Gesamtton. Änderungen gelten sofort und bleiben gespeichert (user://settings.cfg).
## Geöffnet aus dem Hauptmenü und aus dem Pausenmenü.

const PIECE_NAMES := {"menu": "Hauptmenü", "build": "Aufbau", "combat": "Gefecht", "brief": "Einsatzbesprechung",
	"victory": "Sieg", "defeat": "Niederlage"}

static func open(hud) -> void:
	var layer = hud._dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	var p = hud._center_panel(layer, 520)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(hud._label("Optionen", 26, Color(1, 1, 1)))
	v.add_child(hud._label("Ton", 17, Color(0.55, 0.85, 1.0)))
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	_slider_row(hud, grid, "Musik", Music.music_volume, func(x): Music.set_music_volume(x))
	_slider_row(hud, grid, "Gesamtlautstärke", Music.master_volume, func(x): Music.set_master_volume(x))
	var now = hud._label(_now_playing(), 13, Color(0.62, 0.7, 0.78))
	v.add_child(now)
	var hint = hud._label("Änderungen gelten sofort und bleiben gespeichert. F8 schaltet im Spiel den ganzen Ton aus und wieder ein.", 13, Color(0.62, 0.7, 0.78))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(480, 0)
	v.add_child(hint)
	v.add_child(HSeparator.new())
	var done = hud._button("Fertig", func(): layer.queue_free(), Vector2(140, 40))
	done.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(done)

static func _slider_row(hud, grid: GridContainer, text: String, value: float, on_change: Callable) -> void:
	grid.add_child(hud._label(text, 15))
	var s = HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.value = round(value * 100.0)
	s.custom_minimum_size = Vector2(260, 28)
	s.focus_mode = Control.FOCUS_NONE
	grid.add_child(s)
	var pct = hud._label(_pct(s.value), 15, Color(0.8, 0.88, 1.0))
	pct.custom_minimum_size = Vector2(64, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(pct)
	s.value_changed.connect(func(x: float):
		pct.text = _pct(x)
		on_change.call(x / 100.0))

static func _pct(x: float) -> String:
	return "aus" if x <= 0.0 else "%d %%" % int(x)

static func _now_playing() -> String:
	var t: String = Music.track
	if t == "":
		return "Gerade läuft keine Musik."
	if t == "campaign":
		return "Gerade läuft: Kampagne"
	var f := t.get_slice("_", 0)
	var k := t.get_slice("_", 1)
	var fname := String(Defs.factions[f]["name"]) if Defs.factions.has(f) else f
	return "Gerade läuft: %s · %s" % [fname, PIECE_NAMES.get(k, k)]
