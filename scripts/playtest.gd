extends Node
## Spielertest: schreibt zu jeder Partie mit einem Spieler einen Bericht (Aufstellung, Ausgang, Verlauf, Bildrate) und
## nimmt die Rückmeldung des Testers auf. Alles bleibt auf dem Rechner, bis der Tester das Paket selbst verschickt.
## Dateien: user://spielertest/<Datum>.json. Verändert den Ablauf der Partie nicht (kein Zufall, keine Befehle).

const Replay = preload("res://scripts/replay.gd")
const DIR := "user://spielertest"
const WINDOW := 20.0   # Sekunden echter Zeit je Bildratenwert
const DIFFICULTY := ["Leicht", "Mittel", "Schwer"]
const QUESTIONS := [
	["spass", "Wie viel Spaß hat die Partie gemacht?", ["1 – keinen", "2", "3", "4", "5 – sehr viel"]],
	["staerke", "Wie stark war der Gegner?", ["viel zu leicht", "etwas zu leicht", "passend", "etwas zu schwer", "viel zu schwer"]],
	["fluessig", "Lief das Spiel flüssig?", ["immer", "meistens", "oft geruckelt"]],
	["klar", "War klar, was du als Nächstes tun kannst?", ["immer", "meistens", "oft nicht"]],
]

## Bericht der letzten Partie; übersteht den Wechsel ins Hauptmenü.
static var last_path := ""

var data := {}
var path := ""
var _last_us := 0
var _left := WINDOW
var _warmup := 5.0   # der Ladevorgang gehört nicht in die Bildrate
var _frames := PackedFloat32Array()
var _headless := DisplayServer.get_name() == "headless"

## Bekannter Stand: Commit aus dem Paket (fassung.txt neben der EXE) und Prüfsumme der Skripte.
static func build_id() -> String:
	var f := FileAccess.open(OS.get_executable_path().get_base_dir() + "/fassung.txt", FileAccess.READ)
	var commit := f.get_as_text().strip_edges() if f != null else ""
	return "%s · %s" % [commit, Replay.version()] if commit != "" else Replay.version()

