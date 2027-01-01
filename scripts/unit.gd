extends Node3D
const Strongholds = preload("res://scripts/strongholds.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const UpgradeVisuals = preload("res://scripts/upgrade_visuals.gd")
## Bewegliche Einheit: Infanterie, Fahrzeug oder Hubschrauber.

const Models = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const Debris = preload("res://scripts/battle_debris.gd")
const Veg = preload("res://scripts/vegetation.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Transport = preload("res://scripts/transport.gd")

## Marke für C++ (native/tick.h): Jede Zuweisung an eine Variable mit dem Setter unten setzt sie. Solange sie false
## ist, gelten dort die gemerkten Werte. Wer Unit um einen Zustand erweitert, der den Takt ändert, hängt ihn hier an.
var tick_odd := true
var is_unit = true
var is_building = false
var is_depot = false
var def: Dictionary:
	set(v):
		def = v
		tick_odd = true
var character_id := ""
var owner_id = 0
var hp = 100.0
var max_hp = 100.0:
	set(v):
		max_hp = v
		tick_odd = true
var alive := true
var selected = false
const Heroes = preload("res://scripts/heroes.gd")
const Capture = preload("res://scripts/capture.gd")
var capture_target = null
var radius := 0.8
var index_position := Vector3.ZERO
var index_order := 0
var close_candidates = null
var _ground_sample := Vector3.INF
var _surface_normal := Vector3.ZERO
var ring_r := 0.8         # Halbmesser des Auswahlrings quer (umschließt bei Fahrzeugen den Rumpf)
var ring_rz := -1.0       # längs, nur bei Fahrzeugen (ovaler Ring)
var flying := false
var weapon = null:
	set(v):
		weapon = v
		tick_odd = true
var is_vehicle := true

var order = "idle"
var target = null
var dest = Vector3.ZERO
var path: Array = []
var waypoints: Array[Dictionary] = []
var march_speed := 0.0
var _formation_slot := Vector3.INF
var guard_pos = Vector3.ZERO
var heading := 0.0
var speed_now := 0.0
var want := Vector3.ZERO
var group_slot := -1
var group_goal := Vector3.ZERO
var group_speed := -1.0
var tilt_n = Vector3.UP

var cd := 0.0
var scan_t := 0.0
var repath_t := 0.0
var slot_tries := -1     # Spielerbefehl: so oft noch auf den Platz zurückkehren (-1 = feste Formation/kein loser Platz)
var path_wait := 0:   # Takte, bis ein Marschbefehl an eine große Gruppe den Weg dieser Einheit rechnet
	set(v):
		path_wait = v
		tick_odd = true
var burst_left := 0
var burst_t = 0.0
var burst_target = null
var burst_pos = Vector3.ZERO
var xp = 0.0
var ability_ready_t := 0.0   # Helden: ab wann die Fähigkeit wieder bereit ist
var ability_target = null
var ability_option := ""    # leer bei älteren Spielständen und beim Standardbefehl
var target_marks := {}      # Spieler der markierenden Mira -> Ablaufzeit
var ability_state := ""      # "", "approach" (läuft hin), "channel" (Asha redet)
var ability_t := 0.0
var rank = 0
var last_hit_t := -99.0
var suppress := 0.0      # Druck durch Beschuss (scripts/tactics.gd)
var cover_goal := Vector3.INF:
	set(v):
		cover_goal = v
		tick_odd = true
var cover_source := Vector3.ZERO
var cover_retry := 0.0
var cover_until := 0.0
var pinned := false      # niedergehalten: langsamer, längere Feuerpause
var last_position_mod := 1.0
var last_hit_type := ""   # Waffenart des letzten Treffers, nur für die Todesdarstellung
var last_position_hit := -99.0
var stuck_t = 0.0
var _progress_point := Vector3.INF
var _best_distance := INF
var _close_pass_until := -1.0
var horde = false
var _horde_t = 0.0
var _resume = false

var cargo = 0.0
var h_state = ""
const ShipsScript = preload("res://scripts/ships.gd")
var naval := false
var h_depot = null
var h_kind = "supply"
var cargo_kind = "supply"
var h_timer = 0.0
var h_home = null
var _home_t = 0.0
var build_target = null
var _weld_t = 0.0

var model: Dictionary
var face_motion: Node
var body: Node3D
var turret: Node3D
var ring: MeshInstance3D
var muzzle_local = Vector3.ZERO
var _anim_t := 0.0
var _foot_player: AnimationPlayer
var _dive_at := -99.0:
	set(v):
		_dive_at = v
		tick_odd = true
var _brace_at := -99.0:
	set(v):
		_brace_at = v
		tick_odd = true
var rescue = null:
	set(v):
		rescue = v
		tick_odd = true
var rescue_retry := -1.0
var shelter_until := -1.0:
	set(v):
		shelter_until = v
		tick_odd = true
var _foot_state := -1       # zuletzt gezeigte Haltung des Fernmodells
var _foot_speed := 0.0
var _foot_stride := 1.0     # Tempo, bei dem der gezeigte Gang natürlich abläuft
var _anim_frame := -1       # Bild, in dem die Figur zuletzt bewegt wurde
var _anim_rest := 0.0       # seither vergangene Simulationszeit
var _pose_heading := INF    # Blickrichtung der zuletzt gesetzten Lage
var _infantry_detail
var _has_shoot := false
var _fly_cur = 0.0

# Fraktionsbesonderheiten
var _dust_t = 0.0
var _exhaust_t = 0.0
var _parked_t = 9.0   # wie lange das Fahrzeug schon steht (für den Anfahrstoß aus dem Auspuff)
var _damage_stage := 0          # 0 heil, 1 raucht (unter 50 %), 2 brennt (unter 25 %)
var _track_side := 1
var armor_impacts
var _damage_fx: Array = []
var _flash_t = 0.0
var fixed_wing := false    # Flächenflieger: kann nicht schweben
var _bank = 0.0
var shield = 0.0          # Westbund: Energieschild
var max_shield = 0.0:
	set(v):
		max_shield = v
		tick_odd = true
var upgrades: Array = []   # angewandte Upgrades (scripts/upgrades.gd)
var speed_mult := 1.0
var regen := 0.0          # Selbstheilung aus Upgrades, Anteil je Sekunde
var stun_until := -1.0:   # Impulsschlag: bis dahin steht das Fahrzeug still und schießt nicht
	set(v):
		stun_until = v
		tick_odd = true
var frenzy_until := -1.0 # Sturmbefehl: bis dahin mehr Schaden
var _spark_t := 0.0
var _shown_upgrades := 0   # wie viele davon schon am Modell zu sehen sind
var garrison := -1:   # Haus, in dem die Einheit steckt (Game.strongholds), -1 = keines
	set(v):
		garrison = v
		tick_odd = true
var garrison_slot := 0
var enter_idx := -1
# Truppentransport (scripts/transport.gd)
var carrier = null:   # Transporter, in dem die Einheit gerade sitzt
	set(v):
		carrier = v
		tick_odd = true
var board_target = null      # Transporter, zu dem sie läuft
var passengers: Array = []   # nur beim Transporter
var unload_goal := Vector3.ZERO
var drop_t := 0.0
var drop_count := 0
var land_t := 0.0            # 0 = Reiseflug, LAND_TIME = steht am Boden
var land_until := -99.0
var shield_link := false
var field_aid := false
# Nur Anzeige und Haltung. Die nächste Behandlung prüft die Lage neu.
var treating_until := -1.0:
	set(v):
		treating_until = v
		tick_odd = true
var treated_until := -1.0
var support_until := -1.0
var screened_until := -1.0
var _shield_link_check := 0.0
var _shield_fx_t = 0.0
var stealthed = false     # Schattenfront: Tarnung
var _still_t := 0.0
var _last_fire_t := -99.0
var _last_animated_shot := -99.0
var _previous_visual_speed := 0.0
var _suspension_pitch := 0.0
var _suspension_velocity := 0.0
var _previous_visual_heading := 0.0
var _lean := 0.0              # Motorrad: Schräglage, Buggy: Wanken (rad)
var _steer_heading := 0.0     # Kurs im letzten Bild (Kurvenlage am Boden)
var _wheel_angle := 0.0
var _idle_turret_t := 0.0
var salvage = 0           # Schattenfront: Schrottbergung (0..3)
var aura = false          # Rote Allianz: Propaganda in Reichweite
var _aura_t := 0.0
var _hangar_t := 0.0
var _wings: Array = []   # vom Träger gestartete Drohnen
var _stealth_shown = false

func _notification(what: int) -> void:
	# Bei Versatz über die Reserve hinaus (z. B. beim Aussteigen) ab sofort
	# bis zum nächsten Simulationsschritt wieder auf dem groben Raster suchen.
	# Mitfahrende stehen nicht im Raster. Ohne diese Ausnahme verwirft jeder besetzte Transporter es in jedem Takt.
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and Game.close_valid and carrier == null:
		var p := position
		var drift := maxf(absf(p.x-index_position.x),absf(p.z-index_position.z))
		if drift > Game.CLOSE_PAD*0.7:
			Game._renew_close = true
		if drift > Game.CLOSE_PAD:
			Game.close_valid = false

func setup(d: Dictionary, pid: int, story_tag := "") -> void:
	set_notify_local_transform(true)
	def = d
	character_id = Heroes.character_for(d, story_tag)
	owner_id = pid
	max_hp = d["hp"]
	hp = max_hp
	flying = d["flying"]
	naval = d["naval"]
	weapon = d["weapon"]
	is_vehicle = d["armor"] != "inf"
	var col: Color = Game.players[pid]["color"]
	model = Models.build_unit("hero" if not character_id.is_empty() else d.model, col, d.faction)
	body = model["root"]
	_foot_player = model.get("anim")
	if _foot_player != null and _foot_player.has_meta("formation"):
		_infantry_detail = _foot_player.get_meta("formation")
	_has_shoot = _foot_player != null and _foot_player.has_animation(&"Shoot")
	body.scale = Vector3.ONE * float(d["scale"])
	add_child(body)
	if d.get("medic",false):
		preload("res://scripts/uniform_detail.gd").new().medical_pack(body,d.faction)
	if not character_id.is_empty():
		var motion := preload("res://scripts/face_motion.gd").new()
		if motion.bind(body,d.faction):
			face_motion = motion
			add_child(motion)
		else:
			motion.free()
	turret = model["turret"]
	muzzle_local = model["muzzle"]
	radius = (1.6 if is_vehicle else 0.55) * float(d["scale"])
	# Fahrzeuge: Abstand nach der echten Grundfläche des Modells, damit sie nicht ineinander stehen
	var foot: Vector2 = model.get("foot", Vector2.ZERO) * float(d["scale"])
	if float(d["radius"]) > 0.0:
		radius = float(d["radius"])
	if is_vehicle and not flying and not naval and foot.x > 0.0:
		radius = maxf(radius, (foot.x + foot.y) * 0.5 * 0.9)
	ring_r = radius * 0.92
	if is_vehicle and not flying and foot.x > 0.0:
		# oval eng um den Rumpf; ein langes Rohr ragt vorn ein Stück hinaus
		ring_r = foot.x * 1.05 + 0.2
		ring_rz = maxf(ring_r, foot.y * 0.78 + 0.2)
	if flying:
		radius = 2.0 if d["role"] != "combat" or weapon != null else 1.4
	fixed_wing = d["fixed_wing"]
	max_shield = d["shield"]
	if Game.faction_openings and d["id"] == "west_dunebuggy":
		max_shield = float(d["hp"]) * 0.5
	shield = max_shield
	Upgrades.apply_all(self)
	_make_ring()
	_anim_t = Game.rng.randf() * 10.0   # gemeinsamer Zufall: Wippen fließt in Mündungs- und Zielpunkt ein (Lockstep)

func _make_ring() -> void:
	var col := Game.selection_color(owner_id)
	if not character_id.is_empty():
		col = Color(1.0, 0.82, 0.3)
		ring_r *= 1.25
	ring = SelRing.make(ring_r, col, false, ring_rz)
	add_child(ring)
	if not character_id.is_empty():
		_hero_mark()

## Helden: goldene Raute über dem Kopf, damit man sie aus RTS-Höhe sofort findet.
func _hero_mark() -> void:
	var mk := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.7, 0.55, 0.12)
	mk.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.82, 0.3)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.25)
	mk.material_override = m
	mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mk.rotation.z = PI
	mk.position.y = float(model["height"]) * float(def["scale"]) + 0.6
	mk.name = "HeroMark"
	add_child(mk)
	var tw := mk.create_tween().set_loops()
	tw.tween_property(mk, "rotation:y", TAU, 2.6).from(0.0)

func place_at(p: Vector3) -> void:
	position = Vector3(p.x, Game.terrain.ground_y(p.x, p.z), p.z)
	guard_pos = position
	dest = position

func set_selected(v: bool) -> void:
	selected = v
	if ring:
		ring.visible = v and garrison < 0

func aim_point() -> Vector3:
	return position + Vector3(0, body.position.y + float(model["height"]) * 0.45 * float(def["scale"]), 0)

func muzzle_pos(second := false) -> Vector3:
	var n: Node3D = model.get("gun_cradle",turret) if turret != null else body
	if second and model.has("second_barrel"):
		return n.global_transform * Vector3(-muzzle_local.x,muzzle_local.y,muzzle_local.z)
	return n.global_transform * muzzle_local

## Geschützrückstoß: nur das Rohr (samt Mündungsbremse) fährt zurück und schiebt sich wieder vor.
func _recoil(second := false) -> void:
	if model.has("hull_motion"):
		model.hull_motion.kick(turret.rotation.y,model.field_drive.elevation)
	var br: Node3D = model.get("second_barrel" if second else "barrel")
	if br == null or not visible:
		return
	# Die zweite Granate des Koloss fällt in die Vorholbewegung des ersten Rohres.
	# Jeder Lauf besitzt deshalb seinen eigenen Ausgangspunkt und Rückstoß.
	if not br.has_meta("rest_pos"):
		br.set_meta("rest_pos",br.position)
	var rest: Vector3 = br.get_meta("rest_pos")
	var tween: Tween = br.get_meta("recoil",null) if br.has_meta("recoil") else null
	if tween != null and tween.is_valid():
		tween.kill()
	br.position = rest
	var depth = 0.38 * float(def["scale"])
	if def.model in Game.Squad.TANKS:
		depth = 0.025 if def.model=="laser_tank" else (0.055 if def.model=="flame_tank" else 0.25)
	elif weapon != null and weapon["type"] == "flak":
		depth = 0.1
	if not model.has("hull_motion"):
		_suspension_velocity += clampf(depth * 0.9, 0.08, 0.5)
	tween = br.create_tween()
	br.set_meta("recoil",tween)
	tween.tween_property(br, "position", rest + Vector3(0, 0, -depth), 0.05)
	tween.tween_property(br, "position", rest, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

## Aufleuchtende Schildblase bei Treffern (Westbund).
func _shield_flash() -> void:
	if Game.time < _flash_t or not visible:
		return
	_flash_t = Game.time + 0.18
	var s = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = max(radius * 1.35, 1.0)
	sm.height = sm.radius * 1.5
	sm.radial_segments = 20
	sm.rings = 10
	s.mesh = sm
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.35, 0.8, 1.0, 0.45)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = Vector3(0, body.position.y + float(model["height"]) * 0.4 * float(def["scale"]), 0)
	add_child(s)
	var tw = s.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(s.queue_free)

func dmg_mult() -> float:
	return (1.0 + 0.2 * rank + 0.15 * salvage) * (1.3 if Game.time < frenzy_until else 1.0)

## Ist die Einheit fuer einen Gegner an dieser Position sichtbar/angreifbar?
func detectable_from(p: Vector3) -> bool:
	return not stealthed or Game.flat_dist(position, p) < (10.0 if def["submerged"] else 7.0)

func marked_for(pid: int) -> bool:
	for source in target_marks:
		if Game.time < float(target_marks[source]) and Game.allied(pid, source):
			return true
	return false

