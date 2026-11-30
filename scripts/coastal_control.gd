extends Node

const GOAL := 90
const LAND_RADIUS := 13.0
const SEA_RADIUS := 12.0
const EMPTY := -1
const CONTESTED := -2

var sites: Array[Dictionary] = []
var scores: Array[int] = [0, 0]
var winner := EMPTY
var _next_sample := 1.0

func setup() -> bool:
	var ports: Array[Vector2i] = []
	var bases: Array[Vector2i] = []
	for player in Game.players:
		var home: Vector3 = player["start"]
		var bay: Vector2 = Game.terrain.bay_center(Vector2(home.x, home.z))
		var port := Game.nearest_free(Game.world_to_cell(Vector3(bay.x, 0, bay.y)), 10, true)
		if not Game.is_free(port, true):
			return false
		ports.append(port)
		bases.append(Game.nearest_free(Game.world_to_cell(home)))
	if Game.astar_sea.get_id_path(ports[0], ports[1]).is_empty():
		return false
	var candidates: Array[Vector3] = []
	if Game.map_spec.get("shore_duel", false):
		for depot in Game.depots:
			if depot.kind == "gold":
				candidates.append(depot.position)
	else:
		var radius := float(load("res://scripts/maps.gd").sea_radius(Game.map_spec))
		for offset in [4.0, 10.0, 18.0, 28.0, 40.0]:
			for step in 24:
				var angle: float = TAU * step / 24.0
				candidates.append(Vector3(cos(angle), 0, sin(angle)) * (radius + offset))
		var p0: Vector3 = Game.players[0]["start"]
		var p1: Vector3 = Game.players[1]["start"]
		candidates.sort_custom(func(a, b): return absf(a.distance_to(p0) - a.distance_to(p1)) < absf(b.distance_to(p0) - b.distance_to(p1)))
	for center in candidates:
		var cell := Game.world_to_cell(center)
		var water_cell := Game.nearest_free(cell, 6, true)
		var land_cell := Game.nearest_free(cell, 4)
		if not Game.is_free(water_cell, true) or not Game.is_free(land_cell):
			continue
		var shore := Game.cell_center(land_cell)
		var sea := Game.cell_center(water_cell)
		if Game.flat_dist(shore, sea) > 14.0 or (not sites.is_empty() and Game.flat_dist(shore, sites[0]["land"]) < 38.0):
			continue
		if Game.astar_sea.get_id_path(ports[0], water_cell).is_empty():
			continue
		if Game.astar.get_id_path(bases[0], land_cell).is_empty() or Game.astar.get_id_path(bases[1], land_cell).is_empty():
			continue
		sites.append({
			"land": shore, "sea": sea, "rally": shore,
			"land_owner": EMPTY, "sea_owner": EMPTY,
			"name": "Küstenposten %d" % (sites.size() + 1),
		})
		if sites.size() == 2:
			return true
	return false

func _physics_process(_delta: float) -> void:
	if not Game.running or Game.game_over or Game.time < _next_sample:
		return
	_next_sample += 1.0
	for site in sites:
		var land_owner := _occupant(site["land"], LAND_RADIUS, false)
		var sea_owner := _occupant(site["sea"], SEA_RADIUS, true)
		site["land_owner"] = land_owner
		site["sea_owner"] = sea_owner
		if land_owner >= 0 and land_owner == sea_owner:
			scores[land_owner] += 1
	if scores[0] != scores[1] and maxi(scores[0], scores[1]) >= GOAL:
		winner = 0 if scores[0] > scores[1] else 1
		Game.game_over = true
		Game.match_ended.emit(Game.spectator or winner == Game.human)

func _occupant(center: Vector3, radius: float, naval: bool) -> int:
	var owner := EMPTY
	for unit in Game.units_near(center, radius):
		if not unit.alive or unit.flying or unit.naval != naval or unit.def["role"] != "combat":
			continue
		if owner != EMPTY and unit.owner_id != owner:
			return CONTESTED
		owner = unit.owner_id
	return owner

func color_of(owner: int, neutral: Color) -> Color:
	if owner == CONTESTED:
		return Color(1.0, 0.56, 0.25)
	if owner >= 0:
		return Game.players[owner]["color"].lightened(0.3)
	return neutral

func target_for(pid: int) -> Dictionary:
	var enemy := 1 - pid
	var home: Vector3 = Game.players[pid]["start"]
	var best := INF
	var target: Dictionary = sites[0]
	for site in sites:
		var distance := Game.flat_dist(home, site["land"])
		# Wer zurückliegt, bestreitet bevorzugt den gegnerischen Punkt.
		if scores[pid] < scores[enemy] and (site["land_owner"] == enemy or site["sea_owner"] == enemy):
			distance -= 120.0
		if distance < best:
			target = site
			best = distance
	return target
