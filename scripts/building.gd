extends Node3D
const Upgrades = preload("res://scripts/upgrades.gd")
const Capture = preload("res://scripts/capture.gd")
## Gebäude: Bau, Produktion, Abwehrwaffe, Superwaffe.

const Models = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Wreck = preload("res://scripts/bld_wreck.gd")

var is_unit = false
var is_building = true
var is_depot = false
var flying = false
var def: Dictionary
var owner_id = 0
var hp = 100.0
var max_hp = 100.0
var alive = true
var complete = false
var progress = 0.0
var cells: Array = []
var center_cell = Vector2i.ZERO
var radius = 3.0
var half = 3.0
var height = 4.0
var selected = false
var rank = 0

var queue: Array = []
var prod_t = 0.0
var research := ""        # laufendes Upgrade (scripts/upgrades.gd), unabhängig von der Warteschlange
var research_t := 0.0
var upgrades: Array = []  # wirksame Gebäude-Upgrades
var stun_until := -1.0    # Impulsschlag oder Sabotage: bis dahin steht alles still
var _spark_t := 0.0
var cap_by := -1          # wer das Gebäude gerade einnimmt
var cap_t := 0.0          # Fortschritt in Sekunden (Capture.TIME = fertig)
var _cap_men := 0         # Soldaten an der Wand in diesem Takt
var _cap_rivals := 0
var rally = Vector3.ZERO
var has_rally = false

var weapon = null
var cd = 0.0
var scan_t = 0.0
var target = null
var burst_left = 0
var burst_t = 0.0
var burst_target = null

var super_t = 0.0
var super_ready = false
var _income_t = 0.0
var _dmg_fx = 0          # angezeigte Schadensstufe 0..3
var _chunk_acc = 0.0     # Schaden seit dem letzten Brocken
var last_hit_t = -99.0

var model: Dictionary
var body: Node3D
var turret: Node3D
var spin: Node3D
var ring: MeshInstance3D
var muzzle_local = Vector3.ZERO
var _dust_t = 0.0
var scaffold: Node3D
var _service_state := -1
var _service_open_until := 0.0

func setup(d: Dictionary, pid: int, center: Vector2i, c: Array) -> void:
	# Trümmer dürfen beim Wiederaufbau nicht durch das neue Gebäude ragen.
	if is_instance_valid(Game.fx_root) and Game.fx_root.is_inside_tree():
		for ruin in Game.fx_root.get_tree().get_nodes_in_group("building_ruin"):
			if c.any(func(cell): return ruin.cells.has(cell)):
				ruin.queue_free()
	def = d
	owner_id = pid
	center_cell = center
	cells = c
	max_hp = d["hp"]
	weapon = d["weapon"]
	Upgrades.apply_all_building(self)
	hp = max_hp * 0.1
	half = float(d["size"])
	radius = half * 0.92
	model = Models.build_building(d, Game.players[pid]["color"])
	body = model["root"]
	add_child(body)
	turret = model["turret"]
	spin = model["spin"]
	muzzle_local = model["muzzle"]
	height = model["height"]
	body.scale = Vector3(1, 0.05, 1)
	scaffold = Models.build_construction(d, Game.players[pid]["color"], float(d["size"]) * 2.0 - 0.4, max(height, 3.0))
	add_child(scaffold)
	_make_ring()
	_raise_flag()

func _make_ring() -> void:
	var col := Game.selection_color(owner_id)
	ring = SelRing.make(half * 1.08, col, true)
	ring.position.y = 0.25
	add_child(ring)

func set_selected(v: bool) -> void:
	selected = v
	ring.visible = v

func aim_point() -> Vector3:
	return position + Vector3(0, height * 0.5, 0)

func powered() -> bool:
	return Game.time >= stun_until and Game.has_power(owner_id)

# ---------------------------------------------------------------- Bau