## Kurzbeschreibung der aktiven Fraktionseffekte (fuer die Infoleiste).
func trait_text() -> String:
	var parts: Array = []
	if order == "attackmove" and not Game.Tactics.off:
		if _precision_unit():
			parts.append("Präzisionsangriff")
		elif _breakthrough_unit():
			parts.append("Durchbruchswelle")
		elif _raiding_unit():
			parts.append("Mobiler Hinterhalt")
	if _holding_post():
		if _post_shield():
			parts.append("Schildwache · 1 s früher laden")
		elif def.pair:
			parts.append("Frontwache · schneller erholen")
		elif _post_ambush():
			parts.append("Hinterhalt · Tarnung nach 1 s Stillstand")
	for up_id in upgrades:
		parts.append(Upgrades.LIST[up_id]["name"])
	if max_shield > 0.0:
		parts.append("Schild %d/%d" % [int(shield), int(max_shield)])
		if shield_link:
			parts.append("Schildnetz aktiv")
	elif Game.faction_openings and def["id"] == "west_drone":
		parts.append("Schildnetz für Bodenfahrzeuge · %d m" % int(Game.SHIELD_RELAY_RADIUS))
	if int(def["transport"]) > 0 and owner_id == Game.human:
		parts.append(Transport.cargo_text(self))
	if def["carrier"]:
		parts.append("Hangar %d/4" % _wings.size())
	if def["stealth"]:
		parts.append("getarnt" if stealthed else "Tarnung bei Stillstand")
	if def["salvage"]:
		parts.append("Schrottpanzerung %d/3" % salvage)
	if def["horde"] and horde:
		parts.append("Hordenbonus aktiv")
	if Game.time < frenzy_until:
		parts.append("Sturmbefehl: +30 %% Schaden, noch %d s" % ceili(frenzy_until - Game.time))
	if aura:
		parts.append("Propaganda: Heilung + Feuerrate")
	if field_aid:
		parts.append("Feldlazarett in Reichweite")
	if owner_id == Game.human and def["id"] == "red_harv" and order == "harvest" and is_instance_valid(h_depot):
		var guards := _loading_guards()
		parts.append("Verladeposten %d/2%s" % [guards, " · halbe Ladezeit verfügbar" if guards == 2 else ""])
	if owner_id == Game.human and order == "harvest" and Game.faction_openings and is_instance_valid(h_depot) and h_depot.kind == "supply":
		if def.id == "west_harv" and shield_link:
			parts.append("Relaisverladung · 1,8 s")
		elif def.id == "shadow_harv" and _emergency_loading():
			parts.append("Eilverladung · 1,5 s")
	return " · ".join(parts)

func role() -> String:
	return def["role"]

# ---------------------------------------------------------------- Befehle

func cmd_move(p: Vector3, attack := false) -> void:
	waypoints.clear()
	_start_leg(p, attack, 0.0)

const SLOT_TRIES := 3

func march_to(p: Vector3, attack: bool, append: bool, pace: float, wait := 0) -> void:
	if append and order in ["move", "attackmove"]:
		waypoints.append({"goal": p, "attack": attack, "pace": pace})
		return
	waypoints.clear()
	_start_leg(p, attack, pace, wait)
	if pace <= 0.0:
		slot_tries = SLOT_TRIES
		if not path.is_empty():
			_formation_slot = path.back()

func _start_leg(p: Vector3, attack: bool, pace: float, wait := 0) -> void:
	shelter_until = -1.0
	if rescue!=null:
		rescue.release()
	cover_goal = Vector3.INF
	slot_tries = -1
	_leave_house()
	march_speed = pace
	_resume = false
	order = "attackmove" if attack and weapon != null else "move"
	if order == "attackmove":
		scan_t = 0.0
	dest = p
	guard_pos = p
	target = null
	build_target = null
	stuck_t = 0.0
	if wait > 0 and not flying:
		path.clear()
		path_wait = wait
		repath_t = wait / 60.0 + 0.5
		_formation_slot = Vector3.INF
		return
	_set_path(p)
	_formation_slot = path.back() if pace > 0.0 and not path.is_empty() else Vector3.INF

func _finish_leg() -> void:
	if waypoints.is_empty():
		order = "idle"
		guard_pos = _formation_slot if _formation_slot.is_finite() else position
		march_speed = 0.0
		return
	var next: Dictionary = waypoints.pop_front()
	_start_leg(next.goal, next.attack, next.pace)

func _holding_post() -> bool:
	if order != "guard" or speed_now > 0.3 or Game.Tactics.off:
		return false
	return Game.flat_dist(position,guard_pos) <= 3.0

func _post_shield() -> bool:
	return def.faction == "west" and max_shield > 0.0 and not flying and not naval

func _post_ambush() -> bool:
	return def.faction == "shadow" and def.stealth and not def.submerged

func cmd_guard(p: Vector3) -> void:
	cmd_move(p)
	if weapon != null:
		order = "guard"
		scan_t = 0.0
		guard_pos = path.back() if not path.is_empty() else position

## In ein Haus gehen; die Einheit läuft hin und tritt ein, sobald sie davorsteht.
func cmd_garrison(idx: int) -> void:
	if not Strongholds.can_enter(self) or garrison == idx or Strongholds.why_not(idx, owner_id) != "":
		return
	cmd_move(Game.strongholds[idx]["pos"])
	order = "enter"
	enter_idx = idx

func can_raze() -> bool:
	return weapon != null and weapon["ground"] and weapon["type"] != "torpedo"

## Ein Haus beschießen, bis es einstürzt.
func cmd_raze(idx: int) -> void:
	if not can_raze() or not Strongholds.standing(idx) or garrison == idx:
		return
	cmd_move(Game.strongholds[idx]["pos"])
	ability_state = ""
	board_target = null
	order = "raze"
	enter_idx = idx

## Zu einem gegnerischen Gebäude laufen und es einnehmen.
func cmd_capture(b) -> void:
	if not Capture.is_trooper(self) or Capture.why_not(b, owner_id) != "":
		return
	cmd_move(b.position)
	ability_state = ""
	board_target = null
	order = "capture"
	capture_target = b

func _do_capture(delta: float) -> void:
	var b = capture_target
	if Capture.why_not(b, owner_id) != "":
		capture_target = null
		cmd_stop()
		return
	if Game.flat_dist(position, b.position) - b.radius > Capture.REACH:
		if path.is_empty() or repath_t <= 0.0:
			repath_t = 2.5
			_set_path(b.position)
		_follow(delta)
		return
	path.clear()
	_aim(b.position, delta)
	b.capture_by(owner_id)

func _do_raze(delta: float) -> void:
	if not Strongholds.standing(enter_idx):
		cmd_stop()
		return
	var p: Vector3 = Game.strongholds[enter_idx]["pos"]
	var d := Game.flat_dist(position, p)
	if fixed_wing:
		# fliegt an, wirft im Überflug und kehrt um
		if path.is_empty() or (d > 40.0 and repath_t <= 0.0):
			repath_t = 2.0
			path.assign([p])
		var off := absf(wrapf(heading - atan2(p.x - position.x, p.z - position.z), -PI, PI))
		if cd <= 0.0 and burst_left == 0 and d <= float(weapon["range"]) + 1.0 and off < (0.7 if weapon["type"] == "bomb" else 0.32):
			_fire_at(p)
		return
	d = Strongholds.wall_dist(enter_idx, position)
	if d > float(weapon["range"]):
		if repath_t <= 0.0 or path.is_empty():
			repath_t = 1.0
			_set_path(p)
		_follow(delta)
		return
	path.clear()
	if weapon["type"] == "demolition":
		_detonate()
	elif _aim(p, delta) and cd <= 0.0 and burst_left == 0 and d >= float(weapon["min_range"]) - 1.0:
		_fire_at(p)

func _do_enter(delta: float) -> void:
	if Strongholds.why_not(enter_idx, owner_id) != "":
		cmd_stop()
		return
	if Game.flat_dist(position, Game.strongholds[enter_idx]["pos"]) <= Strongholds.reach(enter_idx):
		var k: int = Strongholds.free_slot(enter_idx)
		garrison = enter_idx
		garrison_slot = k
		position = Strongholds.slot(garrison, k)
		order = "garrison"
		path.clear()
		target = null
		speed_now = 0.0
		guard_pos = position
		body.visible = false
		set_selected(selected)
	elif _follow(delta):
		cmd_stop()

## Zum Transporter laufen und einsteigen, sobald er danebensteht.
func cmd_board(t) -> void:
	if not Transport.can_ride(self) or Transport.why_not(t, owner_id) != "":
		return
	cmd_move(t.position)
	ability_state = ""
	order = "board"
	board_target = t

func _do_board(delta: float) -> void:
	var t = board_target
	if Transport.why_not(t, owner_id) != "":
		board_target = null
		cmd_stop()
		return
	var gap: float = Game.flat_dist(position, t.position)
	if t.flying and gap < 14.0:
		t.land_until = Game.time + 0.3   # Heli bleibt unten, solange jemand angelaufen kommt
	if gap <= Transport.reach(t):
		if not t.flying or t.land_t >= Transport.LAND_TIME:
			Transport.board(self, t)
		return
	if repath_t <= 0.0 and (path.is_empty() or Game.flat_dist(dest, t.position) > 2.0):
		repath_t = 1.0
		dest = t.position
		_set_path(dest)
	_follow(delta)

## Zum Ziel fahren und dort alle absetzen.
func cmd_unload(p: Vector3) -> void:
	if int(def["transport"]) <= 0 or passengers.is_empty():
		return
	if Game.flat_dist(p, position) < 1.0:
		cmd_stop()
	else:
		var spot := Transport.landing(self, p)
		if spot.is_empty():
			if owner_id == Game.human:
				Game.notify("Dort kann %s nicht anlegen." % def["name"], Color(1, 0.6, 0.4))
			return
		cmd_move(spot["stop"])
	order = "unload"
	unload_goal = p
	drop_t = 0.0
	drop_count = 0

func _do_unload(delta: float) -> void:
	if not path.is_empty() and not _follow(delta):
		return
	if flying:
		land_until = Game.time + 0.3
		if land_t < Transport.LAND_TIME:
			return
	drop_t -= delta
	if drop_t > 0.0:
		return
	drop_t = Transport.DROP_EVERY
	if passengers.is_empty():
		order = "idle"
		guard_pos = position
	elif not Transport.drop_next(self):
		order = "idle"
		guard_pos = position
		if owner_id == Game.human:
			Game.notify("Hier kann niemand aussteigen%s." % (": zu weit vom Ufer" if naval else ""), Color(1, 0.6, 0.4))

func _do_garrison(delta: float) -> void:
	# Alle schießen ab der Hausmitte gerechnet, sonst träfe nur das Fenster auf der Seite des Gegners
	var mid: Vector3 = Game.strongholds[garrison]["pos"]
	var reach: float = float(weapon["range"]) + Strongholds.RANGE_BONUS
	if not _valid_target() or Game.flat_dist(mid, target.position) - target.radius > reach:
		target = null
		if scan_t <= 0.0:
			scan_t = 0.35 + Game.rng.randf() * 0.15
			target = Game.find_target(owner_id, mid, reach, weapon["air"], weapon["ground"], weapon["min_range"])
	if target != null and _aim(target.position, delta) and cd <= 0.0 and burst_left == 0:
		_fire(target)

func _leave_house() -> void:
	enter_idx = -1
	if garrison < 0:
		return
	var s: Dictionary = Game.strongholds[garrison]
	var flat := Vector3(position.x - s["pos"].x, 0.0, position.z - s["pos"].z)
	var side: Vector3 = flat.normalized() * (Vector2(s["hx"], s["hz"]).length() + 1.5)
	var p: Vector3 = Game.cell_center(Game.nearest_free(Game.world_to_cell(s["pos"] + side)))
	garrison = -1
	position = Vector3(p.x, Game.terrain.ground_y(p.x, p.z), p.z)
	body.visible = true
	set_selected(selected)
	order = "idle"

func cmd_attack(t) -> void:
	shelter_until = -1.0
	if rescue!=null:
		rescue.release()
	path_wait = 0
	cover_goal = Vector3.INF
	if garrison >= 0 and weapon != null and can_target(t) and Game.flat_dist(Game.strongholds[garrison]["pos"], t.position) - t.radius <= float(weapon["range"]) + Strongholds.RANGE_BONUS:
		target = t
		return
	_leave_house()
	waypoints.clear()
	_formation_slot = Vector3.INF
	if weapon == null or not can_target(t):
		cmd_move(t.position)
		return
	order = "attack"
	target = t
	build_target = null
	path.clear()
	repath_t = 0.0

func can_face() -> bool:
	return is_vehicle and not flying and not naval and garrison < 0 and role() == "combat"

func cmd_face(point: Vector3) -> void:
	if not can_face() or Game.flat_dist(position, point) < 0.5:
		return
	cmd_stop()
	speed_now = 0.0
	dest = point
	order = "face"

func cmd_stop() -> void:
	shelter_until = -1.0
	if rescue!=null:
		rescue.release()
	path_wait = 0
	cover_goal = Vector3.INF
	if garrison >= 0:
		target = null
		return
	enter_idx = -1
	board_target = null
	waypoints.clear()
	_formation_slot = Vector3.INF
	ability_state = ""
	order = "idle"
	target = null
	path.clear()
	guard_pos = position
	build_target = null

func cmd_harvest(dp = null, kind := "") -> void:
	if role() != "harvester":
		return
	waypoints.clear()
	order = "harvest"
	_formation_slot = Vector3.INF
	if dp != null:
		h_depot = dp
		h_kind = dp.kind
	elif kind != "" and kind != h_kind:
		h_kind = kind
		h_depot = null
	h_state = "to_base" if cargo > 0 else "to_depot"
	path.clear()

func cmd_build(b) -> void:
	if role() != "dozer":
		return
	waypoints.clear()
	order = "build"
	_formation_slot = Vector3.INF
	build_target = b
	path.clear()
	repath_t = 0.0

## Schwere Bodenfahrzeuge walzen Bäume nieder und planen ihren Weg auch durch Wald.
func crusher() -> bool:
	return is_vehicle and not flying and not naval and String(def.get("armor", "")) == "heavy"

func _set_path(p: Vector3) -> void:
	path_wait = 0
	_progress_point = Vector3.INF
	stuck_t = 0.0
	if flying:
		path = [p]
	else:
		path = Game.find_path(position, p, naval, crusher())

# Regel steht auch in native/tick.h (siehe _physics_process).
func can_target(t) -> bool:
	if weapon == null or t == null or not is_instance_valid(t) or not t.alive or t.is_depot:
		return false
	if t.is_unit and t.carrier != null:
		return false
	if not Game.enemies(owner_id, t.owner_id):
		return false
	if t.flying:
		return weapon["air"]
	return weapon["ground"]

func tactics_status() -> String:
	if pinned:
		return "Niedergehalten · langsamer, längere Feuerpause"
	if Game.time < screened_until:
		return "Panzerschutz · 28 % weniger Schaden beim letzten Treffer"
	if Game.time - last_position_hit < 2.5 and not is_equal_approx(last_position_mod, 1.0):
		var change := roundi((last_position_mod - 1.0) * 100.0)
		return "Letzter Treffer · durch Position %s%d %% Schaden" % ["+" if change > 0 else "", change]
	return ""

func status_text() -> String:
	if rescue!=null:
		return "Wird in Deckung gezogen" if rescue.patient==self else "Zieht Verwundeten in Deckung"
	if Game.time < stun_until:
		return "Elektronik ausgefallen – noch %d s" % ceili(stun_until - Game.time)
	if pinned:
		return "Niedergehalten – duckt sich unter Beschuss"
	if Game.time < support_until and is_instance_valid(target):
		return "Gibt Feuerschutz"
	if Game.time < treating_until and speed_now < 0.4 and not is_instance_valid(target):
		return "Versorgt einen Verwundeten"
	if Game.time < treated_until:
		return "Wird vom Sanitäter versorgt"
	if ability_state == "channel":
		var remaining := ceili(maxf(0.0, ability_t - Game.time))
		return ("%s · %d s" % ["Leitet Nachschub um" if ability_option == "divert" else "Überzeugt Besatzung", remaining])
	if ability_state == "approach":
		return "Unterwegs zum Ziel für %s" % Heroes.ability_of(self, ability_option).name
	match order:
		"enter":
			return "Geht ins Haus"
		"raze":
			return "Beschießt das Haus"
		"capture":
			return "Nimmt das Gebäude ein"
		"board":
			return "Läuft zum Transporter"
		"aboard":
			return "Fährt mit"
		"unload":
			return "Setzt Truppen ab" if path.is_empty() else "Unterwegs zum Absetzen"
		"garrison":
			return "Im Haus – geschützt (Feuer und Gift wirken stärker)"
		"move":
			return "Bewegt sich"
		"face":
			return "Richtet die Wanne aus"
		"attackmove":
			return "Angriffsbewegung" if target == null else "Im Gefecht"
		"attack":
			return "Greift an"
		"guard":
			return "Bewacht Stellung" if target == null else "Verteidigt Stellung"
		"harvest":
			var destination: String = h_home.def["name"] if can_unload_at(h_home) else ""
			match h_state:
				"loading":
					return "Lädt Nachschub"
				"to_base":
					if destination.is_empty():
						return "%d geladen · sucht ein Lager" % int(cargo)
					return "%d geladen → %s" % [int(cargo), destination]
				_:
					return "Zum Vorkommen · Lager: %s" % destination if not destination.is_empty() else "Fährt zum Vorkommen"
		"build":
			if build_target != null and is_instance_valid(build_target):
				return ("Baut " if not build_target.complete else "Repariert ") + String(build_target.def["name"])
			return "Baut"
	if target != null:
		return "Im Gefecht"
	return "Bereit"

