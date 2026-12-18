extends Node
## Ton: Einheitenstimmen (Auswahl, Marsch, Angriff, Bau, Nachschub) und Gebäudegeräusche.
## Stimmen liegen unter res://audio/voice/<fraktion>/<art>_<n>.wav, Geräusche unter res://audio/sfx/<name>.wav.
## Fehlende Dateien werden still übersprungen; mit Taste F8 lässt sich der Ton ein- und ausschalten.

var enabled := true
var voice_db := 0.0
var sfx_db := -3.0
var _pool: Array = []
var _cache := {}
var _index := {}
var _last_voice := -10.0
var _last_pick := {}
var _last_sfx := {}
var _line_player: AudioStreamPlayer
var _hero_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	_line_player = AudioStreamPlayer.new()
	# Nur der Missionsfunk soll die Lippen bewegen, auch bei gleichzeitigem Gefechtslärm.
	for channel in ["MissionRadio","HeroVoice"]:
		if AudioServer.get_bus_index(channel) >= 0:
			continue
		var index := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, channel)
		AudioServer.set_bus_send(index, "Master")
		var spectrum := AudioEffectSpectrumAnalyzer.new()
		spectrum.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_512
		AudioServer.add_bus_effect(index,spectrum)
	_line_player.bus = "MissionRadio"
	add_child(_line_player)
	_hero_player = AudioStreamPlayer.new()
	_hero_player.bus = "HeroVoice"
	add_child(_hero_player)
	var path = "res://audio/voice/index.json"
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_index = parsed

func _stream(path: String):
	if _cache.has(path):
		return _cache[path]
	var s = null
	if ResourceLoader.exists(path):
		s = load(path)
	_cache[path] = s
	return s

## Klang schon vor dem ersten Abspielen laden.
func prepare(name: String) -> void:
	_stream("res://audio/sfx/%s.wav" % name)

func _play(stream, db: float, pitch := 1.0) -> void:
	if stream == null or not enabled:
		return
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return

## Geräusch abspielen; gleiche Geräusche höchstens alle 0,12 s.
func sfx(name: String, db := 0.0, pitch := 1.0) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	if now - float(_last_sfx.get(name, -10.0)) < 0.12:
		return
	_last_sfx[name] = now
	_play(_stream("res://audio/sfx/%s.wav" % name), sfx_db + db, pitch)

## Klick auf ein eigenes Gebäude: Klang je Rolle, leicht verstimmt je Fraktion.
func building_click(b) -> void:
	if b == null or not is_instance_valid(b):
		return
	var role: String = b.def["role"]
	var fac: String = b.def["faction"]
	var pitch = {"west": 1.04, "red": 0.92, "shadow": 0.98}.get(fac, 1.0)
	var name = "building_" + role
	if _stream("res://audio/sfx/%s.wav" % name) == null:
		name = "ui_click"
	sfx(name, 0.0, pitch)

## Einheitenstimme: art = select | move | attack | build | harvest; Luft- und Seeeinheiten bekommen eigene Marschzeilen.
func voice(u, kind: String) -> void:
	if u == null or not is_instance_valid(u) or not enabled:
		return
	if bool(u.def.get("hero", false)):
		# Helden sprechen mit eigener Stimme (Zeilen in scripts/heroes.gd, vertont von make_lines.py)
		var hl: Dictionary = load("res://scripts/heroes.gd").lines().get(u.def["id"], {})
		var k2 := kind if hl.has(kind) else "select"
		if hl.has(k2):
			var pick: Array = hl[k2][randi() % hl[k2].size()]
			hero_line(String(pick[1]), u)
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - _last_voice < 1.1:
		return
	var fac: String = u.def["faction"]
	var k = kind
	if kind == "move":
		if u.flying:
			k = "air_move"
		elif u.naval:
			k = "naval_move"
	var count := int(_index.get(fac, {}).get(k, 0))
	if count <= 0:
		return
	var key = fac + k
	var i = randi() % count
	if count > 1 and i == int(_last_pick.get(key, -1)):
		i = (i + 1) % count
	_last_pick[key] = i
	_last_voice = now
	_play(_stream("res://audio/voice/%s/%s_%d.wav" % [fac, k, i]), voice_db)