func construct(delta: float) -> void:
	if complete:
		return
	var step: float = delta / float(def["time"]) * Game.income_mult(owner_id)
	progress = min(1.0, progress + step)
	hp = min(max_hp, hp + max_hp * 0.9 * step)
	body.scale = Vector3(1, lerp(0.05, 1.0, progress), 1)
	if scaffold != null and scaffold.has_node("Orbit"):
		var orb: Node3D = scaffold.get_node("Orbit")
		orb.rotation.y += delta * 1.4
		if _dust_t <= 0.1:
			for dr in orb.get_children():
				FX.weld((dr as Node3D).global_position - Vector3(0, 0.6, 0))
	_dust_t -= delta
	if _dust_t <= 0.0:
		_dust_t = 1.2
		FX.dust(position + Vector3(randf_range(-half, half), 0.5, randf_range(-half, half)), 1.0)
	if progress >= 1.0:
		finish(false)

func finish(instant: bool) -> void:
	complete = true
	progress = 1.0
	if instant:
		hp = max_hp
	body.scale = Vector3.ONE
	if scaffold != null:
		scaffold.queue_free()
		scaffold = null
	for sp in model["smoke"]:
		FX.smoke_column(body, sp, def["faction"] == "red")
	Game.recalc_power(owner_id)
	if def["role"] == "super":
		super_t = Defs.factions[def["faction"]]["super"]["charge"]
		if Game.enemies(owner_id, Game.human) and not Game.spectator:
			Game.notify("Warnung: Ein Gegner hat eine Superwaffe errichtet (%s)." % def["name"], Color(1, 0.4, 0.3))
	if not instant:
		Game.players[owner_id]["built"] += 1
		Game.notify_player(owner_id, "%s ist fertig." % def["name"], Color(0.6, 1.0, 0.7))
		if def["role"] == "supply":
			var u = Game.spawn_unit(Defs.harv_of(def["faction"]), owner_id, _exit_point())
			u.cmd_harvest()
		if def["role"] == "power" and owner_id == Game.human:
			Game.notify_player(owner_id, "Stromnetz: %d / %d" % [Game.players[owner_id]["power_prod"], Game.players[owner_id]["power_use"]])

func repair(delta: float) -> void:
	hp = min(max_hp, hp + max_hp * 0.035 * delta)
	_show_damage()

## Bau abbrechen (volle Rückerstattung) oder verkaufen (halbe).
func sell() -> void:
	if not alive:
		return
	var refund: float = def["cost"] * (1.0 if not complete else 0.5)
	Game.refund(owner_id, def, 1.0 if not complete else 0.5)
	for qid in queue:
		Game.refund(owner_id, Defs.units[qid])
	queue.clear()
	cancel_research()
	Game.notify_player(owner_id, "%s %s: +%d Credits" % [def["name"], "abgebrochen" if not complete else "verkauft", int(refund)], Color(0.9, 0.9, 0.6))
	_deconstruct()

## Rückbau: das Gerüst wächst wieder hoch, der Bau sinkt Stück für Stück ein, Funken und Staub – dann ist das Feld frei.
func _deconstruct() -> void:
	alive = false
	set_selected(false)
	Game.set_cells(cells, false)
	Game.set_occ(cells, false)
	Game.remove_object(self)
	Game.recalc_power(owner_id)
	if scaffold == null:
		scaffold = Models.build_construction(def, Game.players[owner_id]["color"], float(def["size"]) * 2.0 - 0.4, max(height, 3.0))
		add_child(scaffold)
	var dur: float = 2.6 + float(def["size"]) * 0.8
	var y0: float = body.scale.y
	var tw := create_tween()
	tw.tween_method(_decon_step.bind(y0), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_decon_done)

func _decon_step(t: float, y0: float) -> void:
	body.scale = Vector3(1, max(0.03, lerp(y0, 0.05, t)), 1)
	body.position.y = -0.15 * t
	body.rotation.y = sin(t * PI) * 0.06
	if scaffold != null and scaffold.has_node("Orbit"):
		var orb: Node3D = scaffold.get_node("Orbit")
		orb.rotation.y -= 0.05 + 0.1 * t
		_dust_t -= 0.016
		if _dust_t <= 0.0:
			_dust_t = 0.35
			for dr in orb.get_children():
				FX.weld((dr as Node3D).global_position - Vector3(0, 0.6, 0))
			FX.dust(position + Vector3(randf_range(-half, half), 0.4, randf_range(-half, half)), 1.0 + 0.8 * t)