# ---------------------------------------------------------------- Simulation

func _physics_process(delta: float) -> void:
	var profile := Game.profile_steps
	var begin := Time.get_ticks_usec() if profile else 0
	group_speed = -1.0
	if not alive or not Game.running:
		return
	if rescue!=null and rescue.step(self,delta):
		return
	# Der Normalfall einer Fußeinheit läuft ganz in C++. Bei false hat sich nichts verändert.
	# Wer eine der markierten Regeln ändert, zieht native/tick.h nach, zählt den Namen stahlfront_tick_v6
	# hoch (ältere DLLs fallen dann auf GDScript zurück) und prüft mit tools/tick_compare.gd.
	if Game.tick_ready and Game.close_valid and Game.time>=shelter_until and not is_vehicle and not flying and not naval \
			and Game.native_tick.call(self,Engine.get_process_frames(),Game.terrain.heights,Game.motion_cells,Game.terrain.craters.original):
		Game.unit_ticks += 1
		if profile:
			Game.step_us[10] += Time.get_ticks_usec()-begin
		return
	_script_tick(delta)

## Derselbe Takt in GDScript. native/run.h ruft ihn direkt, wenn C++ eine Fußeinheit abgibt.
func _script_tick(delta: float) -> void:
	var profile := Game.profile_steps
	var begin := Time.get_ticks_usec() if profile else 0
	if carrier != null:
		Transport.ride(self)
		return
	if Game.time < stun_until:
		speed_now = 0.0
		want = Vector3.ZERO
		if visible and Game.time > _spark_t:
			_spark_t = Game.time + randf_range(0.5, 1.1)
			FX.sparkle(aim_point(), Color(0.5, 0.8, 1.0))
		return
	if flying and int(def["transport"]) > 0:
		land_t = clampf(land_t + (delta if Game.time < land_until and speed_now < 1.5 else -delta), 0.0, Transport.LAND_TIME)
	cd -= delta
	if suppress > 0.0:
		var recovery := 1.4 if def.pair and _holding_post() else 1.0
		Game.Tactics.relax(self, delta * recovery, Game.time)
	scan_t -= delta
	repath_t -= delta
	want = Vector3.ZERO
	if path_wait > 0:
		if order != "move" and order != "attackmove" and order != "attack":
			path_wait = 0
		else:
			path_wait -= 1
			if path_wait == 0 and order != "attack":
				_set_path(dest)
				if (march_speed > 0.0 or slot_tries >= 0) and not path.is_empty():
					_formation_slot = path.back()
	_regen(delta)
	if def["hero"]:
		Heroes.tick(self, delta)
	if burst_left > 0:
		_do_burst(delta)
	if profile:
		Game.step_us[2] += Time.get_ticks_usec()-begin
	_tick_rest(delta)

## Alles nach dem Schuss: Befehl, Bewegung, Figur. native/run.h ruft es direkt, wenn C++ erst nach Schuss oder Zielsuche abgibt.
func _tick_rest(delta: float) -> void:
	var profile := Game.profile_steps
	var ready_at := Time.get_ticks_usec() if profile else 0
	if garrison >= 0:
		_do_garrison(delta)
		return
	match order:
		"enter":
			_do_enter(delta)
			if garrison >= 0:
				return
		"raze":
			_do_raze(delta)
		"capture":
			_do_capture(delta)
		"board":
			_do_board(delta)
			if carrier != null:
				return
		"unload":
			_do_unload(delta)
		"idle":
			_do_idle(delta)
		"face":
			var angle := atan2(dest.x - position.x, dest.z - position.z)
			heading = rotate_toward(heading, angle, 2.6 * delta)
			if absf(angle_difference(heading, angle)) < 0.01:
				order = "idle"
		"move":
			if _follow(delta):
				_finish_leg()
		"guard":
			_do_guard(delta)
		"attackmove":
			_do_attackmove(delta)
		"attack":
			_do_attack(delta)
		"harvest":
			_do_harvest(delta)
		"build":
			_do_build(delta)
	var ordered := Time.get_ticks_usec() if profile else 0
	if cover_goal.is_finite():
		_seek_cover()
	_integrate(delta)
	var moved := Time.get_ticks_usec() if profile else 0
	# Die Figur ist reine Darstellung: einmal je Bild genügt, auch wenn mehrere Takte nachgeholt werden.
	var frame := Engine.get_process_frames()
	if _foot_player != null and frame == _anim_frame and not is_vehicle and not flying and not naval:
		_anim_t += delta
		_anim_rest += delta
	else:
		_anim_frame = frame
		_animate(delta)
	if profile:
		Game.step_us[3] += ordered-ready_at
		Game.step_us[4] += moved-ordered
		Game.step_us[5] += Time.get_ticks_usec()-moved

## Feste Werte für native/tick.h, Reihenfolge wie dort. Einmal je Kombination aus def und weapon gelesen.
func _tick_traits() -> PackedFloat64Array:
	var special: bool = def.hero or def.carrier or def.submerged or def.id == "west_harv"
	var traits := PackedFloat64Array([def.speed,def.sight,int(def.stealth),int(special),int(def.horde),int(def.pair),
		int(_breakthrough_unit()),int(_raiding_unit())])
	if weapon == null:
		traits.append_array([0,0,0,0,0,0])
	else:
		traits.append_array([1,weapon.range,weapon.min_range,int(weapon.air),int(weapon.ground),int(weapon.type == "demolition")])
	return traits

## Lokaler Seitenschritt ohne Änderung der Befehls- oder Wegpunktliste.
func _seek_cover() -> void:
	if Game.time>=cover_until or Game.Tactics.off or order not in ["idle","guard","attackmove","attack"] \
			or not path.is_empty() or not want.is_zero_approx() or garrison>=0 or carrier!=null:
		cover_goal = Vector3.INF
		return
	var gap := Vector3(cover_goal.x-position.x,0,cover_goal.z-position.z)
	if gap.length_squared()<0.09 or not Game.is_free(Game.world_to_cell(cover_goal)) \
			or not Game.field_cover.protected_from(cover_goal,cover_source):
		cover_goal = Vector3.INF
		return
	var pace: float = def.speed*speed_mult*Game.ground_speed_mult(position)
	if pinned:
		pace *= Game.Tactics.PIN_SLOW
	want = gap.normalized()*minf(maxf(0.8,gap.length()*3.0),pace)

# Regel steht auch in native/tick.h (siehe _physics_process).
func _regen(delta: float) -> void:
	if def["id"] == "west_harv" and Game.time >= _shield_link_check:
		_shield_link_check = Game.time + 0.5
		shield_link = Game.convoy_shields_enabled and Game.has_field_support(owner_id, "relay", position)
		max_shield = 76.0 if shield_link else 0.0
		shield = minf(shield, max_shield)
	if max_shield > 0.0:
		if def["id"] != "west_harv" and Game.faction_openings and not flying and not naval and Game.time >= _shield_link_check:
			_shield_link_check = Game.time + 0.5
			shield_link = Game.units_near(position, Game.SHIELD_RELAY_RADIUS).any(
				func(u): return u.alive and u.owner_id == owner_id and u.def["id"] == "west_drone")
			if not shield_link:
				shield_link = Game.has_field_support(owner_id, "relay", position)
		var recovery_delay := 2.5 if shield_link else 4.0
		if shield < max_shield and _holding_post() and _post_shield():
			recovery_delay -= 1.0
		var recovery_rate := 0.2 if shield_link else 0.12
		if shield < max_shield and Game.time - last_hit_t > recovery_delay:
			shield = minf(max_shield, shield + max_shield * recovery_rate * delta)
	# Schattenfront: Tarnung bei Stillstand
	if def["submerged"]:
		# U-Boote bleiben getaucht (auch in Fahrt) und tauchen nur nach einem Schuss kurz auf
		_set_stealth(Game.time - _last_fire_t > 3.5)
	elif def["stealth"]:
		if speed_now > 0.3 or Game.time - _last_fire_t < 3.0:
			_still_t = 0.0
		else:
			_still_t += delta
		_set_stealth(_still_t > (1.0 if _holding_post() and _post_ambush() else 2.0))
	# Westbund-Träger: Hangar baut selbstständig Kampfdrohnen (bis zu vier, je 250 Credits)
	if def["carrier"] and Game.time > _hangar_t:
		_hangar_t = Game.time + 10.0
		_wings = _wings.filter(func(w): return is_instance_valid(w) and w.alive)
		var pl: Dictionary = Game.players[owner_id]
		if _wings.size() < 4 and pl["credits"] >= 250.0:
			pl["credits"] -= 250.0
			var wg = Game.spawn_unit("west_wing", owner_id, position + Vector3(Game.rng.randf_range(-3.0, 3.0), 0.0, Game.rng.randf_range(-3.0, 3.0)))
			_wings.append(wg)
	# Rote Allianz: Propaganda-Aura
	if Game.time > _aura_t:
		_check_aura()
	if hp >= max_hp:
		return
	var rate = regen
	if rank >= 2:
		rate = maxf(rate, 0.01)
	if def["faction"] == "shadow" and is_vehicle:
		rate = max(rate, 0.008)
	if aura:
		rate = max(rate, 0.02)
	var aid_ready := field_aid and Game.time - last_hit_t > 4.0
	if aid_ready:
		rate = maxf(rate, 0.025)
	if rate > 0.0 and (Game.time - last_hit_t > 6.0 or aura or aid_ready):
		hp = min(max_hp, hp + max_hp * rate * delta)

## Einmal je Sekunde: Heilung durch Propagandazentrum oder Lazarett. native/tick.h ruft das vor seinem Takt.
func _check_aura() -> void:
	_aura_t = Game.time + 1.0
	aura = false
	field_aid = def["faction"] == "red" and def["armor"] == "inf" and Game.has_field_support(owner_id, "aid", position)
	for b in Game.buildings:
		if b.owner_id == owner_id and b.alive and b.complete and b.def["aura"] > 0.0 and Game.has_power(owner_id) \
				and Game.flat_dist(b.position, position) < b.def["aura"]:
			aura = true
			break

func _set_stealth(v: bool) -> void:
	if v == stealthed:
		return
	stealthed = v
	# Eigene getarnte Einheiten halbdurchsichtig zeigen
	var tr = 0.55 if v else 0.0
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).transparency = tr

# Regel steht auch in native/tick.h (siehe _physics_process).
func _follow(delta: float) -> bool:
	if fixed_wing:
		return _fixed_follow(delta)
	if path.is_empty():
		return path_wait == 0
	var p: Vector3 = path[0]
	var d = Game.flat_dist(position, p)
	var last = path.size() == 1
	var tolerance := 1.0 if last else 0.7
	if not last and d < 2.2 and Game.line_clear(Game.world_to_cell(position), Game.world_to_cell(path[1]), naval, crusher() and Game.astar_heavy != null):
		tolerance = 2.2
	if d < tolerance:
		path.pop_front()
		if path.is_empty():
			return true
		p = path[0]
		last = path.size() == 1
		d = Game.flat_dist(position, p)
	var dir = Vector3(p.x - position.x, 0, p.z - position.z).normalized()
	var spd: float = float(def["speed"]) * speed_mult
	if pinned:
		spd *= Game.Tactics.PIN_SLOW
	if march_speed > 0.0 and order in ["move", "attackmove"]:
		spd = minf(spd, march_speed)
	if not flying and not naval:
		spd *= Game.ground_speed_mult(position)
	if last and d < 3.0:
		spd *= max(d / 3.0, 0.35)
	elif not last and is_vehicle:
		# Vor einer engen Kurve so weit abbremsen, dass das Fahrzeug den Wegpunkt treffen kann.
		spd = minf(spd, maxf(3.5, d * 2.0))
	want = dir * spd
	group_goal = p
	group_speed = spd
	# Seitliches Schieben im Gedränge zählt nicht als Fortschritt zum nächsten Wegpunkt.
	if p != _progress_point or d < _best_distance - 0.3:
		_progress_point = p
		_best_distance = d
		stuck_t = 0.0
	else:
		stuck_t += delta
	if stuck_t > 1.4:
		var goal: Vector3 = path.back()
		if last and Game.flat_dist(position, goal) < 1.0 + radius:
			path.clear()
			return true
		var detour: Array = []
		if not flying and not naval:
			detour = Game.path_around_units(self, goal)
		if detour.is_empty():
			_set_path(goal)
		else:
			path = detour
			_progress_point = Vector3.INF
			stuck_t = 0.0
			_close_pass_until = Game.time + 2.0
		# A* startet in der Zellmitte. Wer am Uferrand klemmt, richtet sich vor dem neuen Weg dort aus.
		if detour.is_empty() and not flying and not path.is_empty():
			var center := Game.cell_center(Game.world_to_cell(position))
			if Game.flat_dist(position, center) > 0.8:
				path.push_front(center)
	return false

func _scan_range() -> float:
	if Game.time<shelter_until:
		return weapon["range"]
	return max(weapon["range"], def["sight"] * 0.9)

func _scan() -> void:
	if scan_t > 0.0:
		return
	scan_t = 0.35 + Game.rng.randf() * 0.15
	var start := Time.get_ticks_usec() if Game.profile_steps else 0
	var t = Game.find_target(owner_id, position, _scan_range(), weapon["air"], weapon["ground"], weapon["min_range"])
	if Game.profile_steps:
		Game.step_us[8] += Time.get_ticks_usec()-start
	if t != null:
		target = t

func _valid_target() -> bool:
	var start := Time.get_ticks_usec() if Game.profile_steps else 0
	var valid := can_target(target)
	if Game.profile_steps:
		Game.step_us[9] += Time.get_ticks_usec()-start
	return valid

# Regel steht auch in native/tick.h (siehe _physics_process).
func _do_idle(delta: float) -> void:
	if _formation_slot.is_finite() and target == null and path.is_empty() and repath_t <= 0.0:
		# Lose Plätze mit etwas Spielraum und begrenzt oft, sonst schieben sich Nachbarn endlos hin und her.
		var slack := maxf(1.5, radius) if slot_tries < 0 else maxf(3.0, radius * 2.0)
		if slot_tries != 0 and Game.flat_dist(position, _formation_slot) > slack:
			if slot_tries > 0:
				slot_tries -= 1
			repath_t = 1.2
			_set_path(_formation_slot)
	if weapon == null:
		if not path.is_empty():
			_follow(delta)
		return
	if _valid_target():
		if Game.flat_dist(position, guard_pos) > def["sight"] * 1.6 and not flying:
			target = null
			_set_path(guard_pos)
		else:
			_engage(target, delta)
			return
	else:
		target = null
		_scan()
	if target == null and not path.is_empty():
		_follow(delta)

func _precision_unit() -> bool:
	return def.faction == "west" and weapon != null and not flying and not naval and weapon.min_range == 0

func _breakthrough_unit() -> bool:
	return def.horde or def.id in ["red_tank","red_heavy","red_flame"]

func _raiding_unit() -> bool:
	return def.id in ["shadow_bike","shadow_tech"]

func _in_fire_range(t) -> bool:
	if not can_target(t) or t.has_meta("truce") or (t.is_unit and not t.detectable_from(position)):
		return false
	var d: float = Game.flat_dist(position,t.position)-t.radius
	return d <= weapon.range and d >= weapon.min_range

