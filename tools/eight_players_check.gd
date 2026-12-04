extends SceneTree
## Acht Parteien: Auf ausgewählten Karten stehen acht Basen mit eigenen Farben, alle sind über Land erreichbar.
## godot --headless --path . --script res://tools/eight_players_check.gd [-- --alle|--kueste]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var main = current_scene
	var game = root.get_node("Game")
	var maps = load("res://scripts/maps.gd")
	var picks: Array = [2, 6, 10, 14, 18, 22, 26, 30, 34, 38]
	if main.args.has("alle"):
		picks = range(1, maps.presets().size() + 1)
	elif main.args.has("kueste"):
		picks = [41, 42, 43]
	var fails := 0
	for i in picks:
		var sp: Dictionary = maps.preset(i)
		main.start_match({"map": sp, "faction": "west", "enemies": 7, "difficulty": 1, "spectate": true, "ai_seed": 41})
		await physics_frame
		var players: Array = game.players.filter(func(p): return not p.get("neutral", false))
		var colors := {}
		for p in players:
			colors[p["color"].to_html()] = true
		var hqs: Array = game.buildings.filter(func(b): return b.alive and b.def["role"] == "hq")
		var unreachable := 0
		var supply_distances := []
		var supply_paths := []
		var supplies := {}
		for p in players:
			var depot = game.nearest_supply_depot(p.start)
			if depot == null:
				unreachable += 1
				continue
			supplies[depot.get_instance_id()] = true
			var from_supply: Vector2i = game.nearest_free(game.world_to_cell(p.start + Vector3(0, 0, 10)))
			var to_supply: Vector2i = game.nearest_free(game.world_to_cell(depot.position))
			var path = game.astar.get_id_path(from_supply, to_supply)
			if path.is_empty():
				unreachable += 1
			var length := 0.0
			for step in range(1, path.size()):
				length += game.flat_dist(game.cell_center(path[step - 1]), game.cell_center(path[step]))
			supply_paths.append(snappedf(length, 0.1))
			supply_distances.append(snappedf(game.flat_dist(p.start, depot.position), 0.1))
		var from: Vector2i = game.nearest_free(game.world_to_cell(players[0]["start"] + Vector3(0, 0, 10)))
		for p in players.slice(1):
			var to: Vector2i = game.nearest_free(game.world_to_cell(p["start"] + Vector3(0, 0, 10)))
			if game.astar.get_id_path(from, to).is_empty():
				unreachable += 1
		var ok: bool = players.size() == 8 and hqs.size() == 8 and colors.size() == 8 and supplies.size() == 8 and unreachable == 0
		if not ok:
			fails += 1
		print("ACHT %s %2d %-22s Größe %d Parteien %d Basen %d Farben %d unerreichbar %d" % ["OK  " if ok else "FEHL", i, sp["name"], int(main.map_spec["size"]), players.size(), hqs.size(), colors.size(), unreachable])
		print("NACHSCHUB Karte %d, Vorkommen %d, Abstände %s" % [i, supplies.size(), str(supply_distances)])
		print("WEGLÄNGEN Karte %d, %s" % [i, str(supply_paths)])
	# zurück zum Duell: wieder die normale Karte
	main.start_match({"map": maps.preset(2), "faction": "west", "enemies": 1, "difficulty": 1, "spectate": true})
	await physics_frame
	var ai_count: int = main.get_children().filter(func(child): return child.get_script() == load("res://scripts/ai.gd")).size()
	if main.map_spec.has("seats") or game.players.size() > 3 or ai_count != 2:
		fails += 1
		print("ACHT FEHL Duell nach Achterpartie")
	print("ACHT %s" % ("ok" if fails == 0 else "%d Fehler" % fails))
	quit(1 if fails else 0)