func _decon_done() -> void:
	FX.dust(position + Vector3(0, 0.6, 0), float(def["size"]) * 1.1)
	queue_free()

func _remove(explode: bool, attacker = null) -> void:
	alive = false
	set_selected(false)
	Game.set_cells(cells, false)
	Game.set_occ(cells, false)
	Game.remove_object(self)
	Game.recalc_power(owner_id)
	if explode and visible and Game.is_visible_cell(position):
		Wreck.collapse(self,attacker)
	queue_free()

# ---------------------------------------------------------------- Produktion

func can_queue(uid: String) -> String:
	if not complete:
		return "Gebäude ist noch im Bau"
	if not Game.production_options(def).has(uid):
		return "Diese Einheit wird hier nicht ausgebildet."
	var ud: Dictionary = Defs.units[uid]
	var miss = Game.missing_prereq(ud, owner_id)
	if miss != "":
		return miss
	if Game.unit_cap > 0 and Game.unit_count(owner_id) + (2 if ud["pair"] else 1) > Game.unit_cap:
		return "Einheitenlimit erreicht (%d)" % Game.unit_cap
	var why = Game.afford_why(owner_id, ud)
	if why != "":
		return why
	if queue.size() >= 9:
		return "Warteschlange ist voll"
	return ""

func queue_unit(uid: String) -> String:
	var why = can_queue(uid)
	if why != "":
		return why
	Game.pay(owner_id, Defs.units[uid])
	queue.append(uid)
	return ""

func cancel_unit(idx: int) -> void:
	if idx < 0 or idx >= queue.size():
		return
	Game.refund(owner_id, Defs.units[queue[idx]])
	queue.remove_at(idx)
	if idx == 0:
		prod_t = 0.0

## Warum lässt sich dieses Upgrade hier gerade nicht erforschen? Leer = es geht.
func can_research(id: String) -> String:
	if not complete:
		return "Gebäude ist noch im Bau"
	if not Upgrades.options(def).has(id):
		return "Hier nicht erforschbar"
	if Upgrades.owned(owner_id, id):
		return "Bereits erforscht"
	for b in Game.buildings:
		if is_instance_valid(b) and b.alive and b.owner_id == owner_id and b.research == id:
			return "Wird bereits erforscht"
	if research != "":
		return "Hier läuft schon eine Forschung"
	var miss: String = Upgrades.missing(id, owner_id)
	if miss != "":
		return miss
	return Game.afford_why(owner_id, Upgrades.LIST[id])

func start_research(id: String) -> String:
	var why := can_research(id)
	if why == "":
		Game.pay(owner_id, Upgrades.LIST[id])
		research = id
		research_t = 0.0
	return why

func cancel_research() -> void:
	if research != "":
		Game.refund(owner_id, Upgrades.LIST[research])
		research = ""
		research_t = 0.0

func research_progress() -> float:
	return clampf(research_t / float(Upgrades.LIST[research]["time"]), 0.0, 1.0) if research != "" else 0.0

func _exit_point() -> Vector3:
	var p = position + Vector3(0, 0, half + 1.6)
	var c = Game.nearest_free(Game.world_to_cell(p))
	return Game.cell_center(c)

func _spawn(uid: String) -> void:
	_service_open_until = Game.time + 1.1
	_spawn_one(uid, Vector3.ZERO)
	# Rote Allianz: Massenaushebung – Infanterie kommt paarweise
	if Defs.units[uid]["pair"]:
		_spawn_one(uid, Vector3(1.6, 0, 0.8))