## Heldenzeile (Datei nach dem Hash des Textes wie bei Funkzeilen), höchstens alle 1,1 s.
func hero_line(text: String, unit) -> void:
	var now = Time.get_ticks_msec() / 1000.0
	if not enabled or now - _last_voice < 1.1:
		return
	var stream = _stream("res://audio/lines/%s.wav" % text.md5_text().substr(0, 10))
	if stream == null or _hero_player.playing:
		return
	_last_voice = now
	_hero_player.stream = stream
	_hero_player.volume_db = voice_db + 1.0
	_hero_player.play()
	if unit.face_motion != null:
		unit.face_motion.speak(_hero_player,preload("res://scripts/radio_expression.gd").emotion(text))

func radio_actor(unit, mood: Vector3) -> void:
	if unit.face_motion != null:
		unit.face_motion.speak(_line_player,mood)

func articulation(player: AudioStreamPlayer) -> Vector2:
	var bus := AudioServer.get_bus_index(player.bus)
	if bus < 0:
		return Vector2.ZERO
	var level := _level(bus)
	var spec := AudioServer.get_bus_effect_instance(bus,0) as AudioEffectSpectrumAnalyzerInstance
	if spec == null or level < 0.02:
		return Vector2(level,0)
	# Tiefe Formanten begünstigen eine Rundung. Zischlaute öffnen den Kiefer kaum.
	var low := spec.get_magnitude_for_frequency_range(90,600).length()
	var mid := spec.get_magnitude_for_frequency_range(600,2300).length()
	var high := spec.get_magnitude_for_frequency_range(2300,7500).length()
	var voiced := (low+mid)/(low+mid+high+0.0001)
	var rounded := smoothstep(0.52,0.93,low/(low+mid+0.0001))
	return Vector2(level*(0.28+0.72*voiced)*(1.0-0.36*rounded),level*rounded)

## Gesprochene Funkzeile einer Mission (Datei nach dem Hash des Textes); liefert die Länge in Sekunden, 0 wenn keine Aufnahme existiert.
func line(text: String) -> float:
	if not enabled:
		return 0.0
	var st = _stream("res://audio/lines/%s.wav" % text.md5_text().substr(0, 10))
	if st == null:
		return 0.0
	_line_player.stream = st
	_line_player.volume_db = voice_db + 2.0
	_line_player.play()
	return st.get_length()

func stop_line() -> void:
	if _line_player != null:
		_line_player.stop()

func radio_playing() -> bool:
	return enabled and _line_player != null and _line_player.playing

func radio_level() -> float:
	if not radio_playing():
		return 0.0
	var bus := AudioServer.get_bus_index("MissionRadio")
	return _level(bus)

func _level(bus: int) -> float:
	if bus < 0:
		return 0.0
	var peak := maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0),
			AudioServer.get_bus_peak_volume_right_db(bus, 0))
	return smoothstep(-40.0, -5.0, peak)

func toggle() -> void:
	enabled = not enabled
	Game.notify("Ton %s." % ("an" if enabled else "aus"), Color(0.7, 0.9, 1.0))

# ---------------------------------------------------------------- Fahrgeräusche
## Acht Klangquellen im Raum hängen sich an die nächsten Fahrzeuge vor der Kamera (Land, Wasser, Luft; Segler bleiben still).
## Je Antriebsart eine Schleife aus tools/audio/make_engines.py; das Tempo hebt Tonhöhe und Lautstärke,
## stehende Fahrzeuge laufen leise im Leerlauf. Große Fahrzeuge klingen tiefer.
const ENGINE_SLOTS := 8
const ENGINE_RANGE := 150.0
const ENGINE_BASE := {"tank": 0.0, "car": -2.0, "bike": -3.0, "boat": -3.0, "rotor": -1.0, "jet": -3.0, "prop": -2.0, "drone": -9.0}
var _eng: Array = []      # je Platz: {"p": AudioStreamPlayer3D, "u": Einheit oder null, "kind": String}
var _eng_t := 0.0

