extends Node
## Musik: je Fraktion ein eigener Stil, das Stück folgt der Spiellage.
##   Menü          <fraktion>_menu (im Hauptmenü die gerade gewählte Fraktion)
##   Kampagne      campaign (Kampagnen- und Tutorialliste)
##   Besprechung   <fraktion>_brief (Einsatzbesprechung und Intro einer Mission)
##   Aufbau        <fraktion>_build, ruhig
##   Gefecht       <fraktion>_combat, sobald in Sichtweite gekämpft wird; nach COOLDOWN Sekunden Ruhe zurück zum Aufbau
##   Sieg, Niederlage   <fraktion>_victory, <fraktion>_defeat (einmalig, ohne Schleife)
## Ereignisse legen sich als kurzes Stück über die laufende Musik; sie tritt solange zurück und läuft stumm weiter:
##   Superwaffe    <fraktion>_super im Stil der Fraktion, der die Waffe gehört; der Höhepunkt fällt auf den Einschlag
##   Wendepunkt    <fraktion>_threat (Gefahr), _hope (Rettung), _turn (neuer Akt, Entdeckung), aus den Einblendungen der Mission
## Stücke: res://audio/music/<name>.ogg aus tools/audio/make_music.py. Aufbau und Gefecht einer Fraktion sind gleich lang
## und im gleichen Takt; der Wechsel überblendet deshalb an derselben Taktstelle. Alles läuft über den Bus „Musik“,
## dessen Lautstärke die Optionen einstellen (gespeichert in user://settings.cfg). F8 (Ton aus) schaltet auch die Musik ab.
## Test: --musictest (mit --autostart) prüft alle Stücke, löst ein Gefecht aus und meldet jeden Wechsel in der Konsole.

const DIR := "res://audio/music/"
const BUS := "Musik"
const SETTINGS := "user://settings.cfg"
const FADE := 2.5            # Sekunden für eine Überblendung
const FADE_STINGER := 0.8    # Sieg und Niederlage setzen schneller ein
const COOLDOWN := 20.0       # so lange nach dem letzten Treffer bleibt die Gefechtsmusik
const MIN_COMBAT := 14.0     # Gefechtsmusik läuft mindestens so lange
const RADIO_DUCK_DB := -7.0
const DUCK_IN := 0.3         # so schnell tritt die laufende Musik für ein Ereignis zurück ...
const DUCK_OUT := 3.0        # ... und so lange braucht sie, um unter dem Ausklang zurückzukommen
const TURN_GAP := 30.0       # Mindestabstand zweier Wendepunkte; eine Superwaffe erklingt immer
const SUPER_GAP := 6.0       # feuern zwei Superwaffen fast gleichzeitig, bleibt die erste hörbar
const LOOPS := ["menu", "build", "combat", "brief"]
const EVENTS := ["super", "threat", "hope", "turn"]
const EVENT_NAMES := {"super": "Superwaffe", "threat": "Gefahr", "hope": "Rettung", "turn": "Wendung"}
const SCAN := 0.5            # Abstand der Gefechtsprüfung
const STATE_NAMES := {"": "Stille", "menu": "Menü", "campaign": "Kampagne", "briefing": "Einsatzbesprechung",
	"build": "Aufbau", "combat": "Gefecht", "victory": "Sieg", "defeat": "Niederlage"}

var music_volume := 0.7      # 0..1, Regler „Musik“
var master_volume := 1.0     # 0..1, Regler „Gesamtlautstärke“
var state := ""
var track := ""
var faction := "west"
var _decks: Array = []       # je Deck: {"p": AudioStreamPlayer, "g": aktuelle Lautstärke 0..1, "to": Ziel, "rate": Änderung je Sekunde, "name": Stück}
var _cache := {}
var _ahead: Array = []       # Stücke, die nebenher geladen werden, das erste zuerst
var _scan_t := 0.0
var _last_scan_time := 0.0   # Spielzeit der letzten Prüfung (Treffer seither zählen)
var _combat_since := -100.0
var _last_fight := -100.0
var _result := ""            # "victory" / "defeat", sobald ein Gefecht entschieden ist
var _clock := 0.0            # Echtzeit seit Start (läuft auch in der Pause)
var _radio_gain_db := 0.0
var _event_decks: Array = [] # zwei Spieler für Ereignisse, damit eine zweite Superwaffe die erste weich ablöst
var _event := ""             # laufendes Ereignisstück, sonst leer
var _event_since := -100.0
var _turn_since := -100.0
var _duck := 1.0             # Anteil der laufenden Musik, 0 = stumm unter einem Ereignis
var _pending := ""           # in diesem Bild gemeldeter Wendepunkt
var _siren := false
var _test: Dictionary = {}
var _log := false            # --musiclog / --musictest: jeden Wechsel in der Konsole melden

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		_decks.append({"p": p, "g": 0.0, "to": 0.0, "rate": 1.0, "name": ""})
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_event_decks.append({"p": p, "g": 0.0, "to": 0.0})
	_load_settings()
	Game.match_ended.connect(func(won: bool): _result = "victory" if won else "defeat")
	var args := OS.get_cmdline_user_args()
	_log = args.has("--musiclog") or args.has("--musictest")
	if args.has("--optionsshot"):
		_options_shot()
	if args.has("--musictest"):
		_test = {"phase": "load", "t": 0.0, "peak": -200.0, "switches": []}
		_check_tracks()