func _spawn_one(uid: String, offset: Vector3) -> void:
	var ud: Dictionary = Defs.units[uid]
	var pos = (_exit_point() if not ud["flying"] else position) + offset
	if ud["naval"]:
		pos = Game.cell_center(Game.nearest_free(Game.world_to_cell(position), 12, true)) + offset
	var u = Game.spawn_unit(uid, owner_id, pos)
	Game.powers.recruit(u)
	if owner_id == 0 and def.role == "factory" and Game.mission != null and Game.mission.m.get("order") == "mobile":
		var flags: Dictionary = Game.mission.flags
		flags["factory_output"] = int(flags.get("factory_output", 0)) + 1
	u.heading = 0.0
	if ud["hero"]:
		load("res://scripts/heroes.gd")._say(u, "ready")
		if Game.enemies(owner_id, Game.human) and not Game.spectator:
			Game.notify("Feindlicher Held im Feld: %s." % ud["name"], Color(1.0, 0.7, 0.35))
	if owner_id == Game.human and not Game.spectator:
		Audio.sfx("ready", -2.0)
	if ud["naval"] and OS.get_cmdline_user_args().has("--verbose"):
		print("SHIP vom Stapel: ", uid, " P", owner_id, " t=", int(Game.time))
	if ud["role"] == "harvester":
		u.cmd_harvest()
	elif has_rally:
		u.cmd_move(rally + Vector3(Game.rng.randf_range(-2, 2), 0, Game.rng.randf_range(-2, 2)), u.weapon != null)
	else:
		u.cmd_move(pos + Vector3(Game.rng.randf_range(-3, 3), 0, 4.0 + Game.rng.randf_range(0, 3)))

# ---------------------------------------------------------------- Einnahme

## Ein Soldat von pid steht in diesem Takt an der Wand.
func capture_by(pid: int) -> void:
	if cap_t <= 0.0:
		if cap_by != pid:
			_cap_men = 0
		cap_by = pid
	if cap_by == pid:
		_cap_men += 1
	else:
		_cap_rivals += 1

func _capture_step(delta: float) -> void:
	var men := _cap_men
	var rivals := _cap_rivals
	_cap_men = 0
	_cap_rivals = 0
	if men > 0 and rivals == 0:
		if cap_t <= 0.0:
			Game.notify_player(owner_id, "%s wird eingenommen! Schick Truppen hin. (Leertaste springt hin)" % def["name"], Color(1, 0.4, 0.3))
			if owner_id == Game.human:
				Game.last_alert_pos = position
		Game.players[owner_id]["attacked_at"] = Game.time
		Game.players[owner_id]["attacked_pos"] = position
		cap_t += delta * minf(2.0, 1.0 + 0.5 * (men - 1))
		if cap_t >= Capture.TIME:
			change_owner(cap_by)
	elif men == 0 and cap_t > 0.0:
		cap_t = maxf(0.0, cap_t - delta * 2.0)
		if cap_t <= 0.0:
			cap_by = -1

## Besitzerwechsel: Schaden bleibt, laufende Ausbildung und Forschung sind verloren, Upgrades gelten die des neuen Besitzers.
func change_owner(pid: int) -> void:
	var old: int = owner_id
	var frac: float = hp / max_hp
	queue.clear()
	prod_t = 0.0
	research = ""
	research_t = 0.0
	has_rally = false
	target = null
	burst_target = null
	burst_left = 0
	stun_until = -1.0
	cap_by = -1
	cap_t = 0.0
	if def["role"] == "super":
		super_ready = false
		super_t = Defs.factions[def["faction"]]["super"]["charge"]
	owner_id = pid
	max_hp = def["hp"]
	weapon = def["weapon"]
	upgrades = []
	Upgrades.apply_all_building(self)
	hp = max_hp * frac
	_recolor()
	Game.recalc_power(old)
	Game.recalc_power(pid)
	Game.add_xp(pid, float(def["cost"]))
	if Game.ctrl != null:
		Game.ctrl.forget(self)
	Game.notify_player(old, "%s verloren: Der Gegner hat das Gebäude eingenommen." % def["name"], Color(1, 0.4, 0.3))
	Game.notify_player(pid, "%s eingenommen." % def["name"], Color(0.6, 1.0, 0.7))
	if OS.get_cmdline_user_args().has("--verbose"):
		print("EINNAHME P%d nimmt %s von P%d bei t=%d" % [pid, def["id"], old, int(Game.time)])

