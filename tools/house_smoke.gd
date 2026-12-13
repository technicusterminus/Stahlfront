extends SceneTree
## Zerstörbare Häuser: Schaden, Einsturz, Besatzung, Wegenetz, Befehl, Spielstand. Nur Simulation, ohne Bild.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/house_smoke.gd -- --autostart --map=41 --noevents

var Houses   # erst nach dem Start laden: vorher gibt es Game noch nicht
var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("HAUS ", "OK " if ok else "FEHLER ", label)
	if not ok:
		failures += 1

func wait_until(cond: Callable, seconds: float) -> bool:
	var until: float = game.time + seconds
	while game.time < until:
		if cond.call():
			return true
		await physics_frame
	return cond.call()

func squad(id: String, n: int, at: Vector3, pid := 0) -> Array:
	var out := []
	for i in n:
		var c: Vector2i = game.nearest_free(game.world_to_cell(at + Vector3(i % 3 * 3.0, 0, i / 3 * 3.0)))
		out.append(game.spawn_unit(id, pid, game.cell_center(c)))
	return out

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = root.get_node("Game")
	Houses = load("res://scripts/strongholds.gd")
	for i in 300:
		if game.running:
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)
	for b in game.buildings:
		b.weapon = null
	var list: Array = game.strongholds
	check(list.size() >= 4, "Karte hat Häuser (%d)" % list.size())
	check(list.all(func(s): return s.hp == s.max_hp and not s.cells.is_empty() and is_instance_valid(s.node)), "Alle Häuser unversehrt, mit Feldern und Modell")

	# Schaden: Fläche, Sofortwaffe, Verbündete darin
	var s: Dictionary = list[0]
	game.damage_area(s.pos, 1.5, 64.0, "shell", 0)
	check(is_equal_approx(s.hp, s.max_hp - 48.0), "Panzergranate zieht 48 Punkte ab")
	var sum: int = game.lockstep.checksum()
	s.hp -= 1.0
	check(game.lockstep.checksum() != sum, "Prüfsumme kennt den Zustand der Häuser")
	s.hp += 1.0
	var inf := ""
	var tank := ""
	var D = root.get_node("Defs")
	for id in D.units:
		var d: Dictionary = D.units[id]
		if inf == "" and d.faction == "west" and d.armor == "inf" and d.weapon != null and not d.hero and d.role == "combat" and d.weapon.type == "bullet":
			inf = id
		if tank == "" and d.faction == "west" and d.weapon != null and d.weapon.type == "shell" and not d.get("naval", false):
			tank = id
	var men := squad(inf, 3, s.pos + Vector3(10, 0, 0))
	game.exec_cmd(0, ["garrison", game.nids(men), 0])
	check(await wait_until(func(): return Houses.inside(0).size() == 3, 20.0), "Drei Mann im Haus")
	var hp: float = s.hp
	game.damage_area(s.pos, 1.5, 64.0, "shell", 0)
	check(s.hp == hp, "Eigener Beschuss schadet dem Haus mit eigener Besatzung nicht")
	game.Tactics.off = true
	Houses.hit_direct(men[0], men[0].position, 100.0, "laser", 1)
	check(is_equal_approx(s.hp, hp - 70.0), "Laser auf die Besatzung trifft auch das Haus")

	# Einsturz mit Besatzung
	var cells: Array = s.cells.duplicate()
	var walls := cells.filter(func(c): return game.astar.is_point_solid(c)).size()
	check(walls == cells.size(), "Standfläche gesperrt")
	s.hp = 10.0
	game.damage_area(s.pos, 1.5, 64.0, "shell", 1)
	check(s.hp == 0.0 and not Houses.standing(0), "Haus ist eingestürzt")
	check(men.all(func(u): return u.alive and u.garrison < 0 and u.hp <= u.max_hp * 0.4 + 0.01), "Besatzung steht verwundet im Freien")
	check(men.all(func(u): return game.is_free(game.world_to_cell(u.position))), "Besatzung steht auf freien Feldern")
	check(cells.all(func(c): return not game.astar.is_point_solid(c)), "Felder sind begehbar")
	check(Houses.why_not(0, 0) == "Das Haus ist zerstört.", "Ruine lässt sich nicht besetzen")
	for i in 5:
		await process_frame
	check(s.ruin != null and is_instance_valid(s.ruin), "Schutt steht")
	game.exec_cmd(0, ["garrison", game.nids(men), 0])
	check(men.all(func(u): return u.order != "enter"), "Befehl auf die Ruine wird abgelehnt")
	men[0].cmd_move(s.pos)
	check(await wait_until(func(): return game.flat_dist(men[0].position, s.pos) < 2.0, 20.0), "Infanterie läuft über den Schutt")

	# Befehl: Haus beschießen
	var t: Dictionary = list[1]
	var tanks := squad(tank, 2, t.pos + Vector3(26, 0, 0))
	game.exec_cmd(0, ["raze", game.nids(tanks), 1])
	check(tanks.all(func(u): return u.order == "raze"), "Panzer haben den Befehl")
	var t0: float = game.time
	check(await wait_until(func(): return not Houses.standing(1), 120.0), "Zwei Panzer bringen das Haus zum Einsturz (%d s)" % int(game.time - t0))
	print("HAUS Dauer %.1f s für %d Punkte" % [game.time - t0, int(t.max_hp)])
	check(await wait_until(func(): return tanks.all(func(u): return u.order == "idle"), 2.0), "Danach sind die Panzer wieder frei")

	# Sprengwagen und Bomber treffen auch ohne Ziel
	for pick in [["demolition", 2], ["bomb", 3]]:
		var id := ""
		for k in D.units:
			if D.units[k].weapon != null and D.units[k].weapon.type == pick[0]:
				id = k
				break
		var h: Dictionary = list[pick[1]]
		var before: float = h.hp
		var u: Array = squad(id, 1, h.pos + Vector3(30, 0, 0))
		game.exec_cmd(0, ["raze", game.nids(u), pick[1]])
		check(await wait_until(func(): return h.hp < before, 60.0), "%s beschädigt das Haus (%d von %d)" % [id, int(h.hp), int(h.max_hp)])
		if is_instance_valid(u[0]) and u[0].alive:
			u[0].cmd_stop()

	# Spielstand
	for i in 120:
		await physics_frame
	var MatchState = load("res://scripts/match_state.gd")
	var want: Array = Houses.state()
	var saved: Dictionary = bytes_to_var(var_to_bytes(MatchState.capture(current_scene)))
	check(MatchState.valid(saved), "Spielstand gültig")
	var old := saved.duplicate()
	old.erase("houses")
	check(MatchState.valid(old), "Spielstand ohne Häuser (älter) gültig")
	# wie im Spiel: die Szene beginnt neu und übernimmt den Stand
	game.pending_save = saved
	game.reset_match()
	reload_current_scene()
	await scene_changed
	for i in 300:
		if game.running and game.pending_save.is_empty():
			break
		await process_frame
	check(not is_same(game.strongholds[0], s) and is_instance_valid(game.strongholds[1].node) or game.strongholds[1].ruin != null, "Karte neu aufgebaut")
	check(Houses.state() == want, "Zustand der Häuser wiederhergestellt")
	for i in game.strongholds.size():
		if not Houses.standing(i):
			check(not game.astar.is_point_solid(game.world_to_cell(game.strongholds[i].pos)), "Ruine %d bleibt begehbar" % i)
	print("HAUS ERGEBNIS ", "bestanden" if failures == 0 else "%d Fehler" % failures)
	quit(mini(failures, 1))
