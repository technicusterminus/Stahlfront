extends Node
## Musik: je Fraktion ein eigener Stil, das Stück folgt der Spiellage.
##   Menü          <fraktion>_menu (im Hauptmenü die gerade gewählte Fraktion)
##   Kampagne      campaign (Kampagnen- und Tutorialliste)
##   Besprechung   <fraktion>_brief (Einsatzbesprechung und Intro einer Mission)
##   Aufbau        <fraktion>_build, ruhig
##   Gefecht       <fraktion>_combat, sobald in Sichtweite gekämpft wird; nach COOLDOWN Sekunden Ruhe zurück zum Aufbau
##   Sieg, Niederlage   <fraktion>_victory, <fraktion>_defeat (einmalig, ohne Schleife)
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
var _scan_t := 0.0
var _last_scan_time := 0.0   # Spielzeit der letzten Prüfung (Treffer seither zählen)
var _combat_since := -100.0
var _last_fight := -100.0
var _result := ""            # "victory" / "defeat", sobald ein Gefecht entschieden ist
var _clock := 0.0            # Echtzeit seit Start (läuft auch in der Pause)
var _radio_gain_db := 0.0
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
	for ext in ["ogg", "wav"]:
		var path: String = DIR + name + "." + ext
		if ResourceLoader.exists(path):
			s = load(path)
			break
	if s is AudioStreamOggVorbis:
		s.loop = not (name.ends_with("_victory") or name.ends_with("_defeat"))
	elif s is AudioStreamWAV and not (name.ends_with("_victory") or name.ends_with("_defeat")):
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(round(s.get_length() * s.mix_rate))
	_cache[name] = s
	return s

static func track_names() -> Array:
	var out: Array = ["campaign"]
	for f in ["west", "red", "shadow"]:
		for k in ["menu", "build", "combat", "brief", "victory", "defeat"]:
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
		p.volume_db = linear_to_db(maxf(sin(d["g"] * PI * 0.5), 0.00001)) + _radio_gain_db
		if d["g"] <= 0.0 and d["to"] <= 0.0:
			p.stop()
			d["name"] = ""

# ---------------------------------------------------------------- Spiellage

func _process(delta: float) -> void:
	_clock += delta
	var st := _detect_state(delta)
	if st != state:
		var prev := state
		state = st
		if _log:
			print("MUSIK %6.1f s  Zustand %s -> %s" % [_clock, STATE_NAMES.get(prev, prev), STATE_NAMES.get(st, st)])
	_play(_track_for(state, faction))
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
## Gegner entfernen, Rückkehr zum Aufbau nach der Abklingzeit. Jeder Schritt erscheint in der Konsole.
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
				_finish_test("")
			elif _test["t"] > COOLDOWN + MIN_COMBAT + 20.0:
				_finish_test("keine Rückkehr zum Aufbau")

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
		and bool(_test.get("combat_ok", false)) and bool(_test.get("calm_ok", false))
	var audible: bool = float(_test["peak"]) > -60.0
	print("MUSIK Pegel Musik-Bus höchstens %.1f dB (%s)" % [_test["peak"], "hörbar" if audible else "kein Pegel messbar, Audiotreiber ohne Ausgabe?"])
	print("MUSIK Wechsel: %s" % " -> ".join(_test["switches"]))
	print("MUSIKTEST %s%s" % ["bestanden" if ok else "fehlgeschlagen", "" if err == "" else ": " + err])
	_test = {}
	for d in _decks:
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