## Erbeutete Gebäude tragen die Fahne des Besitzers: Dach und Mauern behalten die Farben der alten Fraktion.
func _raise_flag() -> void:
	if Game.mission != null or def["faction"] == Game.faction_of(owner_id):
		return
	var pole := Node3D.new()
	pole.name = "Beutefahne"
	body.add_child(pole)
	pole.position = Vector3(-half * 0.72, 0, half * 0.72)
	var top: float = maxf(height, 4.0) + 3.5
	Models.box(pole, Vector3(0.18, top, 0.18), Vector3(0, top * 0.5, 0), Models.mat(Color(0.75, 0.73, 0.68), 0.4, 0.6))
	var cloth: Color = Game.players[owner_id]["color"]
	Models.box(pole, Vector3(2.9, 1.7, 0.08), Vector3(1.5, top - 1.0, 0), Models.mat(cloth, 0.9, 0.0))
	Models.box(pole, Vector3(2.9, 0.3, 0.1), Vector3(1.5, top - 1.0, 0), Models.mat(Color(0.95, 0.93, 0.86), 0.9, 0.0))

## Modell in der Farbe des neuen Besitzers aufbauen.
func _recolor() -> void:
	var turn := turret.rotation.y if turret else 0.0
	remove_meta("dmg_fires")
	body.free()
	model = Models.build_building(def, Game.players[owner_id]["color"])
	body = model["root"]
	add_child(body)
	turret = model["turret"]
	if turret:
		turret.rotation.y = turn
	spin = model["spin"]
	muzzle_local = model["muzzle"]
	height = model["height"]
	_service_state = -1
	_dmg_fx = 0
	for sp in model["smoke"]:
		FX.smoke_column(body, sp, def["faction"] == "red")
	_show_damage(false)
	_raise_flag()
	var lit: bool = selected and owner_id == Game.human
	ring.free()
	_make_ring()
	set_selected(lit)
	if visible:
		FX.ring(position, Game.players[owner_id]["color"], radius * 1.6, 0.8)

func prod_progress() -> float:
	if queue.is_empty():
		return 0.0
	return clamp(prod_t / float(Defs.units[queue[0]]["time"]), 0.0, 1.0)

# ---------------------------------------------------------------- Ablauf

func _physics_process(delta: float) -> void:
	if not alive or not complete or not Game.running:
		return
	if _cap_men > 0 or cap_t > 0.0:
		_capture_step(delta)
	if spin:
		spin.rotation.y += delta * 0.8
	if visible and model.has("anims"):
		_play_anims(delta)
	var pw = powered()
	if visible:
		_update_service_signal(delta, pw)
	if Game.time < stun_until:
		if visible and Game.time > _spark_t:
			_spark_t = Game.time + randf_range(0.4, 1.0)
			FX.sparkle(position + Vector3(randf_range(-half, half) * 0.6, height * 0.7, randf_range(-half, half) * 0.6), Color(0.5, 0.8, 1.0))
		return
	if research != "":
		research_t += delta * (1.0 if pw else 0.5) * work_factor() * float(Game.powers.passive(owner_id, "build_speed", 1.0))
		if research_t >= float(Upgrades.LIST[research]["time"]):
			var done := research
			research = ""
			research_t = 0.0
			Upgrades.grant(owner_id, done)
	if not queue.is_empty():
		var speed: float = (1.0 if pw else 0.5) * Game.income_mult(owner_id) * work_factor() * float(Game.powers.passive(owner_id, "build_speed", 1.0))
		prod_t += delta * speed
		if prod_t >= float(Defs.units[queue[0]]["time"]):
			var uid: String = queue.pop_front()
			prod_t = 0.0
			_spawn(uid)
	if weapon != null and pw:
		_defend(delta)
	if def["role"] == "super" and not super_ready:
		super_t -= delta * (1.0 if pw else 0.0)
		if super_t <= 0.0:
			super_ready = true
			Game.notify_player(owner_id, "%s ist bereit! Auswählen und Ziel anklicken." % def["name"], Color(1, 0.85, 0.3))
			if Game.enemies(owner_id, Game.human) and not Game.spectator:
				Game.notify("Warnung: Eine feindliche Superwaffe ist feuerbereit!", Color(1, 0.35, 0.3))
	if def["role"] == "tech" and def["faction"] == "shadow":
		_income_t += delta
		if _income_t >= 10.0:
			_income_t = 0.0
			Game.players[owner_id]["credits"] += 30.0

