extends SceneTree
## --mission=c3 --missionauto. Ein sichtbarer Gefechtsort am Passdorf.
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	for frame in 300:
		await process_frame
		if game.mission != null and game.mission.started:
			break
	var r = game.mission
	var folk = game.world.get_node("Folk")
	var animals = game.world.get_node("Animals")
	var people: Array = folk.folk.filter(func(f): return not f.militia)
	if people.is_empty() or animals.flocks.is_empty() or animals.herds.is_empty():
		push_error("Passdorf oder Tiere fehlen")
		quit(1)
		return
	var spot: Vector3 = game.sites.passdorf
	var a = r._atmosphere
	_check(people.all(func(f): return game.is_free(game.world_to_cell(f.node.position))), "Startplatz unzugänglich")
	var flock: Dictionary = animals.flocks.front()
	var herd: Dictionary = animals.herds.front()
	var far: Dictionary = animals.flocks.back()
	flock.anchor = spot + Vector3.RIGHT * 6
	herd.center = spot + Vector3.BACK * 9
	far.anchor = spot + Vector3.RIGHT * 120
	game.reveals.append({"pos": spot, "radius": 75.0, "until": game.time + 50, "pid": 0})
	game.update_fog()
	var count: int = game.units.size()
	game.last_combat_pos = spot
	game.last_combat_t = game.time
	a.tick()
	for person in people:
		print("WEG ", person.pos, " bis ", person.get("escape"), " verborgen ", person.hide)
	_check(people.any(func(f): return f.has("escape") and f.pos.distance_to(f.escape) > 2), "Keine freie Fluchtroute")
	_check(folk.folk.all(func(f): return not f.militia or not f.has("escape")), "Wache verlässt den Posten")
	_check(flock.has("lift") and not far.has("lift") and herd.has("alarm"), "Lokale Reaktion der Tiere fehlt")
	_check(game.units.size() == count, "Zusätzliche Spieleinheit entstanden")
	var start: float = game.time
	while game.time - start < 3.0:
		await physics_frame
	_check(people.all(func(f): return f.hide > 0 and not f.node.visible), "Bewohner erreichen Schutz nicht")
	_check(herd.flee_t > 0.0, "Herde reagiert nicht")
	while game.time - start < 18.0:
		await physics_frame
	_check(people.any(func(f): return f.node.visible and not f.has("escape")), "Bewohner kehren nicht zurück")
	print("UMGEBUNG ", people.size(), " Bewohner, Fehler ", errors)
	quit(1 if errors else 0)