func _engine_kind(u) -> String:
	if u.flying:
		var mdl: String = u.def["model"]
		if mdl == "glider":
			return ""
		if mdl.contains("heli"):
			return "rotor"
		if mdl.contains("bomber"):
			return "jet" if u.def["faction"] == "west" else "prop"   # Aegis ist ein Tarnkappenjet, der Bär-Bomber fliegt mit Propellern
		if mdl.contains("drone"):
			return "drone"
		return "jet"
	if u.naval:
		return "boat"
	if bool(u.def.get("bike", false)):
		return "bike"
	return "tank" if u.def["armor"] == "heavy" else "car"

func _engine_stream(kind: String):
	var s = _stream("res://audio/sfx/engine_%s.wav" % kind)
	if s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(round(s.get_length() * s.mix_rate))
	return s

func _engine_setup() -> void:
	for i in ENGINE_SLOTS:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Master"
		p.unit_size = 16.0
		p.max_distance = ENGINE_RANGE + 40.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_db = 3.0
		p.panning_strength = 0.6
		add_child(p)
		_eng.append({"p": p, "u": null, "kind": ""})

func _engine_quiet() -> void:
	for s in _eng:
		if s["p"].playing:
			s["p"].stop()
		s["u"] = null

func _process(delta: float) -> void:
	if _eng.is_empty():
		_engine_setup()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not enabled or cam == null or not Game.running or get_tree().paused:
		_engine_quiet()
		return
	_eng_t -= delta
	if _eng_t <= 0.0:
		_eng_t = 0.3
		_engine_assign(cam.global_position)
		if OS.get_cmdline_user_args().has("--enginelog") and Engine.get_process_frames() % 4 == 0:
			# Testschalter: welche Fahrzeuge gerade klingen, mit Lautstärke und Tonhöhe
			for e in _eng:
				if e["u"] != null:
					print("ENGINE %s %s db %.1f Tonhoehe %.2f Tempo %.1f" % [e["kind"], e["u"].def["model"], e["p"].volume_db, e["p"].pitch_scale, e["u"].speed_now])
	for s in _eng:
		var u = s["u"]
		var p: AudioStreamPlayer3D = s["p"]
		if u == null or not is_instance_valid(u) or not u.alive:
			if p.playing:
				p.stop()
			s["u"] = null
			continue
		p.global_position = u.global_position + Vector3(0, 1.0, 0)
		var top: float = maxf(float(u.def["speed"]), 1.0)
		var m: float = clampf(float(u.speed_now) / top, 0.0, 1.0)
		if u.flying:
			m = maxf(m, 0.6)   # in der Luft läuft der Antrieb immer kräftig, auch im Schwebeflug
		var size_pitch: float = clampf(1.0 / sqrt(maxf(float(u.def["scale"]), 0.5)), 0.6, 1.2)
		var vary: float = 1.0 + float(u.get_instance_id() % 7) * 0.012
		var want_db: float = sfx_db + float(ENGINE_BASE.get(s["kind"], 0.0)) + lerpf(-13.0, 0.0, m)
		var want_pitch: float = lerpf(0.8, 1.28, m) * size_pitch * vary
		var k := minf(1.0, delta * 4.0)
		p.volume_db = lerpf(p.volume_db, want_db, k)
		p.pitch_scale = lerpf(p.pitch_scale, want_pitch, k)