func _update_service_signal(delta: float, has_power: bool) -> void:
	var signal_data: Dictionary = model["service_signal"]
	var active := not queue.is_empty() or Game.time < _service_open_until
	if def["role"] == "super":
		active = super_ready
	model["work_motion"].advance(delta, has_power, active)
	var new_state := 2 if not has_power else (1 if active else 0)
	if new_state != _service_state:
		_service_state = new_state
		var lamp: MeshInstance3D = signal_data["lamp"]
		lamp.material_override = signal_data["materials"][new_state]
	var arm: Node3D = signal_data.get("arm")
	if arm != null:
		var opening := has_power and (Game.time < _service_open_until or prod_progress() > 0.87)
		arm.rotation.z = move_toward(arm.rotation.z, -1.32 if opening else 0.0, delta * 2.2)

## Leben im Gebäude: Lüfter, Blinklichter, Fahnen, Arbeiter, Kräne, Pressen.
func _play_anims(delta: float) -> void:
	var t = Game.time
	for a in model["anims"]:
		match a["t"]:
			"spin":
				a["n"].rotation.y += delta * a["s"]
			"spin_z":
				a["n"].rotation.z += delta * a["s"]
			"blink":
				a["n"].visible = fmod(t + a["o"], a["p"]) < a["p"] * 0.5
			"wave":
				var i = 0
				for s in a["segs"]:
					s.rotation.y = sin(t * 3.0 + a["o"] + i * 0.9) * (0.15 + i * 0.08) + (0.6 if i == 0 else 0.0)
					i += 1
			"walk":
				var n: Node3D = a["n"]
				var pts: Array = a["pts"]
				var target: Vector3 = pts[a["i"]]
				var d = target - n.position
				d.y = 0
				var step = a["s"] * delta
				if d.length() <= step:
					n.position = Vector3(target.x, n.position.y, target.z)
					a["i"] = (a["i"] + 1) % pts.size()
				else:
					n.position += d.normalized() * step
					n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), min(1.0, 6.0 * delta))
				if not a.get("vehicle", false):
					if not a.has("p"):
						var pn = {}
						for nm in ["LegL", "LegR", "ShinL", "ShinR", "ArmL", "ArmR", "ForeL", "ForeR"]:
							pn[nm] = n.find_child(nm, true, false)
						a["p"] = pn
					if n.has_meta("ap"):
						var apn: AnimationPlayer = n.get_meta("ap")
						if apn.current_animation != "Walk":
							apn.play("Walk")
						apn.speed_scale = clamp(a["s"] * 0.9, 0.6, 2.0)
					var pp: Dictionary = a["p"]
					var ph = t * a["s"] * 6.0
					var sw = sin(ph) * 0.6
					if pp["LegL"]:
						pp["LegL"].rotation.x = 0.1 + sw
						pp["LegR"].rotation.x = 0.1 - sw
					if pp["ShinL"]:
						# Knie beugt beim Vorschwingen des Beins (Standbein bleibt fast gestreckt)
						pp["ShinL"].rotation.x = 0.2 + max(-cos(ph), 0.0) * 1.1
						pp["ShinR"].rotation.x = 0.2 + max(cos(ph), 0.0) * 1.1
					if pp["ArmL"]:
						pp["ArmL"].rotation.x = -sw * 0.8
						pp["ArmR"].rotation.x = sw * 0.8
						pp["ForeL"].rotation.x = -0.35 - abs(sw) * 0.4
						pp["ForeR"].rotation.x = -0.35 - abs(sw) * 0.4
			"slide":
				var k = 0.5 + 0.5 * sin(t * a["s"])
				a["n"].position = (a["a"] as Vector3).lerp(a["b"], k)
			"bob":
				a["n"].position = a["base"] + Vector3(0, sin(t * a["s"]) * a["amp"], 0)
				a["n"].rotation.y += delta * 0.3
			"swing":
				a["n"].rotation.z = sin(t * a["s"]) * a["amp"]
			"sweep":
				a["n"].rotation.y = sin(t * a["s"]) * a["amp"]
			"weld":
				if fmod(t, a["p"]) < delta:
					FX.weld((a["n"] as Node3D).global_position)

