extends SceneTree
## Gestaffelte Gruppenbefehle: zwei gleiche Läufe müssen dieselbe Prüfsumme liefern (Lockstep),
## und ein Spielstand mitten in der Staffelung muss alle Einheiten weiterfahren lassen.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/group_orders_check.gd -- --autostart --map=41 --noevents --seed=41 --aiseed=41

var game
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("GRUPPE ", "OK " if ok else "FEHLER ", label)
	errors += 0 if ok else 1

func _start() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	while not game.running:
		await physics_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)

func _order(cmd_name: String) -> Array:
	var home: Vector3 = game.players[0].start
	var faction: String = game.players[0].faction
	var us: Array = []
	for i in 120:
		var c: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(-7 + i % 15, -7 + i / 15))
		us.append(game.spawn_unit(faction + ("_inf" if i % 2 == 0 else "_tank"), 0, game.cell_center(c)))
	for i in 5:
		await physics_frame
	var ids: Array = us.map(func(u): return game.nid(u))
	if cmd_name == "move":
		var goals: Array = []
		for i in us.size():
			goals.append(Vector3(-home.x * 0.6 + float(i % 15) * 2.0, 0, -home.z * 0.6 + float(i / 15) * 2.0))
		game.issue(["move", ids, goals, false])
	else:
		var foe = game.spawn_unit("shadow_tank" if faction != "shadow" else "west_tank", 1, game.cell_center(game.nearest_free(game.world_to_cell(-home * 0.6))))
		foe.hp = 1e9
		game.issue(["attack", ids, game.nid(foe)])
	return us

func _run() -> void:
	for cmd_name in ["move", "attack"]:
		var sums: Array = []
		for run in 2:
			await _start()
			await _order(cmd_name)
			for i in 180:
				await physics_frame
			sums.append(game.lockstep.checksum())
		check(sums[0] == sums[1], "%s: zwei Läufe, Prüfsumme %s / %s" % [cmd_name, sums[0], sums[1]])

	await _start()
	await physics_frame
	await physics_frame
	check(Engine.max_physics_steps_per_frame == 2, "Einzelspiel holt höchstens 2 Takte je Bild nach (%d)" % Engine.max_physics_steps_per_frame)
	Engine.time_scale = 8.0
	for i in 12:
		await physics_frame
	check(Engine.max_physics_steps_per_frame == 8, "Zeitraffer darf aufholen (%d)" % Engine.max_physics_steps_per_frame)
	Engine.time_scale = 1.0
	var us: Array = await _order("move")
	await physics_frame
	await physics_frame
	var waiting := us.filter(func(u): return u.path_wait > 0).size()
	check(waiting > 0, "Befehl wird gestaffelt (%d warten)" % waiting)
	var ids: Array = us.map(func(u): return game.nid(u))
	var state: Dictionary = load("res://scripts/match_state.gd").capture(current_scene)
	current_scene.start_match(state.cfg, state)
	await physics_frame
	var back: Array = ids.map(func(i): return game.obj(i)).filter(func(u): return u != null)
	check(back.size() == us.size() and back.filter(func(u): return u.path_wait > 0).size() > 0, "Spielstand behält wartende Einheiten")
	var from: Array = back.map(func(u): return u.position)
	for i in 90:
		await physics_frame
	var moved := 0
	for i in back.size():
		moved += 1 if back[i].position.distance_to(from[i]) > 0.05 else 0
	check(back.all(func(u): return u.path_wait == 0) and moved >= back.size() - 3, "Nach dem Laden fahren %d von %d" % [moved, back.size()])
	print("GRUPPE Fehler ", errors)
	quit(1 if errors else 0)