## Erst bei der Zielaufnahme abstimmen. Ein direkter Angriff im eigenen
## Trupp hat Vorrang, sonst das angeschlagene gemeinsame Ziel wählen.
func _precision_target(fallback):
	if fallback.is_unit and fallback.marked_for(owner_id):
		return fallback
	var best = fallback
	var health := 1.0
	var committed := {}
	for ally in Game.comrades_near(position,10.0,owner_id):
		if ally == self or ally.carrier != null or ally.garrison >= 0:
			continue
		var focus = ally.target
		if ally.order == "attack":
			if _in_fire_range(focus):
				return focus
			continue
		# Die Reichweite zuletzt prüfen, sie ist der teure Teil.
		if ally.order != "attackmove" or not is_instance_valid(focus) or not focus.is_unit \
				or not focus.is_vehicle or focus.hp >= focus.max_hp or not _in_fire_range(focus):
			continue
		# Erst alle verfügbaren Salven je Ziel zählen. Nachladende
		# Kameraden liefern nur die noch ausstehenden Schüsse einer Serie.
		if ally.weapon == null or not ally._in_fire_range(focus):
			continue
		var shots: int = ally.weapon.burst if ally.cd <= 0.0 else 0
		if ally.burst_left > 0:
			shots = ally.burst_left if ally.burst_target == focus else 0
		var damage: float = ally.weapon.dmg * ally.dmg_mult() * Defs.DMG_MOD[ally.weapon.type].get(focus.def.armor,1.0)
		committed[focus] = committed.get(focus,0.0) + damage * shots
	for focus in committed:
		if committed[focus] >= focus.hp + focus.shield or focus.hp >= focus.max_hp * health:
			continue
		health = float(focus.hp)/focus.max_hp
		best = focus
	return best

## Neues Ziel im Angriffsmarsch. native/run.h ruft es direkt und rechnet den Takt danach in C++ weiter.
func _seek() -> void:
	target = null
	_scan()
	if target != null and not Game.Tactics.off and _precision_unit():
		target = _precision_target(target)

## Der Schütze kann unabhängig vom Fahrer feuern. Die Route bleibt
## erhalten, auch wenn ein Ziel hinter dem Fahrzeug zurückbleibt.
func _raid_pass(delta: float) -> bool:
	if not _in_fire_range(target):
		target = null
	if scan_t <= 0.0:
		_scan()
		# Ohne Ausfahrt kein Durchfahren einer bewaffneten Front,
		# nur weil hinter ihr ein Sammler in Reichweite steht.
		if waypoints.is_empty() and target != null and target.def.weapon != null and _in_fire_range(target):
			return false
		var prey = null
		var nearest := INF
		var loaded := false
		var intercept := not waypoints.is_empty()
		for u in Game.units_near(position,weapon.range+2.0):
			if u.def.role != "harvester" or not _in_fire_range(u):
				continue
			# Auf der Durchfahrt zuerst die aktuelle Lieferung abfangen.
			# Bei gleicher Beladungsklasse entscheidet die Entfernung.
			var carries: bool = intercept and u.cargo > 0.0
			var d := position.distance_squared_to(u.position)
			if (carries and not loaded) or (carries == loaded and d < nearest):
				loaded = carries
				nearest = d
				prey = u
		if prey != null:
			target = prey
	# Ohne geplante Ausfahrt an der Front anhalten, sofern kein
	# Sammler im Schussfeld ist. So bleibt die Eskorte beim Haupttrupp.
	if waypoints.is_empty() and (target == null or not target.is_unit or target.def.role != "harvester"):
		return false
	if not _in_fire_range(target):
		target = null
	if target != null:
		var aligned := turret == null or _aim(target.position,delta)
		if aligned and cd <= 0.0 and burst_left == 0:
			_fire(target)
	if _follow(delta):
		_finish_leg()
	return true

# Regel steht auch in native/tick.h (siehe _physics_process).
func _do_attackmove(delta: float) -> void:
	if path_wait > 0 and not Game.Tactics.off and (_raiding_unit() or _breakthrough_unit()):
		return
	if not _resume and not path.is_empty() and not Game.Tactics.off and _raiding_unit() and _raid_pass(delta):
		return
	if not _valid_target():
		_seek()
	if target != null:
		if not _resume and not path.is_empty() and not pinned and not Game.Tactics.off and _breakthrough_unit() and not target.flying:
			if Game.time > _horde_t:
				_check_horde()
			# Nicht beim Nachladen dem Gegner die schwache Rückseite zeigen.
			var advance := Vector2(dest.x-position.x,dest.z-position.z)
			var contact := Vector2(target.position.x-position.x,target.position.z-position.z)
			if horde and advance.dot(contact) > 0.0 and contact.length()-target.radius > weapon.range*0.65:
				if _in_fire_range(target) and cd <= 0.0 and burst_left == 0:
					if _aim(target.position,delta):
						_fire(target)
					return
				if _follow(delta):
					_finish_leg()
				return
		_resume = true
		_engage(target, delta)
		return
	if _resume:
		_rejoin()
	if _follow(delta):
		_finish_leg()

## Zurück auf den Marschweg, wenn kein Ziel mehr da ist. native/run.h ruft es direkt und rechnet danach in C++ weiter.
func _rejoin() -> void:
	target = null
	_resume = false
	_set_path(dest)

# Regel steht auch in native/tick.h (siehe _physics_process).
func _do_guard(delta: float) -> void:
	var reach := _scan_range()
	var distance := Game.flat_dist(position, guard_pos)
	var near_post := distance <= reach
	if not _valid_target() or Game.flat_dist(guard_pos, target.position) > reach + target.radius:
		if target != null:
			scan_t = 0.0
		target = null
	if near_post and target == null and scan_t <= 0.0:
		scan_t = 0.45
		target = Game.find_target(owner_id, guard_pos, reach, weapon.air, weapon.ground, weapon.min_range)
	if near_post and target != null:
		_resume = true
		_engage(target, delta)
		return
	target = null
	if _resume or (path.is_empty() and distance > 2.5 and repath_t <= 0.0):
		_resume = false
		repath_t = 1.0
		_set_path(guard_pos)
	_follow(delta)

# Regel steht auch in native/tick.h (siehe _physics_process).
func _do_attack(delta: float) -> void:
	if not _valid_target():
		target = null
		order = "idle"
		guard_pos = position
		path.clear()
		return
	_engage(target, delta)

# Regel steht auch in native/tick.h (siehe _physics_process).
func _engage(t, delta: float) -> void:
	if fixed_wing:
		var dd = Game.flat_dist(position, t.position)
		var ang = atan2(t.position.x - position.x, t.position.z - position.z)
		var df = abs(wrapf(heading - ang, -PI, PI))
		var bomber = weapon["type"] == "bomb"
		if cd <= 0.0 and burst_left == 0 and dd <= weapon["range"] and df < (0.7 if bomber else 0.32):
			_fire(t)
		return
	var goal: Vector3 = t.position
	var here := position
	var d: float = Vector2(here.x-goal.x, here.z-goal.z).length() - t.radius
	if d > weapon["range"]:
		# Nach der Bergung kurz aus der Deckung zurückschießen, ohne
		# gleich dem entfernten Angreifer wieder hinterherzulaufen.
		if Game.time<shelter_until and order in ["idle","guard"]:
			target = null
			return
		# Am Rand der Reichweite würde das automatische Verfolgen den
		# Seitenschritt überschreiben oder sofort wieder aus der Deckung führen.
		if order in ["idle","guard"] and not Game.Tactics.off and (cover_goal.is_finite() or
				(pinned and Game.time<cover_until and Game.field_cover.protected_from(position,goal))):
			_aim(goal,delta)
			return
		if path_wait == 0 and (repath_t <= 0.0 or path.is_empty()):
			repath_t = 1.0
			_set_path(goal)
		_follow(delta)
	else:
		if not path.is_empty():
			path.clear()
		if weapon["type"] == "demolition":
			_detonate()
			return
		if turret != null:
			_face_ai_threat(t, delta)
		if _aim_angle(atan2(goal.x-here.x, goal.z-here.z), delta) and cd <= 0.0 and burst_left == 0 and d >= weapon["min_range"] - 1.0:
			_fire(t)

func _face_ai_threat(threat, delta: float) -> void:
	if Game.Tactics.off or not Game.Tactics.ai_faces_threats or not can_face() or not Game.players[owner_id]["ai"]:
		return
	if not threat.is_unit or threat.flying or threat.weapon == null or Game.Tactics.AREA.has(threat.weapon.type) or not threat.can_target(self):
		return
	if Game.flat_dist(position, threat.position) > threat.weapon.range + radius:
		return
	var angle := atan2(threat.position.x - position.x, threat.position.z - position.z)
	var next := rotate_toward(heading, angle, 1.4 * delta)
	turret.rotation.y -= angle_difference(heading, next)
	heading = next

## Sprengwagen: Explosion an Ort und Stelle.
func _detonate() -> void:
	if not alive:
		return
	var p = position + Vector3(0, 1.0, 0)
	FX.explosion(p, 4.0)
	FX.ring(position, Color(1.0, 0.6, 0.25), weapon["splash"] * 1.4, 0.7)
	Game.damage_area(position, weapon["splash"], weapon["dmg"] * dmg_mult(), "demolition", owner_id, self)
	die(-1, null)

func _aim(p: Vector3, delta: float) -> bool:
	var here := position
	return _aim_angle(atan2(p.x-here.x, p.z-here.z), delta)

func _aim_angle(a: float, delta: float) -> bool:
	if turret != null:
		var local := wrapf(a - heading, -PI, PI)
		turret.rotation.y = rotate_toward(turret.rotation.y, local, 4.5 * delta)
		return abs(wrapf(turret.rotation.y - local, -PI, PI)) < 0.12
	var turn := 6.0 if not is_vehicle or flying else 2.6
	heading = rotate_toward(heading, a, turn * delta)
	return abs(wrapf(heading - a, -PI, PI)) < 0.15

func _horde_bonus() -> bool:
	if not def["horde"]:
		return false
	if Game.time > _horde_t:
		_check_horde()
	return horde

## native/tick.h ruft das ebenso auf, sobald _horde_t abgelaufen ist.
func _check_horde() -> void:
	_horde_t = Game.time + 1.0
	horde = Game.has_horde_support(self)

func _fire(t) -> void:
	_fire_at(t.position)
	burst_target = t
	if weapon["type"] != "artillery":
		burst_pos = t.aim_point() if not t.is_building else t.position + Vector3(0, 1.5, 0)

## Schuss auf einen Ort ohne Ziel (Haus).
func _fire_at(p: Vector3) -> void:
	burst_left = weapon["burst"]
	burst_t = 0.0
	burst_target = null
	burst_pos = p if weapon["type"] == "artillery" else p + Vector3(0, 1.5, 0)
	cd = weapon["rof"] * (0.75 if _horde_bonus() else 1.0) * (0.85 if aura else 1.0) * (Game.Tactics.PIN_FIRE if pinned else 1.0)
	_last_fire_t = Game.time
	_set_stealth(false)
	_still_t = 0.0

func _do_burst(delta: float) -> void:
	burst_t -= delta
	if burst_t > 0.0:
		return
	burst_t = 0.16
	burst_left -= 1
	var t = burst_target
	var tp = burst_pos
	if t != null and is_instance_valid(t) and t.alive and weapon["type"] != "artillery":
		tp = t.aim_point() if not t.is_building else t.position + Vector3(0, 1.5, 0)
	elif weapon["type"] == "artillery":
		tp = burst_pos + Vector3(Game.rng.randf_range(-2, 2), 0, Game.rng.randf_range(-2, 2))
	var second := model.has("second_barrel") and burst_left%2==0
	var origin := muzzle_pos(second)
	# Visuelle Höhenrichtung und Rückstoß verändern die Flugzeit nicht.
	var range_origin: Vector3 = model.hull_motion.range_origin(self) if model.has("hull_motion") else origin
	Weapons.fire(self, owner_id, weapon, origin, t, tp, dmg_mult(),range_origin)
	_recoil(second)

# ---------------------------------------------------------------- Sammeln

func _nearest_depot():
	var best = null
	var bd = 1e9
	for dp in Game.depots:
		if dp.supply <= 0.0 or dp.kind != h_kind:
			continue
		var d = Game.flat_dist(position, dp.position)
		# Nicht ins Feindgebiet: Depots nahe feindlicher Abwehr meiden waere schoen, hier zaehlt Distanz
		if d < bd:
			bd = d
			best = dp
	return best

func can_unload_at(b) -> bool:
	return role() == "harvester" and is_instance_valid(b) and b.owner_id == owner_id and b.alive and b.complete and (
		b.def["role"] == "supply" or (def["faction"] == "shadow" and b.def["faction"] == "shadow" and b.def["role"] == "tech"))

func nearest_supply_center():
	var best = null
	var bd = 1e9
	for b in Game.buildings:
		if b.owner_id == owner_id and b.alive and b.complete and b.def["role"] == "supply":
			var d = Game.flat_dist(position, b.position)
			if d < bd:
				bd = d
				best = b
	return best

func _loading_guards() -> int:
	var guards := 0
	for unit in Game.units_near(h_depot.position, 8.0):
		if unit.owner_id == owner_id and unit.alive and unit.order == "guard" and not unit.pinned and unit.def["horde"]:
			guards += 1
			if guards >= 2:
				break
	return guards

func _emergency_loading() -> bool:
	return Game.time - float(Game.players[owner_id].get("logistics_hit_at", -99.0)) < 20.0

func _loading_seconds() -> float:
	if def.id == "red_harv" and _loading_guards() == 2:
		return 1.2
	if Game.faction_openings and h_depot.kind == "supply":
		if def.id == "west_harv" and shield_link:
			return 1.8
		if def.id == "shadow_harv" and _emergency_loading():
			return 1.5
	return 2.4

func _do_harvest(delta: float) -> void:
	match h_state:
		"to_depot":
			if h_depot == null or not is_instance_valid(h_depot) or h_depot.supply <= 0.0:
				h_depot = _nearest_depot()
				path.clear()
				if h_depot == null:
					order = "idle"
					Game.notify_player(owner_id, "Alle Vorkommen für %s sind leer." % Defs.RES_NAMES[h_kind], Color(1, 0.8, 0.4))
					return
			if Game.flat_dist(position, h_depot.position) < 4.6:
				h_state = "loading"
				h_timer = _loading_seconds()
				path.clear()
			else:
				if path.is_empty():
					_set_path(h_depot.position)
				_follow(delta)
		"loading":
			h_timer -= delta
			if h_timer <= 0.0:
				cargo = h_depot.take(def["cargo"] * (1.0 if h_depot.kind == "supply" else 0.5)) if is_instance_valid(h_depot) else 0.0
				cargo_kind = h_depot.kind if is_instance_valid(h_depot) else "supply"
				h_state = "to_base" if cargo > 0.0 else "to_depot"
				path.clear()
		"to_base":
			if not can_unload_at(h_home):
				if Game.time < _home_t:
					return
				_home_t = Game.time + 2.0
				h_home = nearest_supply_center()
				path.clear()
				if h_home == null:
					return
			if Game.flat_dist(position, h_home.position) < h_home.radius + 3.2:
				var gain = cargo * Game.income_mult(owner_id)
				if cargo_kind == "supply":
					Game.players[owner_id]["credits"] += gain
					Game.players[owner_id]["income"] += gain
				else:
					Game.players[owner_id]["res"][cargo_kind] += gain
				if owner_id == Game.human:
					FX.sparkle(position + Vector3(0, 2, 0), Defs.RES_COLORS[cargo_kind])
				cargo = 0.0
				h_state = "to_depot"
				path.clear()
			else:
				if path.is_empty():
					_set_path(h_home.position)
				_follow(delta)
		_:
			h_state = "to_depot"

# ---------------------------------------------------------------- Bauen

func _do_build(delta: float) -> void:
	var b = build_target
	if b == null or not is_instance_valid(b) or not b.alive or (b.complete and b.hp >= b.max_hp) or Game.enemies(owner_id, b.owner_id):
		build_target = null
		order = "idle"
		guard_pos = position
		path.clear()
		return
	var d = Game.flat_dist(position, b.position) - b.radius
	if d > 2.4:
		if path.is_empty() or repath_t <= 0.0:
			repath_t = 2.5
			_set_path(b.position)
		_follow(delta)
	else:
		path.clear()
		_aim(b.position, delta)
		if b.complete:
			b.repair(delta)
		else:
			b.construct(delta)
		_weld_t -= delta
		if _weld_t <= 0.0:
			_weld_t = 0.35
			var wp = position.lerp(b.position, 0.5) + Vector3(randf_range(-1, 1), 1.2 + randf() * 1.5, randf_range(-1, 1))
			FX.weld(wp)