func _defend(delta: float) -> void:
	cd -= delta
	scan_t -= delta
	if burst_left > 0:
		burst_t -= delta
		if burst_t <= 0.0:
			burst_t = 0.18
			burst_left -= 1
			var t = burst_target
			if t != null and is_instance_valid(t) and t.alive:
				var mp: Vector3 = (turret.global_transform * muzzle_local) if turret else position + Vector3(0, height, 0)
				Weapons.fire(self, owner_id, weapon, mp, t, t.aim_point(), 1.0)
	var valid: bool = target != null and is_instance_valid(target) and target.alive and Game.flat_dist(position, target.position) - target.radius <= weapon["range"] + 1.0
	if not valid:
		target = null
		if scan_t <= 0.0:
			scan_t = 0.4
			target = Game.find_target(owner_id, position, weapon["range"], weapon["air"], weapon["ground"])
		return
	var a = atan2(target.position.x - position.x, target.position.z - position.z)
	var aimed = true
	if turret:
		turret.rotation.y = rotate_toward(turret.rotation.y, a, 3.5 * delta)
		aimed = abs(wrapf(turret.rotation.y - a, -PI, PI)) < 0.15
	if aimed and cd <= 0.0 and burst_left == 0:
		cd = weapon["rof"]
		burst_left = weapon["burst"]
		burst_t = 0.0
		burst_target = target

# ---------------------------------------------------------------- Schaden

## Ruß, Brände und Lichter passend zum Leben; gilt beim Treffer wie bei der Reparatur.
func _show_damage(announce := true) -> void:
	var frac: float = hp / max_hp
	Wreck.damage_look(body, frac)
	var st: int = Wreck.stage(frac)
	if st != _dmg_fx:
		if announce and st == 2 and _dmg_fx < 2:
			Game.notify_player(owner_id, "%s ist schwer beschädigt und arbeitet langsamer." % def["name"], Color(1.0, 0.7, 0.4))
		_dmg_fx = st
		Wreck.update_stage(self, st)

## Beschädigte Gebäude arbeiten langsamer: unter 50 % Leben drei Viertel, unter 25 % halbes Tempo.
func work_factor() -> float:
	var frac: float = hp / max_hp
	return 0.5 if frac < 0.25 else (0.75 if frac < 0.5 else 1.0)

func take_damage(amount: float, attacker_pid: int, attacker) -> void:
	if not alive:
		return
	hp -= amount
	last_hit_t = Game.time
	Game.on_damaged(self, attacker_pid)
	var frac = hp / max_hp
	if complete and hp > 0.0:
		_show_damage()
		_chunk_acc += amount
		if _chunk_acc > max_hp * 0.06:
			Wreck.chunks(self, clampi(int(_chunk_acc / (max_hp * 0.03)), 2, 8))
			_chunk_acc = 0.0
	if hp <= 0.0:
		Game.on_killed(self, attacker_pid, attacker)
		_remove(true,attacker)
