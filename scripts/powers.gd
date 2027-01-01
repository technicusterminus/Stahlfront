extends Node
## Generalsfähigkeiten und Superwaffen (als Knoten, damit Timer pausieren).

const FX = preload("res://scripts/fx.gd")
const Veg = preload("res://scripts/vegetation.gd")
const Models = preload("res://scripts/models.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

## Generalsfähigkeit einer Fraktion über ihre Kennung (für Befehle übers Netz).
func by_id(pid: int, id: String) -> Dictionary:
	for pw in Defs.factions[Game.faction_of(pid)]["powers"]:
		if String(pw["id"]) == id:
			return effective(pid, pw)
	return {}

## Werte einer Fähigkeit samt freigeschalteter Ausbaustufe.
func effective(pid: int, pw: Dictionary) -> Dictionary:
	for up in Defs.factions[Game.faction_of(pid)]["powers"]:
		if up.has("boost") and up["needs"] == pw["id"] and Game.players[pid]["unlocked"].has(up["id"]):
			return pw.merged(up["boost"], true)
	return pw

func needs_target(pw: Dictionary) -> bool:
	return not (pw.get("passive", false) or pw["id"] in ["cash", "heal_all"])

## Wert einer dauerhaften Fähigkeit des Spielers, sonst fallback.
func passive(pid: int, key: String, fallback):
	if pid < 0 or pid >= Game.players.size() or Game.players[pid]["unlocked"].is_empty():
		return fallback
	for pw in Defs.factions[Game.faction_of(pid)]["powers"]:
		if pw.has(key) and Game.players[pid]["unlocked"].has(pw["id"]):
			return pw[key]
	return fallback

## Frisch ausgebildete Einheit nach Offiziersschule, Kaderschmiede oder Schrauberbande befördern.
func recruit(u) -> void:
	if u.weapon == null or u.def["hero"] or not passive(u.owner_id, "train", []).has(u.def["armor"]):
		return
	if float(u.def["cost"]) <= float(passive(u.owner_id, "train_cost", INF)):
		u.start_as_veteran()

## Warum sich die Fähigkeit nicht freischalten lässt, leer = wählbar.
func lock_reason(pid: int, pw: Dictionary) -> String:
	var p: Dictionary = Game.players[pid]
	if p["unlocked"].has(pw["id"]):
		return "Schon freigeschaltet."
	if int(p["rank"]) < int(pw.get("rank", 1)):
		return "Ab Generalsrang %d." % int(pw["rank"])
	var base := String(pw.get("needs", ""))
	if base != "" and not p["unlocked"].has(base):
		return "Braucht zuerst: %s." % by_id(pid, base)["name"]
	if p["points"] <= 0:
		return "Kein Generalspunkt frei. Punkte gibt es bei Beförderungen durch Abschüsse."
	return ""

func ready_in(pid: int, pw: Dictionary) -> float:
	var p: Dictionary = Game.players[pid]
	return max(0.0, float(p["ready_at"].get(pw["id"], 0.0)) - Game.time)

func why_not(pid: int, pw: Dictionary) -> String:
	var p: Dictionary = Game.players[pid]
	if not p["unlocked"].has(pw["id"]):
		var lock := lock_reason(pid, pw)
		return lock if lock != "" else "Noch gesperrt. Ein Klick schaltet frei (kostet 1 Punkt)."
	if pw.get("passive", false):
		return "Wirkt dauerhaft."
	var r = ready_in(pid, pw)
	if r > 0.0:
		return "Lädt noch %d s" % int(ceil(r))
	return ""

func unlock(pid: int, pw: Dictionary) -> bool:
	var p: Dictionary = Game.players[pid]
	if lock_reason(pid, pw) != "":
		return false
	p["points"] -= 1
	p["unlocked"][pw["id"]] = true
	return true

func _later(t: float, action: StringName, args: Array) -> void:
	Game.lockstep.after(t, action, args)

func use(pid: int, pw: Dictionary, pos: Vector3) -> void:
	var p: Dictionary = Game.players[pid]
	pw = effective(pid, pw)
	p["ready_at"][pw["id"]] = Game.time + float(pw["cooldown"])
	var col: Color = p["color"]
	match pw["id"]:
		"reveal":
			Game.reveals.append({"pos": pos, "radius": pw["radius"], "until": Game.time + 40.0, "pid": pid})
			if Game.allied(pid, Game.human) or Game.spectator or Game.lockstep.replaying or Game.is_visible_cell(pos):
				FX.ring(pos, Color(0.4, 0.8, 1.0), pw["radius"], 1.5)
		"cash":
			p["credits"] += pw["value"]
			Game.notify_player(pid, "+%d Credits aus der Staatsreserve." % int(pw["value"]), Color(1, 0.85, 0.3))
		"heal_all":
			for u in Game.units:
				if u.owner_id == pid and u.alive:
					u.hp = u.max_hp
					FX.sparkle(u.position + Vector3(0, 1.5, 0))
		"airstrike":
			var n: int = pw.get("planes", 3)
			for k in n:
				var side = Vector3(-1, 0, 1).normalized() * (k - (n - 1) * 0.5) * 4.0
				_fly_plane(col, pos + side, 0.6 * k, &"_airstrike_drop", [pid, pw])
		"paradrop":
			_fly_plane(col, pos, 0.0, &"_paradrop", [pid, pw])
		"barrage":
			for i in int(pw.get("shells", 20)):
				_later(0.5 + i * 0.3, &"_barrage_shell", [pid, pw, pos])
		"toxin_cloud":
			var secs: int = pw.get("secs", 15)
			FX.toxin_cloud(pos, pw["radius"], float(secs))
			for i in secs:
				_later(1.0 + i, &"_area", [pos, float(pw["radius"]), float(pw["value"]), "toxin", pid])
		"repair_field":
			_show_ring(pid, pos, Color(0.4, 1.0, 0.6), pw["radius"])
			for u in friends_in(pid, pos, pw["radius"]):
				u.hp = minf(u.max_hp, u.hp + u.max_hp * float(pw["value"]))
				u.shield = u.max_shield
				FX.sparkle(u.position + Vector3(0, 1.5, 0))
			for b in Game.buildings:
				if b.alive and b.complete and Game.allied(pid, b.owner_id) and Game.flat_dist(b.position, pos) - b.radius <= pw["radius"]:
					b.hp = minf(b.max_hp, b.hp + b.max_hp * 0.2)
					b._show_damage(false)
		"frenzy":
			_show_ring(pid, pos, Color(1.0, 0.35, 0.2), pw["radius"])
			for u in friends_in(pid, pos, pw["radius"]):
				u.frenzy_until = Game.time + float(pw["value"])
				FX.sparkle(u.position + Vector3(0, 1.5, 0), Color(1.0, 0.45, 0.2))
		"emp":
			_stun_area(pid, pos, pw["radius"], pw["value"], true)
		"sabotage":
			_steal(pid, _stun_area(pid, pos, pw["radius"], 20.0, false), float(pw["value"]))
		"heavy_bomb":
			_fly_plane(col, pos, 0.0, &"_boom", [5.0, false, float(pw["radius"]), float(pw["value"]), "artillery", pid])
		"firestorm":
			for k in 3:
				var side = Vector3(-1, 0, 1).normalized() * (k - 1) * float(pw["radius"]) * 0.6
				_fly_plane(col, pos + side, 0.4 * k, &"_fire_drop", [pid, pw])
		"rocket_rain":
			for i in 24:
				_later(0.2 + i * 0.22, &"_rocket", [pid, pw, pos])

## Lebende eigene und verbündete Einheiten im Umkreis.
func friends_in(pid: int, pos: Vector3, r: float) -> Array:
	return Game.units_near(pos, r).filter(func(u): return u.alive and u.carrier == null and Game.allied(pid, u.owner_id))

## Ring am Boden, nur wenn der Mensch die Stelle sehen darf.
func _show_ring(pid: int, pos: Vector3, tint: Color, r: float) -> void:
	if Game.allied(pid, Game.human) or Game.spectator or Game.lockstep.replaying or Game.is_visible_cell(pos):
		FX.ring(pos, tint, r, 1.0)

## Legt Feinde im Gebiet lahm: Gebäude immer, Landfahrzeuge und Schiffe nur mit with_units. Gibt die Besitzer der Gebäude zurück.
func _stun_area(pid: int, pos: Vector3, r: float, secs: float, with_units: bool) -> Array:
	var owners := []
	_show_ring(pid, pos, Color(0.45, 0.75, 1.0) if with_units else Color(1.0, 0.8, 0.3), r)
	if with_units:
		for u in Game.units_near(pos, r):
			if u.alive and u.is_vehicle and not u.flying and Game.enemies(pid, u.owner_id):
				u.stun_until = maxf(u.stun_until, Game.time + secs)
				u.shield = 0.0
	for b in Game.buildings:
		if b.alive and Game.enemies(pid, b.owner_id) and Game.flat_dist(b.position, pos) - b.radius <= r:
			b.stun_until = maxf(b.stun_until, Game.time + secs)
			if not owners.has(b.owner_id):
				owners.append(b.owner_id)
	for q in owners:
		Game.notify_player(q, "Gebäude lahmgelegt! Sie laufen in %d s wieder an." % int(secs), Color(1, 0.6, 0.3))
	return owners

func _steal(pid: int, owners: Array, amount: float) -> void:
	for q in owners:
		var loot := minf(amount, maxf(0.0, float(Game.players[q]["credits"])))
		amount -= loot
		Game.players[q]["credits"] -= loot
		Game.players[pid]["credits"] += loot
		if loot >= 1.0:
			Game.notify_player(q, "Saboteure haben %d Credits gestohlen." % int(loot), Color(1, 0.6, 0.3))
			Game.notify_player(pid, "+%d Credits aus der Kasse des Gegners." % int(loot), Color(1, 0.85, 0.3))

func _area(pos: Vector3, r: float, dmg: float, wt: String, pid: int) -> void:
	Game.damage_area(pos, r, dmg, wt, pid, null, wt == "laser")

func _boom(pos: Vector3, size: float, toxic: bool, r: float, dmg: float, wt: String, pid: int) -> void:
	var gp = Vector3(pos.x, Game.terrain.ground_y(pos.x, pos.z), pos.z)
	FX.explosion(gp, size, toxic)
	Game.damage_area(gp, r, dmg, wt, pid, null, wt == "laser")
	if wt=="artillery" and not toxic:
		Veg.blast_trees(gp,r)

func _airstrike_drop(at: Vector3, pid: int, pw: Dictionary) -> void:
	for i in 4:
		var bp = at + Vector3(1, 0, 1).normalized() * (i - 1.5) * 3.0
		_later(0.01 + i * 0.12, &"_boom", [bp, 1.6, false, 4.5, float(pw["value"]) / 4.0, "artillery", pid])

func _paradrop(at: Vector3, pid: int, pw: Dictionary) -> void:
	var n: int = pw["count"]
	for i in n:
		var a = TAU * i / float(n)
		var sp = at + Vector3(cos(a), 0, sin(a)) * 3.0
		var c = Game.nearest_free(Game.world_to_cell(sp))
		var u = Game.spawn_unit(pw["unit"], pid, Game.cell_center(c))
		recruit(u)
		FX.dust(u.position, 0.6)
		u.cmd_move(u.position, true)

## Vier Brandherde in Flugrichtung; jeder brennt 9 Sekunden.
func _fire_drop(at: Vector3, pid: int, pw: Dictionary) -> void:
	for i in 4:
		var f := at + Vector3(1, 0, 1).normalized() * (i - 1.5) * float(pw["radius"]) * 0.5
		f.y = Game.terrain.ground_y(f.x, f.z)
		FX.fire_patch(f, 4.0, 9.0)
		for s in 9:
			_later(0.3 + i * 0.1 + s, &"_area", [f, 5.0, float(pw["value"]), "flame", pid])

func _rocket(pid: int, pw: Dictionary, pos: Vector3) -> void:
	var off = Vector2.from_angle(Game.rng.randf() * TAU) * sqrt(Game.rng.randf()) * float(pw["radius"])
	var to := Vector3(pos.x + off.x, 0, pos.z + off.y)
	to.y = Game.terrain.ground_y(to.x, to.z)
	_missile(to + Vector3(-70, 45, -70), to, 1.6, false, &"_boom", [to, 1.5, false, 4.0, float(pw["value"]), "artillery", pid], 0.4, 12.0)

func _barrage_shell(pid: int, pw: Dictionary, pos: Vector3) -> void:
	var off = Vector2.from_angle(Game.rng.randf() * TAU) * sqrt(Game.rng.randf()) * float(pw["radius"])
	_boom(Vector3(pos.x + off.x, 0, pos.z + off.y), 1.3, false, 3.5, float(pw["value"]), "artillery", pid)

func _fly_plane(col: Color, at: Vector3, delay: float, action: StringName, args: Array) -> void:
	_later(max(delay, 0.01), &"_spawn_plane", [col, at, action, args])

func _spawn_plane(col: Color, at: Vector3, action: StringName, args: Array) -> void:
	var plane = Models.build_plane(col)
	Game.fx_root.add_child(plane)
	var dir = Vector3(1, 0, 1).normalized()
	var h: float = Game.terrain.ground_y(at.x, at.z) + 24.0
	var a = Vector3(at.x, h, at.z) - dir * 140.0
	var b = Vector3(at.x, h, at.z) + dir * 140.0
	plane.global_position = a
	plane.look_at(b, Vector3.UP)
	plane.rotate_object_local(Vector3.UP, PI)
	var tw = plane.create_tween()
	tw.tween_property(plane, "global_position", b, 3.2)
	tw.tween_callback(plane.queue_free)
	_later(1.6, action, [at] + args)

# ---------------------------------------------------------------- Superwaffen

func fire_super(b, pos: Vector3) -> void:
	if b == null or not is_instance_valid(b) or not b.alive or not b.super_ready:
		return
	var pid: int = b.owner_id
	var sw: Dictionary = Defs.factions[b.def["faction"]]["super"]
	b.super_ready = false
	b.super_t = sw["charge"]
	Music.combat_alert()
	Music.superweapon(b.def["faction"])
	if Game.enemies(pid, Game.human) and not Game.spectator:
		Game.notify("Achtung: %s wurde abgefeuert! (Leertaste springt hin)" % sw["name"], Color(1, 0.3, 0.25))
		Game.last_alert_pos = pos
	match sw["type"]:
		"laser":
			FX.orbital(pos, 3.0)
			for i in 6:
				var off = Vector3(Game.rng.randf_range(-4, 4), 0, Game.rng.randf_range(-4, 4))
				_later(0.4 + i * 0.5, &"_laser_tick", [pos, off, sw, pid])
		"nuke":
			_missile(b.position + Vector3(0, 2, 0), pos, 4.0, false, &"_nuke_hit", [pos, sw, pid])
		"toxin_salvo":
			for i in 6:
				var off = Vector2.from_angle(TAU * i / 6.0 + Game.rng.randf()) * float(sw["radius"]) * Game.rng.randf_range(0.2, 0.65)
				var tp = Vector3(pos.x + off.x, 0, pos.z + off.y)
				tp.y = Game.terrain.ground_y(tp.x, tp.z)
				_missile(b.position + Vector3(Game.rng.randf_range(-2, 2), 3, Game.rng.randf_range(-2, 2)), tp, 3.5 + i * 0.2, true, &"_toxin_hit", [tp, sw, pid])

func _laser_tick(pos: Vector3, off: Vector3, sw: Dictionary, pid: int) -> void:
	FX.explosion(pos + off, 2.5)
	Game.damage_area(pos, sw["radius"], float(sw["dmg"]) / 6.0, "laser", pid, null, true)

func _nuke_hit(pos: Vector3, sw: Dictionary, pid: int) -> void:
	FX.nuke(pos)
	Veg.blast_trees(pos,float(sw["radius"]))
	Game.damage_area(pos, sw["radius"], float(sw["dmg"]) * 0.7, "artillery", pid, null, true)
	FX.toxin_cloud(pos, float(sw["radius"]) * 0.7, 10.0)
	for i in 10:
		_later(1.0 + i, &"_area", [pos, float(sw["radius"]) * 0.8, float(sw["dmg"]) * 0.03, "toxin", pid])

func _toxin_hit(tp: Vector3, sw: Dictionary, pid: int) -> void:
	FX.explosion(tp, 3.0, true)
	FX.toxin_cloud(tp, 6.0, 8.0)
	Game.damage_area(tp, 7.0, float(sw["dmg"]) / 6.0, "artillery", pid)

func _missile(from: Vector3, to: Vector3, dur: float, toxic: bool, action: StringName, args: Array, size := 1.0, arc := 70.0) -> void:
	var m = Node3D.new()
	Game.fx_root.add_child(m)
	var body = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.45
	cm.height = 4.0
	body.mesh = cm
	body.material_override = Models.mat(Color(0.75, 0.75, 0.72), 0.6, 0.4)
	body.scale = Vector3.ONE * size
	m.add_child(body)
	FX.trail(m, toxic)
	m.global_position = from
	var peak = (from + to) * 0.5 + Vector3(0, arc, 0)
	var tw = m.create_tween()
	tw.tween_method(_missile_step.bind(m, body, from, peak, to), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(m.queue_free)
	_later(dur, action, args)   # Einschlag im Spieltakt, der Flug ist nur Darstellung

## Spielstände dürfen ausschließlich vorgesehene Gefechtsaktionen auslösen.
func run_scheduled(action: StringName, args: Array) -> void:
	match action:
		&"_airstrike_drop", &"_paradrop", &"_barrage_shell", &"_area", &"_boom", &"_spawn_plane", &"_laser_tick", &"_nuke_hit", &"_toxin_hit", &"_charge_hit", &"_fire_drop", &"_rocket":
			callv(action, args)
		&"supply_drop":
			var events = get_parent().get_node_or_null("SkirmishEvents")
			if events != null:
				events.land_drop(args[0])

func _charge_hit(target_id: int, pos: Vector3, pid: int) -> void:
	var target = Game.obj(target_id)
	if is_instance_valid(target) and target.alive:
		pos = target.position
		target.take_damage(1400.0, pid, null)
	Game.damage_area(pos, 7.0, 260.0, "demolition", pid)
	Veg.blast_trees(pos,7.0)
	FX.explosion(pos + Vector3(0, 1.0, 0), 3.2)

func _missile_step(k: float, m: Node3D, body: MeshInstance3D, from: Vector3, peak: Vector3, to: Vector3) -> void:
	var a = from.lerp(peak, k)
	var b = peak.lerp(to, k)
	var p = a.lerp(b, k)
	var dir = p - m.global_position
	m.global_position = p
	if dir.length() > 0.01:
		body.global_basis = Basis(Quaternion(Vector3.UP, dir.normalized())).scaled(body.scale)