# ---------------------------------------------------------------- Bewegung

## Flächenflieger: Ziel, Wegpunkt oder Wachpunkt anfliegen; Wendekreis statt Schweben.
func _fixed_follow(_delta: float) -> bool:
	if path.is_empty():
		return true
	if Game.flat_dist(position, path[0]) < 9.0:
		path.pop_front()
		return path.is_empty()
	return false

func _fly_fixed(delta: float) -> void:
	var goal = guard_pos
	if _valid_target():
		goal = target.position
	elif not path.is_empty():
		goal = path[0]
	# am Kartenrand umkehren (Rand aus der tatsächlichen Kartengröße, nicht mehr fest 104 m)
	if abs(position.x) > Game.HALF - 20.0 or abs(position.z) > Game.HALF - 20.0:
		goal = Vector3.ZERO
	var a = atan2(goal.x - position.x, goal.z - position.z)
	var diff = wrapf(a - heading, -PI, PI)
	var tr = float(def["turn"])
	heading += clamp(diff, -tr * delta, tr * delta)
	_bank = lerp(_bank, clamp(diff * 1.2, -1.0, 1.0), min(1.0, 4.0 * delta))
	var fwd = Vector3(sin(heading), 0, cos(heading))
	var np = position + fwd * float(def["speed"]) * delta
	np.x = clamp(np.x, -Game.HALF + 8.0, Game.HALF - 8.0)
	np.z = clamp(np.z, -Game.HALF + 8.0, Game.HALF - 8.0)
	np.y = Game.terrain.ground_y(np.x, np.z)
	speed_now = float(def["speed"])
	position = np

# Regel steht auch in native/tick.h (siehe _physics_process).
func _integrate(delta: float) -> void:
	if fixed_wing:
		_fly_fixed(delta)
		return
	_surface_normal = Vector3.ZERO
	if Game.native_motion.is_valid() and Game.HALF == Game.GRID and not Game.motion_cells.is_empty():
		var original_want: Vector3 = want
		var original_heading: float = heading
		var here := position
		var rows := Game.group_result
		var i := group_slot
		# Nur eine unveränderte Anfrage darf das vorberechnete Ergebnis nutzen.
		var prepared: bool = (Game.close_valid and i >= 10 and i+Game.GROUP_STRIDE <= rows.size()
			and rows[i+19] >= 0.0 and rows[0] == delta
			and Game._indexed_units[(i-10)/Game.GROUP_STRIDE] == self
			and here.x == rows[i] and here.z == rows[i+1])
		var grouped: bool = (prepared and rows[i+11] >= 0.0
			and original_want == Vector3(rows[i+5],0,rows[i+6]))
		if grouped and rows[i+19] > 0:
			var mask := int(rows[i+29])
			for j in int(rows[i+19]):
				var index := int(rows[i+20+j])
				var o = Game._indexed_units[index]
				var included := (mask & (1 << j)) != 0
				if not is_instance_valid(o) or not o.alive or o.flying or o.garrison >= 0:
					if included:
						grouped = false
						break
					continue
				var p: Vector3 = o.position
				if not included:
					var gap: float = (radius+o.radius)*(1.0 if is_vehicle and o.is_vehicle else 0.85)
					var limit := gap+0.001
					var diff := Vector2(here.x-p.x,here.z-p.z)
					if diff.length_squared() <= limit*limit:
						grouped = false
						break
					continue
				# C++ rechnet mit der vorhergesagten Position früherer Zeilen und Gewicht 1.
				var at := 10+index*Game.GROUP_STRIDE
				var expected := at+9 if at<i and rows[at+11]>=0.0 else at
				if p.x != rows[expected] or p.z != rows[expected+1]:
					grouped = false
					break
				if o.owner_id == owner_id and (Game.time < _close_pass_until or (
						original_want.length_squared() > 0.1 and order in ["move","attackmove","guard"]
						and o.order in ["move","attackmove","guard"])):
					grouped = false
					break
		if grouped and is_vehicle:
			_slope()
			if _steer(delta) != Vector3(rows[i+7],0,rows[i+8]):
				grouped = false
				heading = original_heading
				want = original_want
			else:
				Game.vehicle_steps += 1
		var result: PackedFloat64Array
		if grouped:
			Game.group_steps += 1
			if rows[i+29] != 0:
				Game.contact_steps += 1
			elif (not is_vehicle and original_want == Vector3.ZERO and heading == _pose_heading and here == _ground_sample
					and rows[i+9] == here.x and rows[i+12] == here.y and rows[i+10] == here.z
					and rows[i+7] == 0.0 and rows[i+8] == 0.0 and not Game.verify_motion):
				# Steht, unverändert ausgerichtet und ohne Kontakt: die Lage ist schon gesetzt.
				Game.motion_steps += 1
				if rows[i+19] > 0:
					Game.dense_steps += 1
				speed_now = rows[i+11]
				want = Vector3.ZERO
				return
		else:
			var before_single := Time.get_ticks_usec() if Game.profile_steps else 0
			result = _motion_step(delta,rows,i if prepared else -1)
			if Game.profile_steps:
				Game.step_us[6] += Time.get_ticks_usec()-before_single
		if prepared and rows[i+19] > 0:
			Game.dense_steps += 1
		if grouped or result[7] == 0:
			Game.motion_steps += 1
			var next := Vector3(rows[i+9],rows[i+12],rows[i+10]) if grouped else Vector3(result[0],result[5],result[1])
			var speed := rows[i+11] if grouped else result[6]
			if not is_vehicle or flying:
				want = Vector3(rows[i+7],0,rows[i+8]) if grouped else Vector3(result[2],result[3],result[4])
				_turn_foot(delta)
			if is_vehicle and not flying and not naval:
				_surface_normal = (Vector3(rows[i+17],2.0,rows[i+18]) if grouped else Vector3(result[8],2.0,result[9])).normalized()
				if Game.verify_motion and _surface_normal != Game.terrain.normal_at(next.x,next.z):
					Game.motion_errors += 1
			if not Game.verify_motion:
				speed_now = speed
				_apply_position(next)
				return
			# Vergleich am identischen Zustand. Nur der Skriptschritt verändert die Szene.
			var predicted_heading: float = heading
			var predicted_want: Vector3 = want
			heading = original_heading
			want = original_want
			_integrate_script(delta)
			if next != position or speed_now != speed or predicted_heading != heading or predicted_want != want:
				Game.motion_errors += 1
				if Game.motion_errors <= 3:
					print("MOTION Abweichung ",def.id," ",next-position," Tempo ",speed-speed_now," Richtung ",predicted_heading-heading," Wunsch ",predicted_want-want)
			return
		heading = original_heading
		want = original_want
	_integrate_script(delta)

func _motion_step(delta: float, rows: PackedFloat64Array, slot: int) -> PackedFloat64Array:
	var v: Vector3 = want
	var advancing: bool = want.length_squared() > 0.1
	if is_vehicle and not flying:
		_slope()
		v = _steer(delta)
	var mode := 3 if flying else (2 if naval else (1 if is_vehicle else 0))
	var p := position
	# Zehn Basiswerte, dann fünf Werte pro möglichem Kontakt in Rasterreihenfolge.
	var input := PackedFloat64Array([p.x,p.z,v.x,v.y,v.z,delta,Game.GRID,mode,Game.terrain.WATER_Y,int(crusher())])
	var neighbors: Array = []
	if slot >= 0:
		for j in int(rows[slot+19]):
			var other_unit = Game._indexed_units[int(rows[slot+20+j])]
			# Die bisherige Umgebungssuche begrenzt sehr große Nachbarn zusätzlich.
			if is_instance_valid(other_unit) and other_unit.radius >= 3.5:
				neighbors = Game.contacts(self)
				break
			neighbors.append(other_unit)
	else:
		neighbors = Game.contacts(self)
	for o in neighbors:
		if o == self or not is_instance_valid(o) or not o.alive or o.flying != flying or o.garrison >= 0:
			continue
		var other: Vector3 = o.position
		var gap: float = (radius+o.radius)*(1.2 if flying else (1.0 if is_vehicle and o.is_vehicle else 0.85))
		# Erst bei möglichem Kontakt die Priorität und die Ausweichregel abfragen.
		if absf(p.x-other.x) > gap+0.001 or absf(p.z-other.z) > gap+0.001:
			continue
		var distance_sq := Vector2(p.x-other.x,p.z-other.z).length_squared()
		if distance_sq > (gap+0.001)*(gap+0.001):
			continue
		var same: bool = o.owner_id == owner_id
		var weight := 1.0
		# Das Vorzeichen entscheidet nur bei deckungsgleichen Positionen.
		# Die Marschpriorität braucht die Kennungen auch bei normalem Abstand.
		var priority: bool = same and not flying and not naval and advancing and order in ["move","attackmove","guard"] and o.order in ["move","attackmove","guard"]
		if priority or distance_sq < 0.000101:
			var first := Game.nid(self) < Game.nid(o)
			if priority:
				weight = 0.2 if first else 1.2
			if not first:
				weight = -weight
		input.append(other.x)
		input.append(other.z)
		input.append(gap)
		input.append(weight)
		input.append(int(same and Game.time < _close_pass_until))
	return Game.native_motion.call(input,Game.terrain.heights,Game.terrain.sea if naval else Game.motion_cells)

func _slope() -> void:
	if not flying and not naval and want.length_squared() > 0.01:
		# Gelände: bergauf langsamer (Fahrzeuge stärker als Infanterie), bergab etwas schneller
		var dir := Vector3(want.x, 0, want.z).normalized()
		var ahead := position + dir * 2.0
		var slope: float = (Game.terrain.ground_y(ahead.x, ahead.z) - Game.terrain.ground_y(position.x, position.z)) / 2.0
		if is_vehicle and model.has("hull_motion") and Game.terrain.craters.version>0:
			slope = Game.terrain.craters.track_slope(Game.terrain,position,ahead,heading,model.hull_motion._track,body.scale.x,slope)
		var k := 1.8 if is_vehicle else 1.1
		want *= clampf(1.0 - slope * k, 0.4, 1.15)
		if is_vehicle:
			# Vorhandenen Regenabzug anrechnen. Auch bei Trockenwetter
			# bieten weiche Ufer und Sümpfe einen Rollwiderstand.
			var traction := 1.0
			if model.has("field_drive"):
				var drag: float = model.field_drive.contact.depth()*0.72-Game.rain*0.4
				if drag>0.0 and not Game.on_road(position):
					traction -= drag
			if Game.terrain.furrows.active():
				var bed: Vector3 = Game.terrain.furrows.support(self)
				traction *= 1.0-0.52*bed.x-0.92*bed.y
			want *= maxf(0.65,traction)

func turn_rate() -> float:
	if float(def["steer"]) > 0.0:
		return float(def["steer"])
	return 1.2 if naval else (3.2 if def["scale"] < 1.3 else 2.0)

func _steer(delta: float) -> Vector3:
	var v: Vector3
	if want.length() > 0.1:
		var th = atan2(want.x, want.z)
		var diff = wrapf(th - heading, -PI, PI)
		var turn := turn_rate()
		heading += clamp(diff, -turn * delta, turn * delta)
		var fwd = Vector3(sin(heading), 0, cos(heading))
		var f: float = clamp(cos(diff), 0.0, 1.0) if abs(diff) < 1.3 else 0.0
		v = fwd * want.length() * f
	else:
		v = Vector3.ZERO
	return v

func _turn_foot(delta: float) -> void:
	if want.length() > 0.1:
		heading = lerp_angle(heading, atan2(want.x, want.z), min(1.0, (5.0 if flying else 12.0) * delta))

func _integrate_script(delta: float) -> void:
	var sep = Vector3.ZERO
	for o in Game.contacts(self):
		if o == self or not is_instance_valid(o) or not o.alive or o.flying != flying or o.garrison >= 0:
			continue
		var dv = Vector3(position.x - o.position.x, 0, position.z - o.position.z)
		var dist = dv.length()
		var minsep: float = (radius + o.radius) * (1.2 if flying else (1.0 if is_vehicle and o.is_vehicle else 0.85))
		if dist < minsep:
			if dist < 0.01:
				# Zwei deckungsgleiche Einheiten weichen in entgegengesetzte Richtungen aus.
				dv = Vector3(0.01, 0, 0) if Game.nid(self) < Game.nid(o) else Vector3(-0.01, 0, 0)
				dist = 0.01
			var weight := 1.0
			if (not flying and not naval and o.owner_id == owner_id and want.length_squared() > 0.1
					and order in ["move", "attackmove", "guard"] and o.order in ["move", "attackmove", "guard"]):
				# Bei gleichzeitiger Einfahrt weicht einer stärker aus, auch auf beiden LAN-Rechnern gleich.
				weight = 0.2 if Game.nid(self) < Game.nid(o) else 1.2
			if Game.time < _close_pass_until and o.owner_id == owner_id and dist > minsep * 0.55:
				# Beim Umfahren darf der äußere Sicherheitsabstand kurz kleiner werden.
				weight = minf(weight, 0.2)
			sep += dv / dist * (minsep - dist) * weight
	_slope()
	var v: Vector3
	if is_vehicle and not flying:
		v = _steer(delta)
		v += sep * 3.0
	else:
		_turn_foot(delta)
		v = want + sep * 3.0
	# Auch im Stand belegte Zellen prüfen, etwa nach einem Neubau.
	# Ein frischer Einschlag kann den Boden unter einer stehenden Einheit absenken.
	if not is_vehicle and not flying and not naval and v == Vector3.ZERO and position == _ground_sample \
			and (Game.terrain.craters.version==0 or is_equal_approx(position.y,Game.terrain.ground_y(position.x,position.z))):
		if Game.is_free(Game.world_to_cell(position)):
			speed_now = 0.0
			var facing := Basis(Vector3.UP,heading)
			if transform.basis != facing:
				transform = Transform3D(facing,position)
			return
	var np = position + v * delta
	if not flying:
		var cur_c = Game.world_to_cell(position)
		if not Game.is_free(cur_c, naval):
			var fc = Game.nearest_free(cur_c, 14, naval)
			var tgt = Game.cell_center(fc)
			np = position + Vector3(tgt.x - position.x, 0, tgt.z - position.z).normalized() * 6.0 * delta
		elif crusher() and Veg.knock(Game.world_to_cell(np), np - position):
			pass   # schwere Fahrzeuge walzen Bäume um und fahren weiter
		elif not Game.is_free(Game.world_to_cell(np), naval):
			var npx = Vector3(np.x, position.y, position.z)
			var npz = Vector3(position.x, position.y, np.z)
			if Game.is_free(Game.world_to_cell(npx), naval):
				np = npx
			elif Game.is_free(Game.world_to_cell(npz), naval):
				np = npz
			else:
				np = position
	np.x = clamp(np.x, -Game.HALF + 8.0, Game.HALF - 8.0)
	np.z = clamp(np.z, -Game.HALF + 8.0, Game.HALF - 8.0)
	np.y = Game.terrain.ground_y(np.x, np.z)
	speed_now = Game.flat_dist(np, position) / max(delta, 0.0001)
	_apply_position(np)

func _apply_position(np: Vector3) -> void:
	if not is_vehicle and not flying and not naval:
		# Einmal statt zweimal alle untergeordneten Körperteile aktualisieren.
		_ground_sample = np
		_pose_heading = heading
		var pose := Transform3D(Basis(Vector3.UP, heading), np)
		if transform != pose:
			transform = pose
	elif position != np:
		if is_vehicle and crusher() and Game.terrain.battle != null:
			Game.terrain.battle.fences.crush(np,np-position)
		position = np