func begin(cfg: Dictionary, loaded: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var net: Dictionary = cfg.get("net", {})
	var game: Dictionary = {"art": "Mission" if cfg.has("mission") else ("Mehrspieler" if not net.is_empty() else "Freies Gefecht"),
		"karte": Game.map_spec.get("name", ""), "parteien": Game.players.filter(func(p): return not p.get("neutral", false)).map(func(p): return {"fraktion": p["faction"], "ki": p["ai"], "team": p.team}),
		"spieler": Game.human, "schwierigkeit": DIFFICULTY[clampi(Game.difficulty, 0, 2)], "kuestenkontrolle": Game.coastal_control != null,
		"geladen": loaded}
	if cfg.has("mission"):
		game["mission"] = String(cfg["mission"])
	var size := DisplayServer.window_get_size()
	data = {"format": 1, "fassung": build_id(), "beginn": Time.get_datetime_string_from_system(), "partie": game,
		"rechner": {"system": "%s %s" % [OS.get_name(), OS.get_version()], "prozessor": OS.get_processor_name(), "kerne": OS.get_processor_count(),
			"grafik": RenderingServer.get_video_adapter_name(), "speicher_gb": int(round(OS.get_memory_info()["physical"] / 1073741824.0)), "fenster": "%dx%d" % [size.x, size.y]},
		"ausgang": "nicht beendet", "dauer": 0, "bildrate": [], "verlauf": [], "verluste": [], "rueckmeldung": {}}
	DirAccess.make_dir_recursive_absolute(DIR)
	path = "%s/%s-%d.json" % [DIR, String(data["beginn"]).replace(":", "-"), Time.get_ticks_msec()]
	last_path = path
	Game.match_ended.connect(_on_match_ended)
	_store()

func _process(_delta: float) -> void:
	if data.is_empty() or _ended():
		return
	if Game.mission != null and Game.mission.finished:
		_finish("Sieg" if Game.mission.result_won else "Niederlage")
		return
	# Echte Zeit zwischen zwei Bildern, unabhängig vom Spieltempo; Pausen und Fenster im Hintergrund zählen nicht
	var now := Time.get_ticks_usec()
	var ms := (now - _last_us) / 1000.0
	var counts := _last_us > 0
	_last_us = now
	if get_tree().paused or not (_headless or get_window().has_focus()):
		_last_us = 0
		return
	if not counts:
		return
	if _warmup > 0.0:
		_warmup -= ms / 1000.0
		return
	_frames.append(ms)
	_left -= ms / 1000.0
	if _left <= 0.0:
		_left = WINDOW
		data["bildrate"].append(_window_stats())
		_frames.clear()
		_store()   # auch nach einem Absturz bleibt der Verlauf bis hierher erhalten

func _window_stats() -> Dictionary:
	var sorted := _frames.duplicate()
	sorted.sort()
	var sum := 0.0
	for ms in sorted:
		sum += ms
	return {"zeit": int(Game.time), "fps": snappedf(sorted.size() * 1000.0 / sum, 0.1), "ms_99": snappedf(sorted[int(sorted.size() * 0.99)], 0.1),
		"ms_max": snappedf(sorted[-1], 0.1), "einheiten": Game.units.size()}

func _ended() -> bool:
	return data["ausgang"] != "nicht beendet"

func _on_match_ended(won: bool) -> void:
	if Game.mission == null and not _ended():
		_finish("Sieg" if won else "Niederlage")

func _finish(result: String) -> void:
	data["ausgang"] = result
	_store()

func _store() -> void:
	data["dauer"] = int(Game.time)
	data["verlauf"] = Game.battle_review.snapshots
	data["verluste"] = Game.battle_review.events
	write(path, data)

func _exit_tree() -> void:
	if not data.is_empty() and not _ended():
		_finish("abgebrochen")

static func write(to: String, content: Dictionary) -> bool:
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(content, "\t"))
	return f.get_error() == OK

static func read(from: String) -> Dictionary:
	if from == "" or not FileAccess.file_exists(from):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(from))
	return d if d is Dictionary else {}

static func reports() -> Array:
	return _newest(DIR, ".json", 30)

static func _newest(dir: String, ending: String, limit: int) -> Array:
	if not DirAccess.dir_exists_absolute(dir):
		return []
	var out: Array = Array(DirAccess.get_files_at(dir)).filter(func(n): return String(n).ends_with(ending))
	out.sort()
	out.reverse()
	return out.slice(0, limit).map(func(n): return dir + "/" + String(n))

## Packt Berichte, Wiederholungen und Protokolle in eine ZIP-Datei. Der Benutzerordner wird aus den Protokollen entfernt.
static func pack(folder := "") -> String:
	if folder == "":
		folder = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_user_data_dir()
	var target := "%s/Stahlfront-Spielertest-%s.zip" % [folder, Time.get_datetime_string_from_system().replace(":", "-")]
	var zip := ZIPPacker.new()
	if zip.open(target) != OK:
		return ""
	var ok := true
	for file in reports() + _newest(Replay.DIR, ".sfw", 10) + _newest("user://logs", ".log", 5):
		var bytes := FileAccess.get_file_as_bytes(file)
		if String(file).ends_with(".log"):
			var home := OS.get_environment("USERPROFILE")
			bytes = bytes.get_string_from_utf8().replace(home, "<Benutzer>").replace(home.replace("\\", "/"), "<Benutzer>").to_utf8_buffer()
		ok = ok and zip.start_file(String(file).trim_prefix("user://")) == OK and zip.write_file(bytes) == OK and zip.close_file() == OK
	ok = zip.close() == OK and ok
	return target if ok else ""

# ---------------------------------------------------------------- Oberfläche

