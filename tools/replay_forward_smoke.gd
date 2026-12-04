extends SceneTree
## godot --headless --script res://tools/replay_forward_smoke.gd

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, reason: String) -> bool:
	if not ok:
		push_error(reason)
		quit(1)
	return ok

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var game = root.get_node("Game")
	var replay := {"cfg": {"map": load("res://scripts/maps.gd").preset(41), "faction": "west", "enemies": 1,
		"difficulty": 1, "spectate": false, "net": {"factions": ["west", "red"], "humans": [0, 1], "seed": 41}},
		"ticks": 360, "cmds": [], "sums": {}, "drops": []}
	load("res://scripts/replay_menu.gd").start(game.hud, replay)
	var unit = game.units.filter(func(u): return u.owner_id == 0).front()
	replay.cmds.append([60, 0, ["stop", [game.nid(unit)]]])
	replay.cmds.append([180, 0, ["stop", [game.nid(unit)]]])
	var slider: HSlider = game.hud.root.find_child("Vorspulziel", true, false)
	var go: Button = game.hud.root.find_child("Vorspulen", true, false)
	slider.value = 2.0
	if not _check(not go.disabled and go.text == "Bis 0:02 vorspulen", "Zielzeit fehlt in der Bedienleiste."):
		return
	go.pressed.emit()
	var deadline := Time.get_ticks_msec() + 20000
	while game.lockstep.tick < 120 or game.running:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Die Wiederholung hält nicht am Ziel."):
			return
	await create_timer(0.3, true, false, true).timeout
	if not _check(game.lockstep.tick == 120 and game.lockstep._play_i == 1, "Der Sprung überspringt Befehle oder stoppt am falschen Takt."):
		return
	var original_checksum: int = game.lockstep.checksum()
	game.lockstep.set_replay_speed(4)
	while game.lockstep.tick < 200:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Weiterlaufen nach dem Sprung ist fehlgeschlagen."):
			return
	if not _check(game.lockstep._play_i == 2, "Der Befehl nach dem Sprung fehlt."):
		return
	slider.value = 1.0
	slider.value = 2.0
	if not _check(go.text == "Zurück zu 0:02", "Früherer Zielzeitpunkt fehlt in der Bedienleiste."):
		return
	go.pressed.emit()
	await scene_changed
	deadline = Time.get_ticks_msec() + 20000
	while game.lockstep.tick < 120 or game.running:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Der Rücksprung hält nicht am Ziel."):
			return
	if not _check(game.lockstep.tick == 120 and game.lockstep._play_i == 1 and game.lockstep.checksum() == original_checksum,
		"Rücksprung muss an derselben Zeit denselben Spielstand herstellen."):
		return
	game.lockstep.leave()
	print("WIEDERHOLUNG Takt 120 vorwärts und rückwärts erreicht, Prüfsumme identisch.")
	quit()