# Regel steht auch in native/tick.h (siehe _physics_process).
func _animate(delta: float) -> void:
	_anim_t += delta
	if _shown_upgrades != upgrades.size() and visible:
		_shown_upgrades = upgrades.size()
		UpgradeVisuals.show_on(self)
	if not is_vehicle and not flying and not naval:
		_animate_foot(delta+_anim_rest)
		_anim_rest = 0.0
		return
	# Staubfahne hinter fahrenden Bodenfahrzeugen
	if naval and visible:
		# Heckwelle: Ringe auf dem Wasser hinter fahrenden Schiffen
		if speed_now > 1.2:
			_dust_t -= delta
			if _dust_t <= 0.0:
				var pace := clampf(speed_now / maxf(float(def["speed"]), 1.0), 0.0, 1.0)
				_dust_t = lerpf(0.68, 0.32, pace)
				var stern: Vector3 = position - Vector3(sin(heading), 0, cos(heading)) * radius * 1.1
				FX.ring(stern, Color(0.88, 0.94, 0.96, lerpf(0.14, 0.47, pace)), radius * lerpf(0.48, 0.92, pace), 1.23)
	if is_vehicle and not flying and not naval and speed_now > 1.2 and visible and not model.has("field_drive"):
		_dust_t -= delta
		if _dust_t <= 0.0:
			_dust_t = 0.32
			FX.dust(position - Vector3(sin(heading), 0, cos(heading)) * 1.8 + Vector3(0, 0.15, 0), 0.4)
	if is_vehicle and not flying and not naval and not def["bike"] and visible and not model.has("field_drive"):
		# Abgas: beim Anfahren ein dunkler Dieselstoß, während der Fahrt leichter Rauch (nur Optik)
		var moving: bool = speed_now > 0.6
		var pipe: Vector3 = position - Vector3(sin(heading), 0, cos(heading)) * radius * 0.9 + Vector3(0, body.position.y + float(model["height"]) * 0.38 * float(def["scale"]), 0)
		if moving and _parked_t > 1.2:
			FX.exhaust(pipe, true)
			_exhaust_t = 0.5
		_parked_t = 0.0 if moving else _parked_t + delta
		if moving:
			_exhaust_t -= delta
			if _exhaust_t <= 0.0:
				_exhaust_t = randf_range(0.35, 0.55)
				FX.exhaust(pipe, false)
	var fwd = Vector3(sin(heading), 0, cos(heading))
	if naval:
		# Seegang: Stampfen und Rollen, schneller bei Fahrt
		var rough = 0.02 + 0.015 * clamp(speed_now / max(float(def["speed"]), 1.0), 0.0, 1.0)
		var pitch = sin(_anim_t * 1.3) * rough * 2.0 - clamp(speed_now / max(float(def["speed"]), 1.0), 0.0, 1.0) * 0.025
		var roll = sin(_anim_t * 0.9 + 1.0) * rough * 2.4
		transform.basis = Basis(Vector3.UP, heading) * Basis.from_euler(Vector3(pitch, 0, roll))
		var dive = -0.55 if (def["submerged"] and stealthed) else 0.0
		body.position.y = lerp(body.position.y, dive + sin(_anim_t * 1.1) * 0.06, min(1.0, 2.0 * delta))
		if visible and model.has("anims"):
			ShipsScript.play(model["anims"], delta, Game.time)
		if visible and model.get("spin") != null:
			model["spin"].rotation.y += delta * 2.2
	elif is_vehicle and not flying:
		var n := _surface_normal
		if n == Vector3.ZERO:
			n = Game.terrain.normal_at(position.x, position.z)
		_surface_normal = Vector3.ZERO
		if model.has("hull_motion"):
			var contact: Vector4 = Game.terrain.craters.support(Game.terrain,position,heading,model.hull_motion._track,body.scale.x)
			if contact.y>0.0:
				n = Vector3(contact.x,contact.y,contact.z)
			var soil = model.field_drive.contact
			var lean: Vector2 = soil.step(self,model.hull_motion._track,delta)
			if lean!=Vector2.ZERO:
				n = (n+Vector3(fwd.z,0,-fwd.x)*lean.x+fwd*lean.y).normalized()
			var height: float = contact.w-soil.depth()
			if body.position.y!=height:
				body.position.y = height
		elif Game.terrain.furrows.active():
			var bed: Vector3 = Game.terrain.furrows.support(self)
			body.position.y = lerpf(body.position.y,-bed.x,1.0-exp(-delta*14.0))
			n = (n+Vector3(fwd.z,0,-fwd.x)*bed.z).normalized()
		if def["bike"]:
			# Einspurer kippt nicht mit dem Seitenhang, er hält sich selbst aufrecht
			var side := Vector3(fwd.z, 0, -fwd.x)
			n = (n - side * n.dot(side)).normalized()
		tilt_n = tilt_n.lerp(n, min(1.0, 6.0 * delta)).normalized()
		var f = (fwd - tilt_n * fwd.dot(tilt_n)).normalized()
		transform.basis = Basis(tilt_n.cross(f).normalized(), tilt_n, f)
		_animate_chassis(delta)
		if speed_now>0.65 and floori(_anim_t*16.0)!=floori((_anim_t-delta)*16.0):
			Game.terrain.furrows.cross(self)
		if visible and model.has("field_drive"):
			model.field_drive.trails(self,delta)
		if model.has("field_drive"):
			model.field_drive.contact.print_tracks(self,model.hull_motion._track)
		if visible:
			_lay_marks(delta)
		if turret != null and target == null and burst_left == 0:
			_idle_turret_t += delta
			if _idle_turret_t > 2.5:
				turret.rotation.y = rotate_toward(turret.rotation.y, 0.0, 1.6 * delta)
		else:
			_idle_turret_t = 0.0
	elif flying:
		transform.basis = Basis(Vector3.UP, heading)
	if flying:
		var target_h = (13.0 if fixed_wing else (9.0 if weapon != null else 6.0)) + sin(_anim_t * 1.3) * 0.3
		if int(def["transport"]) > 0:
			target_h = lerpf(target_h, float(def["ground_h"]), smoothstep(0.0, 1.0, land_t / Transport.LAND_TIME))
		_fly_cur = lerp(_fly_cur, target_h, min(1.0, (4.0 if land_t > 0.0 else 1.5) * delta))
		body.position.y = _fly_cur
		var cruise := clampf(speed_now/maxf(1.0,def.speed),0.0,1.0)
		var pitch_goal: float = -0.054*absf(_bank)*cruise if fixed_wing else 0.17*cruise
		body.rotation.x = lerpf(body.rotation.x,pitch_goal,1.0-exp(-4.6*delta))
		if fixed_wing:
			body.rotation.z = lerpf(body.rotation.z, -_bank * 0.7*cruise,1.0-exp(-5.0*delta))
			var prop = model.get("prop")
			if prop:
				prop.rotation.z += 45.0 * delta
		else:
			var turn_rate := angle_difference(_previous_visual_heading, heading) / maxf(delta, 0.001)
			body.rotation.z = lerpf(body.rotation.z, clampf(-turn_rate * 0.075, -0.27, 0.27), minf(1.0, 4.0 * delta))
			_previous_visual_heading = heading
		_air_effects(delta)
		var rots: Array = model.get("rotors", [])
		var rot: Node3D = model["rotor"]
		if not rots.is_empty():
			# jeder Rotor dreht um seine eigene Achse, benachbarte gegenläufig
			for ri in rots.size():
				(rots[ri] as Node3D).rotation.y += (32.0 if ri % 2 == 0 else -32.0) * delta
		elif rot:
			rot.rotation.y += 28.0 * delta
		var tr = model.get("tail_rotor")
		if tr:
			tr.rotation.x += 30.0 * delta

# Regel steht auch in native/tick.h (siehe _physics_process).
func _animate_foot(delta: float) -> void:
	var ap := _foot_player
	var low: bool = pinned or (suppress>0.0 and Game.field_cover.enabled and not Game.Tactics.off and def.model in ["inf","inf_at"] and not def.hero and
			(cover_goal.is_finite() or Game.terrain.craters.depth(Game.terrain,position)>=0.20))
	if _infantry_detail != null and visible and not _infantry_detail.visible:
		_infantry_detail.react(delta,clampf(speed_now/maxf(0.1,def.speed),0,1),
			pinned or Game.time-_last_fire_t<0.65,Game.time-last_hit_t<0.13)
	if ap != null:
		# Animierter Soldat: Gehen, Schießen oder Stehen
		var firing := Game.time - _last_fire_t < 0.5 and _has_shoot
		var hurt: bool = _infantry_detail != null and hp <= max_hp * 0.35
		var treating: bool = Game.time < treating_until and not firing and speed_now <= 0.4 and not is_instance_valid(target)
		var diving: bool = Game.time>=_dive_at and Game.time - _dive_at < 1.6 and ap.has_animation(&"field/Dive")
		var bracing: bool = Game.time>=_brace_at and Game.time-_brace_at<1.05 and not firing
		if diving and (speed_now > 0.4 or firing or cover_goal.is_finite()):
			_dive_at = -99.0
			diving = false
		if _infantry_detail != null and _infantry_detail.visible:
			# Aus der Ferne nur bei einer Änderung an den AnimationPlayer gehen.
			var state := int(low)+(2 if speed_now > 0.4 else 0)+(4 if firing else 0)+8*int(hurt)+16*int(diving)+32*int(treating)
			state += 64*int(bracing)+128*int(rescue!=null)
			if rescue!=null and rescue.pose(self)==&"LowWalk":
				state += 512
			if Game.time<maxf(_dive_at,_brace_at):
				state += 256
			# Im Gehen zeigt die Figur den Gang, ein neuer Schuss zählt dann nicht.
			if state == _foot_state and (state & 6 != 4 or _last_animated_shot == _last_fire_t):
				if state & 2 and speed_now != _foot_speed:
					_foot_speed = speed_now
					ap.speed_scale = clampf(speed_now/_foot_stride,0.55,2.2)
				return
			_foot_state = state
			_foot_speed = speed_now
		else:
			_foot_state = -1
		var want_anim: StringName = &"Idle"
		if rescue!=null:
			want_anim = rescue.pose(self)
		elif diving:
			want_anim = &"field/Dive"
		elif bracing:
			want_anim = &"LowWalk" if speed_now>0.4 else &"field/Brace"
		elif treating:
			want_anim = &"field/Aid"
		elif hurt and not firing and not pinned:
			want_anim = &"field/Limp" if speed_now > 0.4 else &"field/Wounded"
		elif low and ap.has_animation(&"Crouch"):
			want_anim = &"LowWalk" if speed_now > 0.4 else &"Crouch"
			if firing and speed_now <= 0.4 and ap.has_animation(&"CoverShot"):
				want_anim = &"CoverShot"
		elif speed_now > 0.4:
			want_anim = &"Walk"
		elif firing:
			want_anim = &"Shoot"
		var shot := want_anim in [&"Shoot",&"CoverShot"]
		if ap.current_animation != want_anim:
			var far: bool = _infantry_detail != null and _infantry_detail.visible
			var walking := ap.current_animation in [&"Walk",&"LowWalk"] and want_anim in [&"Walk",&"LowWalk"]
			var at: float = _infantry_detail.clip_time() if far else ap.current_animation_position
			var phase := at/maxf(ap.current_animation_length,0.001) if walking else 0.0
			ap.play(want_anim,0.06 if shot or diving or bracing else 0.19)
			var start := -1.0
			var pose := true
			if want_anim==&"field/Brace":
				start = Game.time-_brace_at
			elif want_anim==&"field/Dive":
				start = Game.time-_dive_at
			elif not shot:
				pose = false
				start = phase*ap.current_animation_length if walking else fposmod(_anim_t, maxf(ap.current_animation_length, 0.001))
			elif _last_animated_shot == _last_fire_t:
				start = Game.time-_last_fire_t
			if start >= 0.0:
				if far:
					_infantry_detail.begin_at(start)
				else:
					ap.seek(start,pose)
		var pace := 1.0
		if want_anim in [&"Walk",&"LowWalk",&"field/Limp",&"field/Pull"]:
			var stride := 0.888 if want_anim in [&"LowWalk",&"field/Pull"] else (1.136 if def.model=="worker" else (1.204 if def.model=="inf_at" else 1.292))
			_foot_stride = maxf(0.1,stride*body.scale.x*1.3)
			pace = clampf(speed_now/_foot_stride,0.55,2.2)
		if ap.speed_scale != pace:
			ap.speed_scale = pace
		if shot and _last_animated_shot != _last_fire_t:
			_last_animated_shot = _last_fire_t
			if ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL and ap.has_meta("formation"):
				ap.get_meta("formation").restart_shot()
			else:
				ap.seek(0.0, true)
	else:
		body.position.y = abs(sin(_anim_t * 9.0)) * 0.1 if speed_now > 0.4 else 0.0

## Abwind unter Helis und Wirbelfäden an den Flügelspitzen hart kurvender Flugzeuge (nur Optik).
var _wash_t := 0.0
var _vapor: Array = []
static var _wing_tips := {}   # Einheitentyp -> [linke, rechte Flügelspitze] im Rumpf-Koordinatensystem
func _air_effects(delta: float) -> void:
	if fixed_wing:
		var hard: bool = visible and absf(_bank) > 0.45 and speed_now > float(def["speed"]) * 0.5
		if hard and _vapor.is_empty():
			for tip in _find_wing_tips():
				_vapor.append(FX.wing_vapor(body, tip))
		for v in _vapor:
			if v.emitting != hard:
				v.emitting = hard
		return
	if not visible:
		return
	_wash_t -= delta
	if _wash_t <= 0.0:
		_wash_t = randf_range(0.2, 0.28)
		# im Schwebeflug drückt der Rotor am stärksten auf eine Stelle
		var pace: float = clampf(speed_now / maxf(float(def["speed"]), 1.0), 0.0, 1.0)
		FX.downwash(position, radius * 0.75, 1.0 - 0.6 * pace)

func _find_wing_tips() -> Array:
	var key := String(def["id"])
	if _wing_tips.has(key):
		return _wing_tips[key]
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var inv: Transform3D = body.global_transform.affine_inverse()
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = inv * mi.global_transform
		for v in mi.mesh.get_faces():
			var q: Vector3 = xf * v
			if q.x < lo.x:
				lo = q
			if q.x > hi.x:
				hi = q
	_wing_tips[key] = [lo, hi]
	return _wing_tips[key]

## Frischer Abrieb über dem Gelände und den bleibenden Kettenspuren.
var _mark_d := 0.0
func _lay_marks(delta: float) -> void:
	if naval or speed_now < 0.3:
		return
	_mark_d += speed_now * delta
	if _mark_d < 0.7:
		return
	_mark_d = 0.0
	if OS.get_cmdline_user_args().has("--nomarks"):
		return
	var tm = load("res://scripts/trail_marks.gd").get_or_make()
	if tm == null:
		return
	var sc: float = body.scale.x
	var belt = model.get("track_belt")
	var tracked: bool = belt != null or model.get("track_visual") != null
	var off: float
	var w: float
	if belt != null:
		off = belt.half_w * sc
		w = belt.belt_w * sc * 0.9
	elif tracked:
		off = 1.3 * sc
		w = 0.55 * sc
	else:
		off = radius * 0.5
		w = 0.3 * sc
	var right: Vector3 = transform.basis.x.normalized()
	var back: Vector3 = -transform.basis.z.normalized() * float(radius) * 0.6
	if def["bike"]:
		tm.add(position + back, heading, 0.22 * sc, false)
		return
	var track = model.get("track_visual",belt)
	if track!=null and model.has("field_drive") and not track.springs.is_empty():
		var drive = model.field_drive
		for i in 2:
			if track.damage_stage==2 and track.damage_side==i:
				continue
			var spring = track.springs[i]
			var patch: Vector3 = track.to_global(Vector3(spring.x,spring.travel[0],spring.stations[0]))
			tm.add(patch,heading,w,true,drive.ground_wet>0.28 and drive.snow<=0.28)
		return
	for sgn in [-1.0, 1.0]:
		tm.add(position + right * off * sgn + back, heading, w, tracked)