## Die nächsten Fahrzeuge vor der Kamera bekommen eine Klangquelle; fahrende vor stehenden. Wer schon klingt, behält seinen Platz.
func _engine_assign(from: Vector3) -> void:
	var cand: Array = []
	for u in Game.units:
		if not is_instance_valid(u) or not u.alive or not u.is_vehicle or _engine_kind(u) == "":
			continue
		var d: float = from.distance_to(u.global_position)
		if d > ENGINE_RANGE:
			continue
		cand.append([d - (40.0 if float(u.speed_now) > 0.5 or u.flying else 0.0), u])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var chosen: Array = []
	for c in cand.slice(0, ENGINE_SLOTS):
		chosen.append(c[1])
	# Plätze freigeben, deren Fahrzeug nicht mehr dabei ist
	for s in _eng:
		if s["u"] != null and not chosen.has(s["u"]):
			s["p"].stop()
			s["u"] = null
	for u in chosen:
		var have := false
		for s in _eng:
			if s["u"] == u:
				have = true
				break
		if have:
			continue
		for s in _eng:
			if s["u"] == null:
				var kind := _engine_kind(u)
				var st = _engine_stream(kind)
				if st == null:
					break
				s["u"] = u
				s["kind"] = kind
				var p: AudioStreamPlayer3D = s["p"]
				p.stream = st
				p.volume_db = -40.0
				p.pitch_scale = 0.8
				p.global_position = u.global_position
				p.play(randf() * 1.9)
				break

# ---------------------------------------------------------------- Schüsse und Einschläge
## Einzelklänge im Raum (Waffen, Explosionen) aus tools/audio/make_weapons.py. Ein Vorrat von 16 Quellen;
## jeder Klang kommt höchstens alle paar Hundertstel (MG-Feuer verschwimmt sonst zu Rauschen), ferne Klänge entfallen.
const SHOT_RANGE := 170.0
const SHOT_DB := {"shot_bullet": -7.0, "shot_gatling": -10.0, "shot_flak": -5.0, "shot_shell": -1.0, "shot_rocket": -5.0,
	"shot_artillery": -2.0, "shot_laser": -6.0, "shot_flame": -7.0, "shot_toxin": -9.0, "shot_torpedo": -5.0,
	"hit_small": -3.0, "hit_big": 0.0}
const SHOT_GAP := {"shot_bullet": 0.045, "shot_gatling": 0.035, "hit_small": 0.06}
const WEAPON_SOUND := {"bullet": "shot_bullet", "gatling": "shot_gatling", "flak": "shot_flak", "shell": "shot_shell",
	"rocket": "shot_rocket", "artillery": "shot_artillery", "laser": "shot_laser", "flame": "shot_flame",
	"toxin": "shot_toxin", "torpedo": "shot_torpedo"}
var _pool3d: Array = []
var _last_at := {}

## Schussgeräusch einer Waffenart am Ort der Mündung.
func shot(weapon_type: String, pos: Vector3) -> void:
	if WEAPON_SOUND.has(weapon_type):
		at(WEAPON_SOUND[weapon_type], pos)

## Räumlicher Einzelklang; size > 1 macht ihn lauter und tiefer (Explosionen).
func at(name: String, pos: Vector3, size := 1.0) -> void:
	if not enabled or not Game.running:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(pos) > SHOT_RANGE:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_at.get(name, -10.0)) < float(SHOT_GAP.get(name, 0.07)):
		return
	var st = _stream("res://audio/sfx/%s.wav" % name)
	if st == null:
		return
	if _pool3d.is_empty():
		for i in 16:
			var q := AudioStreamPlayer3D.new()
			q.bus = "Master"
			q.unit_size = 14.0
			q.max_distance = SHOT_RANGE + 30.0
			q.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			q.max_db = 4.0
			q.panning_strength = 0.7
			add_child(q)
			_pool3d.append(q)
	for q in _pool3d:
		if not q.playing:
			_last_at[name] = now
			q.stream = st
			q.global_position = pos
			q.volume_db = sfx_db + float(SHOT_DB.get(name, -4.0)) + clampf(log(maxf(size, 0.3)) * 4.0, -6.0, 5.0)
			q.pitch_scale = randf_range(0.9, 1.1) / clampf(sqrt(maxf(size, 0.5)), 0.8, 1.5)
			q.play()
			if OS.get_cmdline_user_args().has("--enginelog"):
				print("SOUND %s db %.1f Abstand %.0f" % [name, q.volume_db, cam.global_position.distance_to(pos)])
			return