# ---------------------------------------------------------------- Einstellungen

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volume()
	_save_settings()

func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	_apply_volume()
	_save_settings()

func _apply_volume() -> void:
	var i := AudioServer.get_bus_index(BUS)
	# Regler wirken hörrichtig: 50 % sind etwa -12 dB, 0 % ist stumm
	AudioServer.set_bus_volume_db(i, _slider_db(music_volume))
	AudioServer.set_bus_mute(i, music_volume <= 0.001)
	AudioServer.set_bus_volume_db(0, _slider_db(master_volume))
	AudioServer.set_bus_mute(0, master_volume <= 0.001)

func _slider_db(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001) * maxf(v, 0.0001))

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		music_volume = clampf(float(cf.get_value("ton", "musik", music_volume)), 0.0, 1.0)
		master_volume = clampf(float(cf.get_value("ton", "gesamt", master_volume)), 0.0, 1.0)
	_apply_volume()

func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("ton", "musik", music_volume)
	cf.set_value("ton", "gesamt", master_volume)
	cf.save(SETTINGS)

# ---------------------------------------------------------------- Stücke

func _stream(name: String):
	if _cache.has(name):
		return _cache[name]
	var s = null
	var path := _path(name)
	if path != "":
		var underway := ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]
		s = ResourceLoader.load_threaded_get(path) if underway else load(path)
	if s is AudioStreamOggVorbis:
		s.loop = _loops(name)
	elif s is AudioStreamWAV and _loops(name):
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(round(s.get_length() * s.mix_rate))
	_cache[name] = s
	return s

static func _path(name: String) -> String:
	for ext in ["ogg", "wav"]:
		var path: String = DIR + name + "." + ext
		if ResourceLoader.exists(path):
			return path
	return ""

## Was in dieser Partie noch erklingen kann. Ohne das lädt die Gefechtsmusik genau beim ersten Schuss.
func _plan_ahead() -> void:
	_ahead = ["combat", "threat", "hope", "turn", "victory", "defeat"].map(func(kind): return "%s_%s" % [faction, kind])
	for p in Game.players:
		if not "%s_super" % p["faction"] in _ahead:
			_ahead.append("%s_super" % p["faction"])

## Lädt die geplanten Stücke nacheinander nebenher.
func _load_ahead() -> void:
	if _ahead.is_empty():
		return
	var name: String = _ahead[0]
	var path := "" if _cache.has(name) else _path(name)
	if path == "":
		_ahead.pop_front()
		return
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pass
		ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED:
			_stream(_ahead.pop_front())
		_:
			if ResourceLoader.load_threaded_request(path) != OK:
				_ahead.pop_front()

static func _loops(name: String) -> bool:
	return name == "campaign" or name.get_slice("_", 1) in LOOPS

static func track_names() -> Array:
	var out: Array = ["campaign"]
	for f in ["west", "red", "shadow"]:
		for k in ["menu", "build", "combat", "brief", "victory", "defeat"] + EVENTS:
			out.append("%s_%s" % [f, k])
	return out

func _track_for(st: String, fac: String) -> String:
	match st:
		"", "silence":
			return ""
		"campaign":
			return "campaign"
		"briefing":
			return fac + "_brief"
	return "%s_%s" % [fac, st]