static func open(hud) -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 110   # über Endbildschirm und Missionstafel
	canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.name = "Spielertest"
	hud.add_child(canvas)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.theme = hud.thm
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(dim)
	var v: VBoxContainer = hud._center_panel(dim, 700).get_child(0)
	v.add_child(hud._label("Rückmeldung zum Spielertest", 26, Color.WHITE))
	var file := last_path
	if file == "" and not reports().is_empty():
		file = reports()[0]
	var report := read(file)
	if report.is_empty():
		_text(hud, v, "Noch keine Partie gespielt. Nach jeder Partie kannst du hier vier kurze Fragen beantworten.")
	else:
		_text(hud, v, "Zu deiner letzten Partie: " + describe(report))
		_questions(hud, v, file, report)
	v.add_child(HSeparator.new())
	_text(hud, v, "Das Paket enthält Partieberichte mit Bildrate und Rechnerdaten, deine Antworten, Wiederholungen und Protokolle. Es wird nichts automatisch übertragen. Du schickst die Datei selbst.")
	var state = hud._label("", 14, Color(0.6, 1.0, 0.7))
	state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var packer = hud._button("Paket auf den Desktop legen", func():
		var zip := pack()
		state.text = "Fertig: %s" % zip.get_file() if zip != "" else "Das Paket konnte nicht erstellt werden. Deine Daten liegen in %s" % OS.get_user_data_dir()
		if zip != "" and DisplayServer.get_name() != "headless":
			OS.shell_show_in_file_manager(zip), Vector2(270, 44))
	packer.name = "Packen"
	packer.disabled = reports().is_empty()
	row.add_child(packer)
	row.add_child(hud._button("Fertig", canvas.queue_free, Vector2(120, 44)))
	v.add_child(row)
	v.add_child(state)
	_text(hud, v, "Spielfassung " + build_id())

static func _text(hud, v: VBoxContainer, text: String) -> void:
	var l = hud._label(text, 14, Color(0.72, 0.8, 0.88))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(660, 0)
	v.add_child(l)

## Jede Antwort wird sofort gespeichert; es gibt nichts zu bestätigen.
static func _questions(hud, v: VBoxContainer, file: String, report: Dictionary) -> void:
	var answers: Dictionary = report.get("rueckmeldung", {})
	var change := func(key: String, value) -> void:
		# Bericht frisch lesen: die laufende Aufzeichnung kann ihn inzwischen ergänzt haben
		var current := read(file)
		if current.is_empty():
			return
		var given: Dictionary = current.get("rueckmeldung", {})
		given[key] = value
		current["rueckmeldung"] = given
		write(file, current)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for q in QUESTIONS:
		grid.add_child(hud._label(q[1], 15))
		var pick := OptionButton.new()
		pick.name = String(q[0])
		pick.custom_minimum_size = Vector2(220, 36)
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_item("Bitte wählen")
		for option in q[2]:
			pick.add_item(option)
		pick.select((q[2] as Array).find(answers.get(q[0], "")) + 1)
		pick.item_selected.connect(func(i: int): change.call(q[0], q[2][i - 1] if i > 0 else ""))
		grid.add_child(pick)
	v.add_child(hud._label("Was hat dich gestört, was hat dir gefallen?", 15))
	var note := TextEdit.new()
	note.name = "Notiz"
	note.custom_minimum_size = Vector2(0, 110)
	note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	note.text = String(answers.get("notiz", ""))
	note.text_changed.connect(func(): change.call("notiz", note.text))
	v.add_child(note)

static func describe(report: Dictionary) -> String:
	var game: Dictionary = report.get("partie", {})
	var parties: Array = game.get("parteien", []).map(func(p): return Defs.factions.get(p.get("fraktion", ""), {}).get("name", p.get("fraktion", "")))
	var me := int(game.get("spieler", 0))
	if me > 0 and me < parties.size():
		parties.push_front(parties.pop_at(me))
	var seconds := int(report.get("dauer", 0))
	return "%s, %s · %d:%02d · %s" % [game.get("art", ""), " gegen ".join(parties), seconds / 60, seconds % 60, report.get("ausgang", "")]