func _animate_chassis(delta: float) -> void:
	if armor_impacts!=null and (hp>=max_hp or (armor_impacts.broken and hp>=max_hp*0.70)):
		_repair_armor()
	if visible and model.has("pennant"):
		var wind := clampf(speed_now / maxf(1.0,def.speed),0.0,1.0)
		var band := roundi(wind*12.0)
		if model.get("wind_band",-1) != band:
			model.wind_band = band
			if DisplayServer.get_name() != "headless":
				model.pennant.set_instance_shader_parameter("pace",band/12.0)
	if (_damage_stage > 0 and hp >= max_hp * (0.25 if _damage_stage == 2 else 0.5)
			or _damage_stage == 0 and hp < max_hp * 0.5 and hp > 0.0):
		_update_damage_fx()   # repariert oder beschädigt geladen
	var chassis: Node3D = model.get("chassis", body)
	var hull = model.get("hull_motion")
	if hull==null:
		var impulse := clampf((speed_now - _previous_visual_speed) * 0.055, -0.2, 0.2)
		_previous_visual_speed = speed_now
		_suspension_velocity += impulse
		_suspension_velocity -= _suspension_pitch * 48.0 * delta
		_suspension_velocity *= exp(-7.5 * delta)
		_suspension_pitch = clampf(_suspension_pitch + _suspension_velocity * delta, -0.065, 0.065)
		chassis.rotation.x = _suspension_pitch
	if def["bike"] or def["offroad"] or model.has("steer"):
		var turn_rate := angle_difference(_steer_heading, heading) / maxf(delta, 0.001)
		_steer_heading = heading
		if absf(turn_rate) > 20.0:
			turn_rate = 0.0   # erstes Bild oder Sprung (Aufstellung)
		var pace := clampf(speed_now / maxf(float(def["speed"]), 1.0), 0.0, 1.0)
		if model.has("steer"):
			var steer := clampf(atan2(turn_rate*2.3,maxf(speed_now,2.0)),-0.45,0.45)
			_wheel_angle = lerpf(_wheel_angle,steer,1.0-exp(-10.0*delta))
			for wheel in model.steer:
				wheel.rotation.y = _wheel_angle
		var want_lean: float
		if def["bike"]:
			# legt sich in die Kurve: je schneller und enger, desto tiefer
			want_lean = clampf(-turn_rate * speed_now * 0.02, -0.5, 0.5)
		else:
			# weiche Langhubfederung: der Aufbau wankt nach außen
			want_lean = clampf(turn_rate * pace * 0.05, -0.09, 0.09)
		_lean = lerpf(_lean, want_lean, minf(1.0, 5.0 * delta))
		chassis.rotation.z = _lean
		if def["offroad"] or def["bike"]:
			# Bodenwellen: leichtes Wippen bei Fahrt
			var amp := 0.035 if def["offroad"] else 0.018
			chassis.position.y = (sin(_anim_t * 9.0) * 0.52 + sin(_anim_t * 14.3 + 1.7) * 0.28) * amp * pace
	var wheels: Array = model.get("wheels", [])
	if visible and not wheels.is_empty():
		var sc: float = body.scale.x
		for w in wheels:
			var pivot: Node3D = w[0]
			pivot.rotation.x = wrapf(pivot.rotation.x + speed_now*delta/maxf(float(w[1])*sc,0.05),-PI,PI)
	var tracks = model.get("track_visual")
	var belt = model.get("track_belt")
	if tracks == null and belt == null and not model.has("field_drive"):
		return
	var camera: Camera3D = Game.cam.cam
	var near_camera := visible and camera.global_position.distance_squared_to(global_position) < 110.0 * 110.0
	var ground = Game.terrain if near_camera and model.has("field_drive") and model.field_drive._render else null
	if tracks != null:
		tracks.advance(delta,speed_now*delta/body.scale.x,near_camera,heading,ground)
	if belt != null and visible:
		belt.advance(speed_now*delta/body.scale.x,heading,delta,near_camera,ground)
	if hull!=null:
		hull.step(speed_now,heading,delta,ground!=null)
	if model.has("field_drive"):
		model.field_drive.step(self,delta,near_camera)

# ---------------------------------------------------------------- Schaden

func _repair_armor() -> void:
	armor_impacts.repair(self)
	if hp>=max_hp:
		armor_impacts = null

func take_damage(amount: float, attacker_pid: int, attacker) -> void:
	if not alive:
		return
	if not target_marks.is_empty() and marked_for(attacker_pid):
		amount *= 1.0 + Heroes.MARK_BONUS
	if shield > 0.0:
		var absorbed = min(shield, amount)
		shield -= absorbed
		amount -= absorbed
		_shield_flash()
		if Game.time > _shield_fx_t:
			_shield_fx_t = Game.time + 0.4
			FX.sparkle(aim_point(), Color(0.4, 0.85, 1.0))
	if amount>0.0 and armor_impacts!=null and hp>=max_hp:
		_repair_armor()
	hp -= amount
	if (_infantry_detail != null and hp > 0 and amount > 0 and garrison < 0 and carrier == null
			and speed_now <= 0.4 and Game.time - _dive_at > 3.0 and Game.time - _last_fire_t >= 0.5
			and (last_hit_type in ["shell","artillery","bomb"] or (pinned and amount >= max_hp*0.12))):
		_dive_at = Game.time
	last_hit_t = Game.time
	if amount > 0.0:
		if _infantry_detail!=null and visible and Game.time>=_hit_flash_t and Game.is_visible_cell(position):
			var away := Vector3.ZERO
			if is_instance_valid(attacker) and attacker is Node3D:
				away = position-attacker.position
				away.y = 0
				away = away.normalized()
			if hp>0:
				_infantry_detail.flinch(global_basis.inverse()*away,amount/max_hp)
			if garrison<0 and carrier==null and last_hit_type in ["bullet","gatling","shell","artillery"]:
				FX.ground_hit(position,away,amount/max_hp)
		_hit_flash(amount / max_hp)
	if is_vehicle and not flying:
		if amount>0.0 and model.has("hull_motion"):
			if armor_impacts==null:
				armor_impacts = load("res://scripts/armor_impacts.gd").new()
			armor_impacts.hit(self,attacker,amount/max_hp)
		if _damage_stage == 0 and hp < max_hp * 0.5 and def.model in Game.Squad.TANKS:
			_track_side = int((attacker.position-position).dot(basis.x)>=0.0) if is_instance_valid(attacker) and attacker is Node3D else 1
		_update_damage_fx()
	Game.on_damaged(self, attacker_pid)
	# Bei Beschuss sofort neu suchen. Reichweite, Tarnung und Zielwahl
	# bleiben bei der regulären Wachlogik, laufende Befehle haben Vorrang.
	if order == "guard" and target == null and Game.enemies(owner_id,attacker_pid):
		scan_t = 0.0
	if weapon != null and (order == "idle" or (order == "attackmove" and target == null)) and attacker != null and is_instance_valid(attacker) and can_target(attacker):
		target = attacker
	if hp <= 0.0:
		die(attacker_pid, attacker)

## Kurzes helles Aufblitzen bei Treffern, damit man sieht, wer gerade getroffen wird.
static var _flash_mat: StandardMaterial3D
var _hit_flash_t := 0.0
static var _heavy_flash: StandardMaterial3D
func _hit_flash(fraction: float) -> void:
	if not visible or Game.time < _hit_flash_t:
		return
	_hit_flash_t = Game.time + 0.25
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_mat.albedo_color = Color(1.0, 0.9, 0.75, 0.26)
		_heavy_flash = _flash_mat.duplicate()
		_heavy_flash.albedo_color = Color(1.0, 0.56, 0.24, 0.55)
	var heavy := fraction >= 0.12
	var fm := _heavy_flash if heavy else _flash_mat
	# Aus der Ferne ist nur das zusammengefasste Modell zu sehen, die Einzelteile sind ausgeblendet.
	var meshes: Array = [_infantry_detail] if _infantry_detail != null and _infantry_detail.visible \
			else body.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		mi.material_overlay = fm
	var off := func():   # nur lokale Werte: die Einheit kann bis dahin gefallen sein
		for mi in meshes:
			if is_instance_valid(mi) and mi.material_overlay == fm:
				mi.material_overlay = null
	get_tree().create_timer(0.11 if heavy else 0.06, false).timeout.connect(off)

## Beschädigte Fahrzeuge qualmen unter 50 % und brennen unter 25 %, repariert verschwindet beides.
func _update_damage_fx() -> void:
	var stage := 0
	if hp < max_hp * 0.25 and (hp > 0.0 or def.model in Game.Squad.TANKS):
		stage = 2
	elif hp > 0.0 and hp < max_hp * 0.5:
		stage = 1
	if stage == _damage_stage:
		return
	_damage_stage = stage
	if def.model in Game.Squad.TANKS:
		var track = model.get("track_visual",model.get("track_belt"))
		if track!=null:
			track.set_damage(stage,_track_side)
		if model.has("panels") and DisplayServer.get_name()!="headless" and preload("res://scripts/art_surfaces.gd").active():
			for i in model.panels.size():
				var scar: bool = i==_track_side and (armor_impacts==null or armor_impacts.marks.has(i))
				model.panels[i].set_instance_shader_parameter("battle_scars",stage*0.5 if scar else 0.0)
	for p in _damage_fx:
		if is_instance_valid(p):
			p.queue_free()
	_damage_fx.clear()
	if stage == 0 or hp<=0 or not visible:
		return
	var top := Vector3(0, float(model.get("height", 2.0)) * 0.7, -0.3 * float(def["scale"]))
	if def.model in Game.Squad.TANKS:
		# Aus dem Motorraum. In die Gesamthöhe fließen auch Antennen ein.
		top = Vector3(0.68 if _track_side else -0.68,1.52 if def.model=="heavy_tank" else 1.19,-1.34)
	var mount: Node3D = model.get("hull_motion",body)
	var smoke: GPUParticles3D = FX.smoke_column(mount,top,stage==2)
	smoke.amount = 10 if stage == 1 else 16
	smoke.lifetime = 2.5
	_damage_fx.append(smoke)
	if stage == 2:
		_damage_fx.append(FX.flame(mount,top,0.35*float(def["scale"]),false))

## Schattenfront: Wrackteile verbauen (sichtbare Zusatzpanzerung).
func add_salvage() -> void:
	if not def["salvage"] or salvage >= 3:
		return
	salvage += 1
	max_hp *= 1.1
	hp = min(max_hp, hp + max_hp * 0.25)
	var m = Models.mat(Color(0.32, 0.27, 0.22), 0.6, 0.75)
	var s = salvage
	var mount: Node3D = model.get("hull_motion",body)
	Models.box(mount, Vector3(0.7, 0.5, 1.4), Vector3(-1.05 if s % 2 == 1 else 1.05, 1.0, -0.4 + s * 0.3), m, Vector3(0.1 * s, 0.2, 0.15))
	if s == 3:
		Models.box(mount, Vector3(1.8, 0.12, 0.6), Vector3(0, 1.0, 2.2), m, Vector3(-0.4, 0, 0))
	FX.weld(aim_point())
	if owner_id == Game.human:
		Game.notify_player(owner_id, "%s hat Wrackteile verbaut (Stufe %d/3)." % [def["name"], salvage], Color(0.95, 0.75, 0.4))

## Kommt schon als Veteran aus dem Gebäude (Generalsfähigkeit). Ohne Meldung und Effekt, sonst piept jeder Rekrut.
func start_as_veteran() -> void:
	if rank > 0:
		return
	rank = 1
	xp = maxf(xp, maxf(float(def["cost"]), 100.0))
	max_hp *= 1.1
	hp = max_hp

func gain_xp(amount: float) -> void:
	if def["faction"] == "red":
		amount *= 1.5
	xp += amount
	var base: float = max(def["cost"], 100)
	var thresholds = [base * 1.0, base * 3.0, base * 6.0]
	var r = 0
	for th in thresholds:
		if xp >= th:
			r += 1
	if r > rank:
		rank = r
		max_hp *= 1.1
		hp = min(max_hp, hp + max_hp * 0.3)
		if owner_id == Game.human:
			FX.sparkle(position + Vector3(0, 2, 0), Color(1, 0.85, 0.2))
			Game.notify_player(owner_id, "%s ist jetzt %s." % [def["name"], Defs.RANK_NAMES[rank]], Color(1, 0.85, 0.3))

func die(killer_pid: int, killer) -> void:
	if not alive:
		return
	if rescue!=null:
		rescue.release()
	alive = false
	set_selected(false)
	Game.remove_object(self)
	Transport.on_carrier_lost(self, killer_pid, killer)
	Game.on_killed(self, killer_pid, killer)
	if def["hero"] and not Game.spectator:
		if owner_id == Game.human:
			Game.notify("%s ist gefallen. In der Kaserne lässt sich ein neuer Einsatz vorbereiten." % def["name"], Color(1, 0.45, 0.35))
		elif Game.allied(owner_id, Game.human):
			Game.notify("Verbündeter Held %s ist gefallen." % def["name"], Color(1, 0.7, 0.35))
		elif Game.enemies(owner_id, Game.human):
			Game.notify("Feindlicher Held %s ist gefallen!" % def["name"], Color(0.7, 1.0, 0.6))
	var ap = aim_point()
	if is_vehicle:
		var size: float = (1.3 if not flying else 1.5) * float(def["scale"])
		FX.explosion(ap, size, false, def.faction, false)
		var detailed: bool = model.has("hull_motion") and carrier==null and visible and Game.is_visible_cell(ap) \
			and DisplayServer.get_name()!="headless" and Game.cam!=null \
			and Game.cam.cam.global_position.distance_squared_to(position)<87.0*87.0 \
			and get_tree().get_node_count_in_group("hot_wreck")<Debris.MAX_FIRES
		if not detailed:
			if visible and Game.is_visible_cell(ap) and model.has("panels"):
				var side := int(get_meta("nid", 0)) % 2
				_shed_panel(model.panels[side], side * 2 - 1, float(def.scale))
			_throw_chunks(ap)
			_throw_turret()
		if not flying and not naval and not def.bike and carrier==null:
			Game.field_cover.register_wreck(position)
			if def.model in Game.Squad.TANKS:
				preload("res://scripts/tank_crew.gd").evacuate(self)
		_make_wreck(killer,detailed)
	else:
		FX.impact(ap, Color(0.8, 0.2, 0.15))
		var blast := false
		if killer != null and is_instance_valid(killer) and killer.get("weapon") != null:
			blast = float(killer.weapon.get("splash", 0.0)) > 0.0 or String(killer.weapon.get("type", "")) in ["artillery", "bomb", "shell"]
		if last_hit_type == "flame" and visible:
			_make_corpse_burnt()
		elif last_hit_type == "toxin" and visible:
			_make_corpse_toxic()
		else:
			_make_corpse(blast, ap - killer.position if blast else Vector3.ZERO)
	queue_free()