## Überblendet auf ein Stück; Aufbau und Gefecht derselben Fraktion wechseln an derselben Taktstelle.
func _play(name: String) -> void:
	if name == track:
		return
	var old := track
	track = name
	var stinger := name.ends_with("_victory") or name.ends_with("_defeat")
	var fade := FADE_STINGER if stinger else FADE
	var cur = _deck_named(old)
	var pos := 0.0
	var synced := false
	if cur != null and name != "" and old.get_slice("_", 0) == name.get_slice("_", 0) \
			and (old.ends_with("_build") or old.ends_with("_combat")) and (name.ends_with("_build") or name.ends_with("_combat")):
		pos = cur["p"].get_playback_position()
		synced = true
	for d in _decks:
		d["to"] = 0.0
		d["rate"] = 1.0 / (fade * (0.6 if stinger else 1.0))
	if name == "":
		_log_switch(old, name, false, 0.0)
		return
	var st = _stream(name)
	if st == null:
		_log_switch(old, name + " (fehlt)", false, 0.0)
		return
	var deck = _deck_named(name)
	if deck == null:
		deck = _free_deck()
		deck["name"] = name
		deck["g"] = 0.0
		var p: AudioStreamPlayer = deck["p"]
		p.stream = st
		p.volume_db = -80.0
		p.play(fmod(pos, st.get_length()) if synced else 0.0)
	deck["to"] = 1.0
	deck["rate"] = 1.0 / fade
	_log_switch(old, name, synced, pos)

func _deck_named(name: String):
	if name == "":
		return null
	for d in _decks:
		if d["name"] == name and d["p"].playing:
			return d
	return null

func _free_deck() -> Dictionary:
	var best = _decks[0]
	for d in _decks:
		if not d["p"].playing:
			return d
		if d["g"] < best["g"]:
			best = d
	return best

func _fade(delta: float) -> void:
	var target_db := RADIO_DUCK_DB if Audio.radio_playing() else 0.0
	var rate := 35.0 if target_db < _radio_gain_db else 8.0
	_radio_gain_db = move_toward(_radio_gain_db, target_db, delta * rate)
	for d in _decks:
		var p: AudioStreamPlayer = d["p"]
		if not p.playing:
			d["g"] = 0.0
			d["name"] = ""
			continue
		d["g"] = move_toward(d["g"], d["to"], delta * d["rate"])
		# Überblendung mit gleicher Leistung: sin/cos-Verlauf statt linear
		p.volume_db = linear_to_db(maxf(sin(d["g"] * PI * 0.5), 0.00001)) + _radio_gain_db + linear_to_db(maxf(_duck, 0.00001))
		if d["g"] <= 0.0 and d["to"] <= 0.0:
			p.stop()
			d["name"] = ""

# ---------------------------------------------------------------- Ereignisse

## Eine Superwaffe wurde abgefeuert: das Stück der Fraktion, der sie gehört.
func superweapon(fac: String) -> void:
	if _event.ends_with("_super") and _clock - _event_since < SUPER_GAP:
		return
	_start_event(fac, "super")

## Einblendung einer Mission. Farbe und Sirene sagen, welche Art Wendepunkt sie ist.
func mission_banner(text: String, col: Color) -> void:
	var kind := banner_kind(text, col)
	if kind != "":
		_pending = kind

## Eine Sirene im selben Bild macht aus jedem Wendepunkt eine Gefahr.
func mission_siren() -> void:
	_siren = true

## "threat" (rot), "hope" (grün, Morgenlicht), "turn" (blau, bernstein, neuer Akt) oder "" (nur ein Hinweis).
static func banner_kind(text: String, col: Color) -> String:
	if (col.g > col.r + 0.05 and col.g > col.b) or (col.r >= 0.95 and col.g >= 0.88 and col.b >= 0.5):
		return "hope"
	if col.b > col.r + 0.05:
		return "turn"
	if col.r >= 0.95 and col.g <= 0.66:
		return "threat"
	if text.begins_with("AKT 1"):      # der Anfang gehört der Aufbaumusik
		return ""
	return "turn" if col.g <= 0.82 or text.begins_with("AKT ") else ""

func _flush_banner() -> void:
	var kind := "threat" if _siren and _pending != "" else _pending
	_pending = ""
	_siren = false
	if kind == "" or _event != "" or _clock - _turn_since < TURN_GAP:
		return
	_turn_since = _clock
	_start_event(faction, kind)

