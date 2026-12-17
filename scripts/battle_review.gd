extends RefCounted

const SAMPLE_INTERVAL := 20.0
const KEY_BUILDINGS := ["hq", "supply", "barracks", "factory", "airfield", "dock", "tech", "super", "relay", "aid", "reclaim"]

var snapshots: Array[Dictionary] = []
var events: Array[Dictionary] = []
var count_combat := false
var combat_losses := {}
var _next_sample := 0.0

func count_loss(victim) -> void:
	if victim.is_unit and victim.def.role == "combat":
		var id: String = victim.def.id
		combat_losses[id] = combat_losses.get(id,0) + 1

func sample(time: float, players: Array, units: Array, buildings: Array, scores: Array, force := false) -> void:
	if time < _next_sample and not force:
		return
	_next_sample = time + SAMPLE_INTERVAL
	var sides: Array[Dictionary] = []
	for p in players:
		sides.append({
			"name": p["name"], "army": 0, "collectors": 0, "production": 0,
			"income": int(p["income"]), "losses": p["losses"],
			"points": scores[p["id"]] if p["id"] < scores.size() else -1,
		})
	for unit in units:
		if not unit.alive:
			continue
		if unit.def["role"] == "harvester":
			sides[unit.owner_id]["collectors"] += 1
		elif unit.weapon != null:
			sides[unit.owner_id]["army"] += 1
	for building in buildings:
		if building.alive and building.complete and not building.def["produces"].is_empty():
			sides[building.owner_id]["production"] += 1
	var entry := {"time": int(time), "players": sides}
	if not snapshots.is_empty() and snapshots[-1]["time"] == entry["time"]:
		snapshots[-1] = entry
	else:
		snapshots.append(entry)

func record_loss(time: float, pid: int, name_of_object: String, role: String, building: bool, killer_pid := -1, source = null) -> void:
	if not ((building and role in KEY_BUILDINGS) or (not building and role == "harvester")):
		return
	var event := {"time": int(time), "player": pid, "object": name_of_object,
		"kind": "Gebäudeverlust" if building else "Sammlerverlust"}
	if killer_pid >= 0:
		event["attacker"] = killer_pid
		if is_instance_valid(source):
			event["source"] = source.def["name"]
	events.append(event)

func save(map_name: String) -> String:
	var directory := "user://gefechtsberichte"
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return ""
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "%s/%s-%d.json" % [directory, stamp, Time.get_ticks_msec()]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify({"map": map_name, "samples": snapshots, "events": events}, "\t"))
	return ProjectSettings.globalize_path(path) if file.get_error() == OK else ""
