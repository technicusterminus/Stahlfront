extends RefCounted
## Hilfe beruht auf dem gemeinsamen Spielzustand, nicht auf der Kamerasicht.
const TANKS := ["tank","heavy_tank","laser_tank","flame_tank","scorpion"]
const AID_RADIUS := 5.0
const AID_PAUSE := 3.0
const AID_FRACTION := 0.03

static func on_foot(u) -> bool:
	return u.alive and u.carrier == null and u.garrison < 0 and not u.is_vehicle and not u.flying

static func treat() -> void:
	var treated := {}
	for medic in Game.units:
		if not medic.def.get("medic",false) or medic.rescue!=null or not on_foot(medic) or medic.pinned or Game.time < medic.stun_until:
			continue
		if medic.order not in ["idle","guard","attackmove"] or medic.speed_now > 0.4 or not medic.path.is_empty() \
				or medic.path_wait > 0 or is_instance_valid(medic.target) or medic.cover_goal.is_finite() \
				or Game.time-maxf(medic.last_hit_t,medic._last_fire_t) < AID_PAUSE:
			continue
		var patient = null
		var lowest := 1.0
		for other in Game.comrades_near(medic.position,AID_RADIUS,medic.owner_id):
			if other == medic or other.rescue!=null or not on_foot(other) or treated.has(other) or other.pinned or other.speed_now > 0.4:
				continue
			if Game.time-maxf(other.last_hit_t,other._last_fire_t) < AID_PAUSE:
				continue
			var fraction: float = other.hp/other.max_hp
			if fraction >= lowest or not Game.line_clear(Game.world_to_cell(medic.position),Game.world_to_cell(other.position)):
				continue
			patient = other
			lowest = fraction
		if patient == null:
			continue
		treated[patient] = true
		patient.hp = minf(patient.max_hp,patient.hp + patient.max_hp*AID_FRACTION)
		medic.treating_until = Game.time+0.55
		var toward: Vector3 = patient.position-medic.position
		medic.heading = atan2(toward.x,toward.z)
		patient.treated_until = Game.time+0.55
		if patient.visible and Game.is_visible_cell(patient.position) and DisplayServer.get_name() != "headless":
			_show_aid(patient)

static func _show_aid(patient) -> void:
	var mark := Label3D.new()
	mark.text = "+"
	mark.font_size = 56
	mark.pixel_size = 0.012
	mark.outline_size = 9
	mark.outline_modulate = Color("#18372f")
	mark.modulate = Color("#66ffbc")
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	patient.add_child(mark)
	mark.position.y = 2.15
	var fade := mark.create_tween()
	fade.tween_property(mark,"position:y",2.65,0.48)
	fade.parallel().tween_property(mark,"modulate:a",0.0,0.26).set_delay(0.22)
	fade.parallel().tween_property(mark,"outline_modulate:a",0.0,0.26).set_delay(0.22)
	fade.tween_callback(mark.queue_free)

## Nur die Silhouette zwischen Schütze und Fußsoldat zählt.
static func screened(unit, source: Vector3, at := Vector3.INF) -> bool:
	if not at.is_finite():
		at = unit.position
	var ray: Vector3 = source-at
	ray.y = 0.0
	var distance := ray.length()
	if distance < 1.5 or source.y-at.y > distance*0.45:
		return false
	ray /= distance
	for tank in Game.comrades_near(at,6.0,unit.owner_id):
		if not tank.is_vehicle or tank.def.model not in TANKS or tank.carrier != null:
			continue
		var offset: Vector3 = tank.position-at
		var along := offset.dot(ray)
		if along > 1.0 and along < distance-0.6 and absf(offset.y)<1.5 and absf(offset.cross(ray).y) < tank.radius*0.78:
			return true
	return false

## Ein freier Schütze deckt den Kameraden. Direkte Ziele, laufende
## Marschbefehle und die Reichweite eines Wachpostens bleiben verbindlich.
static func cover_fire(unit, attacker) -> void:
	var nearest := INF
	var shooter = null
	for ally in Game.comrades_near(unit.position,8.0,unit.owner_id):
		if ally == unit or ally.rescue!=null or not on_foot(ally) or ally.pinned or ally.def.model != "inf" or ally.has_meta("truce"):
			continue
		if ally.order not in ["idle","guard","attackmove"] or is_instance_valid(ally.target) or ally.cover_goal.is_finite() \
				or Game.time < ally.stun_until or ally.path_wait > 0 or ally.burst_left > 0 or not ally._in_fire_range(attacker):
			continue
		if ally.order == "guard" and Game.flat_dist(ally.guard_pos,attacker.position) > ally._scan_range()+attacker.radius:
			continue
		var d: float = ally.position.distance_squared_to(unit.position)
		if d < nearest:
			nearest = d
			shooter = ally
	if shooter != null:
		shooter.target = attacker
		shooter.support_until = Game.time+1.25