func _start_event(fac: String, kind: String) -> void:
	if not Audio.enabled or not state in ["build", "combat"]:
		return
	var name := "%s_%s" % [fac, kind]
	var st = _stream(name)
	if st == null:
		return
	_event_decks.reverse()             # der andere Spieler übernimmt, der bisherige blendet aus
	_event_decks[1]["to"] = 0.0
	var d: Dictionary = _event_decks[0]
	d["g"] = 1.0
	d["to"] = 1.0
	d["p"].stream = st
	d["p"].volume_db = _radio_gain_db
	d["p"].play()
	_event = name
	_event_since = _clock
	if _log:
		print("MUSIK %6.1f s  Ereignis %s: Stück %s (%.1f s), %s tritt zurück" % [_clock, EVENT_NAMES[kind], name, st.get_length(), track])

func _run_events(delta: float) -> void:
	if _pending != "" or _siren:
		_flush_banner()
	if _event != "" and not state in ["build", "combat"]:
		_event_decks[0]["to"] = 0.0    # Sieg, Niederlage, Menü oder Ton aus gehen vor
		_event = ""
	var back := true
	for d in _event_decks:
		var p: AudioStreamPlayer = d["p"]
		if not p.playing:
			continue
		d["g"] = move_toward(d["g"], d["to"], delta / 0.5)
		p.volume_db = linear_to_db(maxf(d["g"], 0.00001)) + _radio_gain_db
		if d["g"] <= 0.0:
			p.stop()
		elif d["to"] > 0.0 and p.get_playback_position() < p.stream.get_length() - DUCK_OUT:
			back = false
	if _event != "" and not _event_decks[0]["p"].playing:
		if _log:
			print("MUSIK %6.1f s  Ereignis zu Ende, %s läuft weiter" % [_clock, track])
		_event = ""
	if state in ["build", "combat"]:
		_duck = move_toward(_duck, 1.0 if back else 0.0, delta / (DUCK_OUT if back else DUCK_IN))
	else:
		_duck = move_toward(_duck, 1.0, delta / 0.5)

# ---------------------------------------------------------------- Spiellage

func _process(delta: float) -> void:
	_clock += delta
	var st := _detect_state(delta)
	if st != state:
		var prev := state
		state = st
		if st == "build":
			_plan_ahead()
		if _log:
			print("MUSIK %6.1f s  Zustand %s -> %s" % [_clock, STATE_NAMES.get(prev, prev), STATE_NAMES.get(st, st)])
	_play(_track_for(state, faction))
	_load_ahead()
	_run_events(delta)
	_fade(delta)
	if _test.size() > 0:
		_run_test(delta)

func _player_faction() -> String:
	if Game.players.size() > Game.human:
		return String(Game.players[Game.human].get("faction", "west"))
	return "west"

func _detect_state(delta: float) -> String:
	if not Audio.enabled:
		return ""
	var hud = Game.hud
	if hud == null or not is_instance_valid(hud):
		return state
	var m = Game.mission
	var has_mission: bool = m != null and is_instance_valid(m)
	if not Game.running and not has_mission and not Game.game_over:
		if hud.menu_layer != null and is_instance_valid(hud.menu_layer):
			_result = ""
			_combat_since = -100.0
			_last_fight = -100.0
			_last_scan_time = 0.0
			for c in hud.root.get_children():
				if c.has_meta("music") and c.visible:
					return String(c.get_meta("music"))
			faction = String(hud._cfg.get("faction", "west"))
			return "menu"
		return state
	faction = _player_faction()
	if has_mission:
		if m.finished:
			return "victory" if m.result_won else "defeat"
		if not m.started:
			return "briefing"
	if Game.game_over:
		return _result if _result != "" else state
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = SCAN
		_scan_combat()
	if state == "combat":
		if _clock - _last_fight > COOLDOWN and _clock - _combat_since > MIN_COMBAT:
			return "build"
		return "combat"
	if _clock - _last_fight < SCAN * 1.5:
		return "combat"
	return "build"

## Zählt Treffer seit der letzten Prüfung an Einheiten und Gebäuden, die der Spieler sieht.
## Ein Treffer an einem eigenen Objekt oder zwei sichtbare Treffer lösen die Gefechtsmusik aus.
func _scan_combat() -> void:
	var since := _last_scan_time
	_last_scan_time = Game.time
	var hits := 0
	var own := false
	for list in [Game.units, Game.buildings]:
		for o in list:
			if not is_instance_valid(o) or float(o.last_hit_t) <= since:
				continue
			if not Game.spectator and not Game.is_visible_cell(o.global_position):
				continue
			hits += 1
			if o.owner_id == Game.human and not Game.spectator:
				own = true
	if hits >= 2 or own:
		combat_alert()
		if _test.size() > 0:
			_test["hits"] = int(_test.get("hits", 0)) + hits

