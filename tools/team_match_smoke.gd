extends SceneTree
## Ein Prozess mit --teamhost und drei mit --teamjoin. --bots prüft zwei Menschen gegen zwei KIs,
## --solo das unveränderte Duell. Alle Instanzen verwenden dieselbe Variante und --lobby=manuell.

var results: Array[bool] = []
var deadline: int

func _initialize() -> void:
	_run.call_deferred()

func _wait_for(condition: Callable, failure: String) -> bool:
	while not condition.call():
		await process_frame
		if Time.get_ticks_msec() >= deadline:
			push_error(failure)
			quit(1)
			return false
	return true

func _check(ok: bool, failure: String) -> bool:
	if not ok:
		push_error(failure)
		quit(1)
	return ok

func _run() -> void:
	deadline = Time.get_ticks_msec() + 180000
	if DisplayServer.get_name() == "headless":
		root.content_scale_size = Vector2i(1280, 720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	var game = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	var host := args.has("--teamhost")
	var solo := args.has("--solo")
	var bots := args.has("--bots")
	var humans := 2 if solo or bots else 4
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	if not await _wait_for(func(): return game.hud != null and game.hud.has_node("Lobby"), "Lobby fehlt."):
		return
	var lobby = game.hud.get_node("Lobby")
	game.match_ended.connect(func(won): results.append(won))
	var expected := [0, 0] if solo else ([1, 1, 2, 2] if bots else [1, 2, 1, 2])
	if host:
		lobby.fac_pick.select(0)
		lobby.host_btn.pressed.emit()
		if not _check(lobby.is_host, "Lobby ließ sich nicht eröffnen."):
			return
		print("TEAMLobby bereit")
		if not await _wait_for(func(): return lobby.guests.size() == humans - 1, "Gäste fehlen."):
			return
		if bots:
			for i in 2:
				lobby.bot_row.get_child(0).pressed.emit()
		for i in expected.size():
			lobby.team_picks[i].select(1)
			lobby.team_picks[i].item_selected.emit(1)
		if not _check(lobby.start_btn.disabled, "Alleinige Mannschaft konnte starten."):
			return
		for i in expected.size():
			lobby.team_picks[i].select(expected[i])
			lobby.team_picks[i].item_selected.emit(expected[i])
		if not _check(not lobby.start_btn.disabled, "Gültige Aufstellung gesperrt."):
			return
		await process_frame
		await process_frame
		for button in [lobby.host_btn, lobby.team_picks[expected.size() - 1], lobby.start_btn]:
			if not _check(root.get_visible_rect().encloses(button.get_global_rect()), "Eine Lobby-Schaltfläche liegt außerhalb des Fensters."):
				return
		seed(41)
		lobby.start_btn.pressed.emit()
	else:
		lobby.fac_pick.select(2)
		lobby.ip_edit.text = "127.0.0.1"
		lobby.join_btn.pressed.emit()
	if not await _wait_for(func(): return game.running and game.time > 0.5, "Partie nicht gestartet."):
		return
	var ls = game.lockstep
	var me: int = game.human
	var team: int = expected[me]
	ls._rec.path = "res://.godot/teamtest_%d.sfw" % OS.get_process_id()
	if not _check(game.players.map(func(p): return p.team) == expected, "Teameinteilung unterscheidet sich."):
		return
	if bots:
		for i in [2, 3]:
			var ai = current_scene.get_node("AI_%d" % i)
			var rng_state: int = ai.rng.state
			var previous_target: int = ai.target_pid
			ai._repick_target()
			var enemy_selected: bool = ai.target_pid in [0, 1]
			ai.rng.state = rng_state
			ai.target_pid = previous_target
			if not _check(enemy_selected, "KI hat den Verbündeten gewählt."):
				return
	for p in game.players:
		if p.id == me:
			continue
		var friendly: bool = team > 0 and team == p.team
		var other = game.units.filter(func(u): return u.owner_id == p.id).front()
		if not _check(game.is_visible_cell(p.start) == friendly and game.enemies(me, p.id) != friendly, "Sicht oder Zugehörigkeit falsch."):
			return
		var hq = game.buildings.filter(func(b): return b.owner_id == p.id).front()
		var firing_position: Vector3 = hq.position + Vector3.RIGHT * (hq.radius + 4.0)
		var target = game.find_target(me, firing_position, 6.0, false, true)
		var correct_target: bool = target == null if friendly else (target != null and target.owner_id == p.id)
		if not _check(correct_target, "Zielauswahl auf Platz %d gegenüber Platz %d falsch." % [me + 1, p.id + 1]):
			return
		if not _check(not game.ctrl.own(other), "Platz %d erhält fremde Befehlsrechte." % (me + 1)):
			return
	if host:
		game.issue(["unlock", "reveal"])
	if not await _wait_for(func(): return game.players[0].unlocked.has("reveal"), "Freigabe der Aufklärung fehlt."):
		return
	var map = game.hud.minimap
	var scan_pos := Vector3.ZERO
	if host:
		var power: Dictionary = game.powers.by_id(0, "reveal")
		game.hud._use_power(power)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = map.w2m(scan_pos)
		map._gui_input(click)
	if not await _wait_for(func(): return game.players[0].ready_at.has("reveal"), "Der Klick auf die Minikarte ist nicht bei allen angekommen."):
		return
	game.update_fog()
	if not _check(game.is_visible_cell(scan_pos) == game.allied(me, 0), "Die Aufklärung zeigt das falsche Gebiet oder erreicht die falsche Seite."):
		return
	if not await _wait_for(func(): return ls.tick >= 135, "Erste Prüfsumme fehlt."):
		return
	if me == 0:
		game.issue(["surrender"])
	if not await _wait_for(func(): return not game.players[0].alive, "Aufgabe von Platz 1 nicht ausgeführt."):
		return
	if not solo:
		if not _check(not game.game_over and results.is_empty(), "Ein einzelner Ausfall hat das Team besiegt."):
			return
		if me == 0:
			game.issue(["power", "reveal", game.players[1].start])
		if not await _wait_for(func(): return ls.tick >= 260, "Partie steht nach erstem Ausfall."):
			return
		if me == 1:
			game.issue(["surrender"])
		if not bots:
			if not await _wait_for(func(): return not game.players[1].alive, "Zweiter Ausfall fehlt."):
				return
			if not _check(not game.game_over and results.is_empty(), "Beide Teams haben noch einen Spieler."):
				return
			if not await _wait_for(func(): return ls.tick >= 385, "Teamfinale steht."):
				return
			if me == 3:
				game.issue(["surrender"])
	if not await _wait_for(func(): return game.game_over and not results.is_empty(), "Gemeinsames Ergebnis fehlt."):
		return
	var won: bool = me == 1 if solo else (not bots and team == 1)
	if not _check(results == [won] and ls.desynced < 0, "Abweichendes Endergebnis auf Platz %d." % me):
		return
	if not await _wait_for(func(): return ls._rec.get("closed", false), "Aufnahme ist offen."):
		return
	var recording: Dictionary = load("res://scripts/replay.gd").load_file(ls._rec.path)
	if not _check(not recording.is_empty() and recording.cfg.net.teams == expected, "Teams fehlen in der Wiederholung."):
		return
	var orders: Array = recording.cmds.map(func(entry): return entry[2][0])
	var expected_orders := ["unlock", "power", "surrender"]
	if not solo:
		expected_orders.append("surrender")
		if not bots:
			expected_orders.append("surrender")
	if not _check(orders == expected_orders, "Die Aufnahme enthält andere Befehle als die gespielte Partie."):
		return
	print("TEAMTEST OK Platz %d Team %d Sieg %s | %s" % [me + 1, team, won, ls._rec.path])
	await create_timer(1.0, true, false, true).timeout
	quit()
