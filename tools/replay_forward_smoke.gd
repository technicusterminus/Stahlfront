extends SceneTree
## godot --headless --script res://tools/replay_forward_smoke.gd
## --recorded verwendet die neueste LAN-Aufzeichnung des aktuellen Testprofils.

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
	var recorded := "--recorded" in OS.get_cmdline_user_args()
	if recorded:
		var store = load("res://scripts/replay.gd")
		var files: Array = store.files()
		if not _check(not files.is_empty(), "Es fehlt eine LAN-Aufzeichnung für den Test."):
			return
		replay = store.load_file(files.front())
		if not _check(int(replay.get("ticks", 0)) >= 2160 and replay.get("version") == store.version()
			and replay.get("sums", {}).has(720) and not replay.get("cmds", []).is_empty(),
			"Die aktuelle LAN-Aufzeichnung braucht mindestens 36 Sekunden, Befehle und Prüfsummen."):
			return
	load("res://scripts/replay_menu.gd").start(game.hud, replay)
	if not recorded:
		var unit = game.units.filter(func(u): return u.owner_id == 0).front()
		replay.cmds.append([60, 0, ["stop", [game.nid(unit)]]])
		replay.cmds.append([180, 0, ["stop", [game.nid(unit)]]])
	var target := 12 if recorded else 2
	var target_tick := target * 60
	var resume_tick := 2040 if recorded else 200
	var expected_commands: int = replay.cmds.filter(func(entry): return int(entry[0]) < target_tick).size()
	var target_text := "0:%02d" % target
	var slider: HSlider = game.hud.root.find_child("Vorspulziel", true, false)
	var go: Button = game.hud.root.find_child("Vorspulen", true, false)
	slider.value = target
	if not _check(not go.disabled and go.text == "Bis %s vorspulen" % target_text, "Zielzeit fehlt in der Bedienleiste."):
		return
	go.pressed.emit()
	var deadline := Time.get_ticks_msec() + 20000
	while game.lockstep.tick < target_tick or game.running:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Die Wiederholung hält nicht am Ziel."):
			return
	await create_timer(0.3, true, false, true).timeout
	if not _check(game.lockstep.tick == target_tick and game.lockstep._play_i == expected_commands, "Der Sprung überspringt Befehle oder stoppt am falschen Takt."):
		return
	var original_checksum: int = game.lockstep.checksum()
	game.lockstep.set_replay_speed(4)
	while game.lockstep.tick < resume_tick:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Weiterlaufen nach dem Sprung ist fehlgeschlagen."):
			return
	if not _check(game.lockstep._play_i > expected_commands and game.lockstep._play_ok, "Befehle nach dem Sprung fehlen oder die Original-Prüfsummen weichen ab."):
		return
	slider.value = 1.0
	slider.value = target
	if not _check(go.text == "Zurück zu %s" % target_text, "Früherer Zielzeitpunkt fehlt in der Bedienleiste."):
		return
	go.pressed.emit()
	await scene_changed
	deadline = Time.get_ticks_msec() + 20000
	while game.lockstep.tick < target_tick or game.running:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Der Rücksprung hält nicht am Ziel."):
			return
	if not _check(game.lockstep.tick == target_tick and game.lockstep._play_i == expected_commands
		and game.lockstep._play_ok and game.lockstep.checksum() == original_checksum,
		"Rücksprung muss an derselben Zeit denselben Spielstand herstellen."):
		return
	game.lockstep.leave()
	print("WIEDERHOLUNG Takt ", target_tick, " vorwärts und rückwärts erreicht, Prüfsumme identisch. LAN-Aufzeichnung=", recorded)
	quit()