## Öffentliche Angriffswarnungen erreichen den Spieler schon vor dem ersten Treffer.
func combat_alert() -> void:
	_last_fight = _clock
	if state != "combat":
		_combat_since = _clock

func _log_switch(old: String, name: String, synced: bool, pos: float) -> void:
	if not _log:
		return
	var stinger := name.ends_with("_victory") or name.ends_with("_defeat")
	var how := "an Taktstelle %.1f s übernommen" % pos if synced else "Überblendung %.1f s" % (FADE_STINGER if stinger else FADE)
	print("MUSIK %6.1f s  Stück %s -> %s  (%s)" % [_clock, old if old != "" else "-", name if name != "" else "-", how])
	if _test.size() > 0:
		_test["switches"].append(name)

# ---------------------------------------------------------------- Testschalter --musictest

func _check_tracks() -> void:
	var ok := 0
	var names := track_names()
	for n in names:
		var s = _stream(n)
		if s == null:
			print("MUSIK fehlt: %s" % n)
		else:
			ok += 1
			print("MUSIK Stück %-16s %5.1f s%s" % [n, s.get_length(), "  Schleife" if (s is AudioStreamOggVorbis and s.loop) else ""])
	print("MUSIK %d von %d Stücken geladen, Bus „%s“ = %d, Lautstärke Musik %d %%" % [ok, names.size(), BUS, AudioServer.get_bus_index(BUS), int(music_volume * 100)])
	_test["loaded"] = ok == names.size()

func _bus_peak() -> float:
	var i := AudioServer.get_bus_index(BUS)
	return maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0))

## Ablauf: Aufbau abwarten, Gegner neben der eigenen Basis absetzen, Gefecht erkennen,
## Gegner entfernen, Rückkehr zum Aufbau nach der Abklingzeit, danach Superwaffe und die drei Wendepunkte. Jeder Schritt erscheint in der Konsole.
func _run_test(delta: float) -> void:
	_test["t"] += delta
	if state in ["build", "combat"]:
		_test["peak"] = maxf(_test["peak"], _bus_peak())
	match _test["phase"]:
		"load":
			if Game.running:
				_test["phase"] = "build"
				_test["t"] = 0.0
		"build":
			if _test["t"] > 8.0:
				print("MUSIK Prüfung Aufbau: Zustand %s, Stück %s, Pegel Musik-Bus %.1f dB" % [STATE_NAMES.get(state, state), track, _test["peak"]])
				_test["build_ok"] = state == "build" and track.ends_with("_build")
				_spawn_raid()
				_test["phase"] = "raid"
				_test["t"] = 0.0
		"raid":
			if state == "combat":
				print("MUSIK Prüfung Gefecht: nach %.1f s erkannt, %d sichtbare Treffer, Stück %s" % [_test["t"], int(_test.get("hits", 0)), track])
				_test["combat_ok"] = track.ends_with("_combat")
				_test["phase"] = "fight"
				_test["t"] = 0.0
			elif _test["t"] > 60.0:
				_finish_test("kein Gefecht erkannt")
		"fight":
			if _test["t"] > 6.0:
				for u in _test.get("raiders", []):
					if is_instance_valid(u) and u.alive:
						u.die(-1, null)
				print("MUSIK Angreifer entfernt, warte auf die Abklingzeit (%d s)" % int(COOLDOWN))
				_test["phase"] = "calm"
				_test["t"] = 0.0
		"calm":
			if state == "build":
				print("MUSIK Prüfung Rückkehr: nach %.1f s wieder Aufbau, Stück %s" % [_test["t"], track])
				_test["calm_ok"] = track.ends_with("_build")
				_test["todo"] = ["super", "threat", "hope", "turn"]
				_test["events_ok"] = true
				_next_event()
			elif _test["t"] > COOLDOWN + MIN_COMBAT + 20.0:
				_finish_test("keine Rückkehr zum Aufbau")
		"event":
			_test["peak_ev"] = maxf(_test["peak_ev"], _bus_peak())
			_test["duck"] = minf(_test["duck"], _duck)
			if _event == "" and _duck >= 1.0:
				var ok: bool = _test["seen"] and _test["duck"] <= 0.0 and _test["peak_ev"] > -30.0
				print("MUSIK Prüfung %s: %s, Pegel %.1f dB, Grundmusik auf %d %%, nach %.1f s wieder voll" % [EVENT_NAMES[_test["kind"]],
					"gespielt" if _test["seen"] else "nicht gespielt", _test["peak_ev"], int(_test["duck"] * 100), _test["t"]])
				_test["events_ok"] = _test["events_ok"] and ok
				_next_event()
			elif _event != "":
				_test["seen"] = _event.ends_with("_" + String(_test["kind"]))
			elif _test["t"] > 30.0:
				_finish_test("Ereignis endet nicht")

