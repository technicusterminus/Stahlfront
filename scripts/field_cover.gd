extends RefCounted
## Simulationsdaten bleiben unabhängig von Sichtbarkeit, Kamera und Effektdauer.
const FACTOR := 0.72
const WRECK_LIFE := 10.0
var enabled := true
var report := {}
var walls := {}
var houses := {}
var wrecks := {}
var _cleanup := 0.0

func index_houses() -> void:
	houses.clear()
	for house in Game.strongholds:
		for cell in house.cells:
			houses[cell] = house

func register_wreck(at: Vector3) -> void:
	wrecks[Game.world_to_cell(at)] = {"at":at,"until":Game.time+WRECK_LIFE}

func expire(now: float) -> void:
	if wrecks.is_empty() or now<_cleanup:
		return
	_cleanup = now+1.0
	for cell in wrecks.keys():
		if wrecks[cell].until<=now:
			wrecks.erase(cell)

func protected_from(at: Vector3, source: Vector3) -> bool:
	var dir := Vector3(source.x-at.x,0,source.z-at.z)
	var distance := dir.length()
	if distance<1.4 or source.y-at.y>distance*0.45:
		return false
	dir /= distance
	if Game.terrain.craters.protects(Game.terrain,at,dir,distance,source.y-at.y):
		return true
	var previous := Vector2i(-1,-1)
	for i in 6:
		var along := 0.65+0.52*i
		if along>=distance-0.45:
			break
		var cell := Game.world_to_cell(at+dir*along)
		if cell==previous:
			continue
		previous = cell
		var wall = walls.get(cell)
		if is_instance_valid(wall) and wall.complete and wall.alive:
			return true
		if houses.has(cell) and houses[cell].hp>0.0:
			return true
		if wrecks.has(cell) and wrecks[cell].until>Game.time:
			var offset: Vector3 = wrecks[cell].at-at
			var projection := offset.dot(dir)
			if projection>0.85 and projection<distance-0.45 and absf(offset.cross(dir).y)<1.25 and absf(offset.y)<1.4:
				return true
	return false

func choose(unit, source: Vector3) -> Vector3:
	var start: Vector3 = unit.position
	var origin := Game.world_to_cell(start)
	var best := Vector3.INF
	var score := 4.5*4.5
	var neighbors := Game.units_near(start,6.0)
	for z in range(-2,3):
		for x in range(-2,3):
			var cell := origin+Vector2i(x,z)
			if not Game.is_free(cell) or (wrecks.has(cell) and wrecks[cell].until>Game.time):
				continue
			var point: Vector3 = Game.terrain.craters.candidate(cell)
			if not point.is_finite():
				if cell==origin:
					continue
				point = Game.cell_center(cell)
			var cost := point.distance_squared_to(start)
			if cost>=score or absf(point.y-start.y)>1.2 or point.distance_to(source)<start.distance_to(source)-0.6:
				continue
			if unit.order=="guard" and Game.flat_dist(unit.guard_pos,point)>3.5:
				continue
			if not protected_from(point,source) or not Game.line_clear(origin,cell):
				continue
			var occupied := false
			for other in neighbors:
				if other==unit or not other.alive or other.flying or other.garrison>=0:
					continue
				if Game.flat_dist(other.position,point)<other.radius+unit.radius or (other.cover_goal.is_finite() and Game.flat_dist(other.cover_goal,point)<other.radius+unit.radius):
					occupied = true
					break
			if not occupied:
				best = point
				score = cost
	return best

func on_hit(unit, source: Vector3) -> void:
	if unit.suppress>=0.5 and Game.time>=unit.cover_retry and unit.order in ["idle","guard","attackmove","attack"]:
		unit.cover_retry = Game.time+0.85
		unit.cover_source = source
		unit.cover_goal = choose(unit,source)
		if report.has(unit.owner_id):
			report[unit.owner_id].searches += 1
			if unit.cover_goal.is_finite():
				report[unit.owner_id].goals += 1
		if unit.cover_goal.is_finite():
			unit.cover_until = Game.time+2.2
			if Game.terrain.craters.depth(Game.terrain,unit.cover_goal)>=0.20:
				unit.shelter_until = unit.cover_until