## Das abgerissene Seitenteil behält seinen Maßstab und landet neben dem Wrack.
static func _shed_panel(panel: MeshInstance3D, side: int, sc: float) -> void:
	panel.reparent(Game.fx_root, true)
	panel.add_to_group("loose_panel")
	panel.material_override = Models.mat(Color("#51483e"), 0.35, 0.79)
	var start := panel.global_position
	var rot := panel.global_rotation
	var outward := panel.global_basis.x.normalized() * side
	var end := start + (outward * 2.05 - panel.global_basis.z.normalized() * 0.6) * sc
	end.y = Game.terrain.ground_y(end.x, end.z) + 0.13 * sc
	var rest := Vector3(0, rot.y + 0.34 * side, -side * PI * 0.5)
	var flight := panel.create_tween()
	flight.tween_method(func(t: float):
		var p := start.lerp(end, t)
		p.y += 5.8 * sc * t * (1.0 - t)
		panel.global_position = p
		panel.global_rotation = rot.lerp(rest, t) + Vector3(0.45, 0, side * 1.1) * sin(t * PI)
	, 0.0, 1.0, 0.82)
	flight.tween_callback(func(): FX.dust(end, 0.7 * sc))
	flight.tween_property(panel, "position:y", end.y + 0.19 * sc, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flight.tween_property(panel, "position:y", end.y, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_interval(9.0)
	flight.tween_property(panel, "position:y", end.y - sc, 2.0)
	flight.tween_callback(panel.queue_free)

## Ein paar echte Blechteile fliegen aus der Explosion, prallen auf und bleiben liegen.
static var _chunk_mat: StandardMaterial3D
func _throw_chunks(at: Vector3) -> void:
	if not visible or not Game.is_visible_cell(at):
		return
	if _chunk_mat == null:
		_chunk_mat = StandardMaterial3D.new()
		_chunk_mat.albedo_color = Color(0.11, 0.095, 0.08)
		_chunk_mat.roughness = 0.85
		_chunk_mat.metallic = 0.4
	var sc := float(def["scale"])
	for i in 3 + randi() % 3:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(0.25, 0.7), randf_range(0.06, 0.18), randf_range(0.25, 0.6)) * sc
		mi.mesh = bm
		mi.material_override = _chunk_mat
		Game.fx_root.add_child(mi)
		mi.global_position = at
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var land := at + dir * randf_range(2.0, 6.0) * sc
		land.y = Game.terrain.ground_y(land.x, land.z) + 0.05
		var peak := randf_range(2.5, 6.0) * sc
		var spin := Vector3(randf_range(-12, 12), randf_range(-8, 8), randf_range(-12, 12))
		var dur := randf_range(0.7, 1.1)
		var fly := func(t: float):
			if not is_instance_valid(mi):
				return
			var p := at.lerp(land, t)
			p.y = lerpf(at.y, land.y, t) + peak * 4.0 * t * (1.0 - t)
			mi.global_position = p
			mi.rotation = spin * t
		var tw := mi.create_tween()
		tw.tween_method(fly, 0.0, 1.0, dur)
		tw.tween_property(mi, "rotation", Vector3(0, randf() * TAU, 0), 0.12)
		tw.tween_interval(randf_range(8.0, 12.0))
		tw.tween_property(mi, "position:y", -1.0, 3.0).as_relative()
		tw.tween_callback(mi.queue_free)

## Generals-Art: der Turm fliegt bei der Zerstörung trudelnd davon und schlägt neben dem Wrack auf.
func _throw_turret() -> void:
	if turret == null or not is_instance_valid(turret) or flying or not visible or def["bike"]:
		return
	if randf() > 0.6:
		return
	var gt := turret.global_transform
	turret.get_parent().remove_child(turret)
	Game.fx_root.add_child(turret)
	turret.global_transform = gt
	var start := gt.origin
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.5, 3.5) * float(def["scale"])
	var land := start + side
	land.y = Game.terrain.ground_y(land.x, land.z) + 0.3
	var peak := maxf(start.y, land.y) + randf_range(3.0, 5.5) * float(def["scale"])
	var dur := 0.9
	var spin := Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
	var rot0 := turret.rotation
	var part := turret
	var fly := func(t: float):
		if not is_instance_valid(part):
			return
		var p := start.lerp(land, t)
		p.y = lerpf(start.y, land.y, t) + (peak - maxf(start.y, land.y)) * 4.0 * t * (1.0 - t)
		part.global_position = p
		part.rotation = rot0 + spin * t * 0.5
	var tw := part.create_tween()
	tw.tween_method(fly, 0.0, 1.0, dur)
	var dust_size := 1.2 * float(def["scale"])
	tw.tween_callback(func(): FX.dust(land, dust_size))   # nichts vom Fahrzeug selbst: es ist dann schon gelöscht
	tw.tween_interval(10.0)
	tw.tween_property(part, "position:y", -2.5, 4.0).as_relative()
	tw.tween_callback(part.queue_free)
	turret = null

func _make_wreck(killer,detailed: bool) -> void:
	var b = body
	var sustained: bool = visible and Game.is_visible_cell(position) and not naval and not def.bike \
		and get_tree().get_node_count_in_group("hot_wreck") < Debris.MAX_FIRES
	var gt = b.global_transform
	remove_child(b)
	Game.fx_root.add_child(b)
	b.global_transform = gt
	if sustained:
		b.add_to_group("hot_wreck")
	# Verkohlt statt schwarz: Form und Bemalung bleiben schwach erkennbar, einzelne Teile glühen nach
	var ember := ShaderMaterial.new()
	ember.shader = preload("res://shaders/wreck_steel.gdshader") if detailed else preload("res://shaders/cooling_metal.gdshader")
	ember.set_shader_parameter("ash", preload("res://scripts/bld_wreck.gd")._soot_tex())
	var offset := Vector3.ZERO
	if detailed:
		var wreck = load("res://scripts/tank_wreck.gd").new()
		offset = wreck.setup(self,killer,ember)
	else:
		_char(b, ember)
	var cool := b.create_tween()
	cool.tween_method(func(t: float): ember.set_shader_parameter("heat", t), 1.0, 0.0, Debris.BURN_TIME if sustained else 11.0)
	if detailed:
		FX.scorch(b.global_position,4.5*float(def.scale))
	elif not flying and not def["bike"]:
		# Wucht der Explosion: Wrack hüpft kurz und bleibt schief liegen
		var jolt := b.create_tween()
		var rest_y: float = b.position.y
		jolt.tween_property(b, "position:y", rest_y + 0.5 * float(def["scale"]), 0.12).set_ease(Tween.EASE_OUT)
		jolt.parallel().tween_property(b, "rotation", b.rotation + Vector3(randf_range(-0.12, 0.12), randf_range(-0.25, 0.25), randf_range(-0.12, 0.12)), 0.3)
		jolt.tween_property(b, "position:y", rest_y - 0.08, 0.2).set_ease(Tween.EASE_IN)
		FX.scorch(b.global_position, 4.5 * float(def["scale"]))
	if def["bike"]:
		# Motorrad kippt zur Seite
		b.create_tween().tween_property(b, "rotation:z", 1.35 if randf() < 0.5 else -1.35, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var tw = b.create_tween()
	if flying:
		var rots: Array = model.get("rotors", []).duplicate()
		if model.get("rotor") != null:
			rots.append(model["rotor"])
		for v in _vapor:
			if is_instance_valid(v):
				v.emitting = false
		_crash_fall(tw, b, Vector3(sin(heading), 0.0, cos(heading)), maxf(speed_now, def["speed"] * 0.5),
			fixed_wing, float(def["scale"]), rots)
	elif Game.is_visible_cell(b.global_position):
		Debris.burn(b,1.0,sustained,offset)
	tw.tween_interval(Debris.BURN_TIME+Debris.COOL_TIME if sustained else 10.0)
	tw.tween_property(b, "position:y", -2.5, 4.0).as_relative()
	tw.tween_callback(b.queue_free)

## Generals-Art: Abgeschossene Fluggeräte stürzen mit Schwung ab, ziehen eine schwarze Rauchfahne hinter sich her,
## Jets rollen, Helis drehen sich um die eigene Achse. Beim Aufschlag Explosion, Staub, Brandfleck, dann rutscht das
## Wrack noch aus und brennt. Statisch, damit der Ablauf nie die schon gelöschte Einheit anfasst. Reine Optik.
static func _crash_fall(tw: Tween, b: Node3D, fwd: Vector3, spd: float, wing: bool, sc: float, rots: Array) -> void:
	var start := b.global_position
	var h := maxf(start.y - Game.terrain.ground_y(start.x, start.z), 1.0)
	var dur := clampf(sqrt(h) * (0.5 if wing else 0.55), 1.2, 2.6)
	var land := start + fwd * spd * dur * (0.75 if wing else 0.3)
	land.y = Game.terrain.ground_y(land.x, land.z) + 0.15 * sc
	var rot0 := b.rotation
	var side := 1.0 if randf() < 0.5 else -1.0
	var rot1: Vector3
	var rest_rot: Vector3
	if wing:
		# Nase runter, eine volle Rolle plus Schräglage, liegt am Ende schief auf dem Bauch
		var bank := side * randf_range(0.25, 0.6)
		rot1 = rot0 + Vector3(0.6, side * 0.2, side * TAU + bank)
		rest_rot = Vector3(rot0.x + 0.05, rot1.y + side * randf_range(0.1, 0.35), rot1.z)
	else:
		# Heli trudelt um die Hochachse und kippt beim Aufschlag auf die Seite
		var turns := side * TAU * randf_range(1.6, 2.4)
		rot1 = rot0 + Vector3(randf_range(0.15, 0.3), turns, side * 0.35)
		rest_rot = Vector3(rot0.x + 0.1, rot1.y + side * randf_range(0.3, 0.7), rot0.z + side * randf_range(0.9, 1.3))
	var seen: bool = Game.is_visible_cell(start) or Game.is_visible_cell(land)
	var trail: GPUParticles3D = FX.crash_smoke(b) if seen else null
	var lick: GPUParticles3D = FX.tongues(b, Vector3(0, 0.3, 0), 0.7 * sc, 5) if seen else null
	var fall := func(t: float):
		if not is_instance_valid(b):
			return
		# waagrecht gleichmäßig, senkrecht beschleunigt: erst Gleiten, dann Sturz
		var p := start.lerp(land, t)
		p.y = lerpf(start.y, land.y, t * t)
		b.global_position = p
		b.rotation = rot0.lerp(rot1, t)
		for r in rots:
			if is_instance_valid(r):
				(r as Node3D).rotation.y += (1.0 - t) * 0.45
	tw.tween_method(fall, 0.0, 1.0, dur)
	var boom := func():
		if not is_instance_valid(b):
			return
		FX.explosion(land + Vector3(0, 0.6, 0), 1.6 * sc,false,"",false)
		FX.dust(land, 2.2 * sc)
		FX.scorch(land, 5.5 * sc)
		if trail != null and is_instance_valid(trail):
			trail.emitting = false
		if lick != null and is_instance_valid(lick):
			lick.emitting = false
		if seen:
			Debris.burn(b,0.8,b.is_in_group("hot_wreck"))
	tw.tween_callback(boom)
	var rest := land + fwd * spd * (0.3 if wing else 0.06)
	rest.y = Game.terrain.ground_y(rest.x, rest.z) + 0.1 * sc
	var slide := 0.8 if wing else 0.3
	tw.tween_property(b, "global_position", rest, slide).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(b, "rotation", rest_rot, slide * 0.7).set_ease(Tween.EASE_OUT)

func _make_corpse(blast := false, push := Vector3.ZERO) -> void:
	var b = body
	var gt = b.global_transform
	remove_child(b)
	Game.fx_root.add_child(b)
	b.global_transform = gt
	if blast and visible and Game.is_visible_cell(b.global_position):
		# Der Körper fällt mit einknickenden Knien. Die leichtere Ausrüstung fliegt weiter.
		push.y = 0.0
		var away := push.normalized() if push.length() > 0.1 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var start: Vector3 = b.global_position
		if _infantry_detail != null and garrison < 0 and carrier == null:
			Debris.scatter(start,away,def.faction,int(get_meta("nid",0)))
		var land := start + away * randf_range(1.4, 2.45)
		land.y = Game.terrain.ground_y(land.x, land.z)
		var peak := randf_range(0.35, 0.65)
		var spin := randf_range(-0.65,0.65)
		var rot0: Vector3 = b.rotation
		var animated := _foot_player != null and _foot_player.has_animation("Die")
		if animated:
			_foot_player.speed_scale = 1.0
			_foot_player.play("Die",0.08)
		var fly := func(t: float):
			if not is_instance_valid(b):
				return
			var p := start.lerp(land, t)
			p.y += peak * 4.0 * t * (1.0 - t)
			b.global_position = p
			b.rotation = rot0 + Vector3(0.0 if animated else -1.49,spin,0.0)*t
		var bt = b.create_tween()
		bt.tween_method(fly, 0.0, 1.0, 0.62)
		bt.tween_callback(func(): FX.dust(land, 0.6))
		bt.tween_interval(5.0)
		bt.tween_property(b, "position:y", -1.5, 2.0).as_relative()
		bt.tween_callback(b.queue_free)
		return
	var tw = b.create_tween()
	var ap = model.get("anim")
	if ap != null and ap.has_animation("Die"):
		ap.speed_scale = 1.0
		ap.play("Die")
		tw.tween_interval(0.8)
	else:
		tw.tween_property(b, "rotation:x", -PI / 2 * 0.95, 0.4).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(b, "position:y", b.position.y + 0.2, 0.4)
	tw.tween_interval(5.0)
	tw.tween_property(b, "position:y", -1.5, 2.0).as_relative()
	tw.tween_callback(b.queue_free)

## Generals-Art: vom Flammenwerfer getötet – der Soldat taumelt brennend ein paar Schritte, bricht zusammen,
## verkohlt und glimmt noch eine Weile nach. Reine Optik.
func _make_corpse_burnt() -> void:
	var b = body
	var gt = b.global_transform
	remove_child(b)
	Game.fx_root.add_child(b)
	b.global_transform = gt
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.1, 0.05, 0.03)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.4, 0.1)
	ember.emission_energy_multiplier = 2.5
	_char(b, ember)
	var lick: GPUParticles3D = FX.tongues(b, Vector3(0, 0.9, 0), 0.6, 6)
	var start: Vector3 = b.global_position
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var stop := start + dir * randf_range(1.2, 2.2)
	stop.y = Game.terrain.ground_y(stop.x, stop.z)
	var wob := randf() * TAU
	var stagger := func(t: float):
		if not is_instance_valid(b):
			return
		var p := start.lerp(stop, t)
		p.y = lerpf(start.y, stop.y, t) + absf(sin(t * 14.0)) * 0.12
		b.global_position = p
		b.rotation.z = sin(t * 11.0 + wob) * 0.35
	var tw = b.create_tween()
	tw.tween_method(stagger, 0.0, 1.0, 0.9)
	tw.tween_property(b, "rotation", Vector3(-PI / 2 * 0.95, b.rotation.y, 0.0), 0.35).set_ease(Tween.EASE_IN)
	tw.tween_interval(2.5)
	var out := func():
		if is_instance_valid(lick):
			lick.emitting = false
	tw.tween_callback(out)
	tw.parallel().tween_property(ember, "emission_energy_multiplier", 0.0, 3.0)
	tw.tween_interval(2.0)
	tw.tween_property(b, "position:y", -1.5, 2.0).as_relative()
	tw.tween_callback(b.queue_free)

## Generals-Art: von Giftwaffen getötet – der Körper färbt sich giftgrün, bricht zusammen und zerfließt
## in einer Giftpfütze, darüber steigt grüner Dunst. Reine Optik.
static var _tox_mat: StandardMaterial3D
func _make_corpse_toxic() -> void:
	var b = body
	var gt = b.global_transform
	remove_child(b)
	Game.fx_root.add_child(b)
	b.global_transform = gt
	if _tox_mat == null:
		_tox_mat = StandardMaterial3D.new()
		_tox_mat.albedo_color = Color(0.2, 0.34, 0.09)
		_tox_mat.roughness = 0.35
		_tox_mat.emission_enabled = true
		_tox_mat.emission = Color(0.35, 1.0, 0.15)
		_tox_mat.emission_energy_multiplier = 0.18
	_tint(b, _tox_mat)
	var at: Vector3 = b.global_position
	FX.toxin_cloud(at, 1.0, 2.5)
	FX.sparkle(at + Vector3(0, 0.6, 0), Color(0.5, 1.0, 0.3))
	var tw = b.create_tween()
	tw.tween_property(b, "rotation:x", -PI / 2 * 0.95, 0.5).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "position:y", b.position.y + 0.15, 0.5)
	tw.tween_interval(0.6)
	# zerfließen: der Körper liegt (um x gekippt), also flach in seiner z-Achse und breiter, dann versickern
	var s0: Vector3 = b.scale
	tw.tween_property(b, "scale", Vector3(s0.x * 1.3, s0.y * 1.1, s0.z * 0.2), 2.2).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(b, "position:y", -0.25, 2.2).as_relative()
	tw.tween_interval(1.5)
	tw.tween_property(b, "position:y", -1.0, 1.5).as_relative()
	tw.tween_callback(b.queue_free)

## Alle Teile eines Körpers mit demselben Material überziehen.
func _tint(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_tint(c, mat)

static var _char_cache := {}

## Verkohlte Fassung der Originalfarbe (zwischengespeichert), etwa jedes fünfte Teil glüht.
func _char(n: Node, ember: Material) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var base := Color(0.3, 0.3, 0.3)
		var src: Material = mi.material_override
		if src == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			src = mi.get_active_material(0)
		if src is BaseMaterial3D:
			base = (src as BaseMaterial3D).albedo_color
		if randf() < 0.2 or (ember is ShaderMaterial and mi.get_aabb().size.length() > 1.8):
			mi.material_override = ember
		else:
			var key := Color(snappedf(base.r, 0.1), snappedf(base.g, 0.1), snappedf(base.b, 0.1))
			if not _char_cache.has(key):
				var m := StandardMaterial3D.new()
				m.albedo_color = key.lerp(Color(0.08, 0.07, 0.06), 0.8)
				m.roughness = 0.95
				m.metallic = 0.25
				_char_cache[key] = m
			mi.material_override = _char_cache[key]
	for c in n.get_children():
		_char(c, ember)

func _darken(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_darken(c, m)