## Löst das nächste Ereignis so aus, wie das Spiel es tut: Superwaffe über ihren Feuerbefehl, Wendepunkte über eine Einblendung.
func _next_event() -> void:
	if _test["todo"].is_empty():
		_finish_test("")
		return
	var kind: String = _test["todo"].pop_front()
	_test.merge({"phase": "event", "t": 0.0, "kind": kind, "seen": false, "peak_ev": -200.0, "duck": 1.0}, true)
	_turn_since = -100.0
	match kind:
		"super":
			var me: int = Game.human
			var home: Vector3 = Game.players[me]["start"]
			var b = Game.spawn_building(_player_faction() + "_super", me, Game.nearest_free(Game.world_to_cell(home + Vector3(26, 0, 0))), true)
			b.super_ready = true
			Game.powers.fire_super(b, home + Vector3(70, 0, 70))
		"threat":
			mission_banner("HINTERHALT!", Color(1.0, 0.45, 0.35))
		"hope":
			mission_banner("VERSTÄRKUNG", Color(0.6, 1.0, 0.7))
		"turn":
			mission_banner("AKT 2", Color(0.6, 0.85, 1.0))
	_run_events(0.0)
	_test["seen"] = _event.ends_with("_" + kind)

func _spawn_raid() -> void:
	var me: int = Game.human
	var foe := -1
	for p in Game.players:
		if p["id"] != me:
			foe = p["id"]
			break
	if foe < 0:
		return
	var ff := String(Game.players[foe]["faction"])
	var kind := ff + "_inf"
	if not Defs.units.has(kind):
		return
	var home: Vector3 = Game.players[me]["start"]
	var raiders: Array = []
	for i in 6:
		var off := Vector3(cos(i * 1.05) * 9.0, 0.0, sin(i * 1.05) * 9.0)
		var u = Game.spawn_unit(kind, foe, home + off)
		raiders.append(u)
	_test["raiders"] = raiders
	print("MUSIK %d Angreifer (%s) neben der eigenen Basis abgesetzt" % [raiders.size(), kind])

func _finish_test(err: String) -> void:
	var ok: bool = err == "" and bool(_test.get("loaded", false)) and bool(_test.get("build_ok", false)) \
		and bool(_test.get("combat_ok", false)) and bool(_test.get("calm_ok", false)) and bool(_test.get("events_ok", false))
	var audible: bool = float(_test["peak"]) > -60.0
	print("MUSIK Pegel Musik-Bus höchstens %.1f dB (%s)" % [_test["peak"], "hörbar" if audible else "kein Pegel messbar, Audiotreiber ohne Ausgabe?"])
	print("MUSIK Wechsel: %s" % " -> ".join(_test["switches"]))
	print("MUSIKTEST %s%s" % ["bestanden" if ok else "fehlgeschlagen", "" if err == "" else ": " + err])
	_test = {}
	for d in _decks + _event_decks:
		d["p"].stop()
		d["p"].stream = null
	_cache.clear()
	get_tree().quit(0 if ok else 1)

## Testschalter --optionsshot: öffnet im Hauptmenü die Optionen und speichert ein Bild nach shots/ui_options.png.
func _options_shot() -> void:
	await get_tree().create_timer(4.0, true, false, true).timeout
	if Game.hud == null or not is_instance_valid(Game.hud):
		return
	load("res://scripts/options_menu.gd").open(Game.hud)
	await get_tree().create_timer(1.0, true, false, true).timeout
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/ui_options.png"))
	print("MUSIK Optionen-Bild gespeichert: shots/ui_options.png")
