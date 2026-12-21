extends RefCounted
## Ein gemeinsamer Vorgang für beide Soldaten. Keine Abhängigkeit von
## Kamera, Animation, Bildrate oder lokalen Zufallszahlen.
const GRIP_DISTANCE := 1.06
const SPEED := 1.75
var patient
var helper
var start: Vector3
var approach: Vector3
var grip: Vector3
var goal: Vector3
var source: Vector3
var began: float
var ready: float
var duration: float
var check_at := 0.0

static func available(u) -> bool:
	return is_instance_valid(u) and Game.Squad.on_foot(u) and u.rescue == null and not u.def.hero \
		and u.def.model in ["inf","inf_at"] and u.order in ["idle","guard"] and u.path.is_empty() \
		and u.path_wait == 0 and u.speed_now < 0.5 and u.waypoints.is_empty() and u.stun_until <= Game.time \
		and u.rescue_retry <= Game.time and not u.has_meta("truce")

static func clear_path(a: Vector3, b: Vector3) -> bool:
	var cell := Game.world_to_cell(b)
	return absf(a.y-b.y)<1.15 and Game.is_free(cell) and Game.line_clear(Game.world_to_cell(a),cell)

func _safe(at: Vector3) -> bool:
	return Game.field_cover.protected_from(at,source) or Game.Squad.screened(patient,source,at)

func _free(a: Vector3, b: Vector3, neighbors: Array) -> bool:
	if not clear_path(a,b):
		return false
	for other in neighbors:
		if other==patient or other==helper or not other.alive or other.flying or other.carrier!=null or other.garrison>=0:
			continue
		var point := Geometry3D.get_closest_point_to_segment(other.position,a,b) if not a.is_equal_approx(b) else a
		if Game.flat_dist(other.position,point)<other.radius+0.43:
			return false
	return true

func begin(u, threat: Vector3) -> bool:
	if not available(u):
		return false
	u.rescue_retry = Game.time+0.75
	start = u.position
	source = threat
	patient = u
	var neighbors := Game.units_near(start,9.0)
	var score := INF
	for ally in neighbors:
		if ally==u or ally.owner_id!=u.owner_id or not available(ally) or ally.pinned or ally.def.model!="inf" \
				or ally.hp<=ally.max_hp*0.35 or ally.cover_goal.is_finite() or ally.burst_left>0:
			continue
		var d := start.distance_to(ally.position)
		if d>3.5 or not clear_path(ally.position,start):
			continue
		var cost := d if ally.def.get("medic",false) else d+4.0
		if cost<score:
			helper = ally
			score = cost
	if helper==null:
		return false
	approach = helper.position
	goal = Vector3.INF
	score = INF
	var origin := Game.world_to_cell(start)
	for z in range(-2,3):
		for x in range(-2,3):
			var cell := origin+Vector2i(x,z)
			if not Game.is_free(cell) or Game.field_cover.wrecks.has(cell):
				continue
			var point := Game.cell_center(cell)
			var dist := start.distance_to(point)
			if dist<1.4 or dist>5.0 or point.distance_to(source)<start.distance_to(source)-0.5:
				continue
			var dir := (point-start).normalized()
			if (approach-start).dot(dir)<-0.1:
				continue # Helfer darf nicht durch den Patienten laufen.
			var hand := start+dir*GRIP_DISTANCE
			var end := point+dir*GRIP_DISTANCE
			if patient.order=="guard" and Game.flat_dist(patient.guard_pos,point)>3.5:
				continue
			if helper.order=="guard" and Game.flat_dist(helper.guard_pos,end)>3.5:
				continue
			var cost := dist+approach.distance_to(hand)*0.45
			if cost>=score or not _safe(point) or not _free(start,end,neighbors) or not _free(approach,hand,neighbors):
				continue
			score = cost
			goal = point
			grip = hand
	if not goal.is_finite():
		return false
	began = Game.time
	ready = began+0.26+approach.distance_to(grip)/4.2
	duration = start.distance_to(goal)/SPEED
	if helper._infantry_detail!=null:
		helper._infantry_detail.stow_weapon(true)
	for member in [patient,helper]:
		member.rescue = self
		member.cover_goal = Vector3.INF
		member._dive_at = -99.0
		member.burst_left = 0
		member.want = Vector3.ZERO
		member.speed_now = 0.0
	return true

func release(arrived := false) -> void:
	if is_instance_valid(helper) and helper._infantry_detail!=null:
		helper._infantry_detail.stow_weapon(false)
	for u in [patient,helper]:
		if is_instance_valid(u) and u.rescue==self:
			u.rescue = null
			u.rescue_retry = Game.time+3.0
			u.speed_now = 0.0
			u._foot_state = -1
			if arrived:
				u.shelter_until = Game.time+3.0
				if not u._in_fire_range(u.target):
					u.target = null
			if u.order=="idle":
				u.guard_pos = u.position
				u._formation_slot = Vector3.INF

func step(u, delta: float) -> bool:
	for member in [patient,helper]:
		if not is_instance_valid(member) or not Game.Squad.on_foot(member) or member.order not in ["idle","guard"] \
				or member.stun_until>Game.time or member.owner_id!=patient.owner_id:
			release()
			return false
	if helper.pinned or not Game.field_cover.enabled:
		release()
		return false
	if Game.time>ready+duration+0.12:
		release(true)
		return false
	if Game.time>=check_at:
		check_at = Game.time+0.15
		var end := goal+(grip-start)
		var neighbors := Game.units_near(patient.position,9.0)
		if not _safe(goal) or not _free(patient.position,goal,neighbors) or not _free(helper.position,end,neighbors):
			release()
			return false
	var t := clampf((Game.time-ready)/duration,0.0,1.0)
	var catch_up := clampf((Game.time-began)/(ready-began-0.21),0.0,1.0)
	var next := start.lerp(goal,t)
	if u==helper:
		next = approach.lerp(grip,catch_up)+(goal-start)*t
	next.y = Game.terrain.ground_y(next.x,next.z)
	if not clear_path(u.position,next):
		release()
		return false
	u.speed_now = Game.flat_dist(u.position,next)/delta
	var dir := start-goal
	if u==helper and catch_up<0.85:
		dir = grip-approach
	u.heading = rotate_toward(u.heading,atan2(dir.x,dir.z),delta*10.0)
	u._apply_position(next)
	u.cd -= delta
	Game.Tactics.relax(u,delta,Game.time)
	u._regen(delta)
	u._animate(delta)
	return true

func pose(u) -> StringName:
	if u==patient:
		return &"field/Dragged"
	return &"LowWalk" if Game.time<ready-0.21 else &"field/Pull"
