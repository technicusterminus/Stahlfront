extends SceneTree
## Truppentransporter: einsteigen, fahren, aussteigen, Verluste, Speicherstand. Nur Simulation, ohne Bild.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/transport_smoke.gd -- --autostart --map=41 --noevents

var Transport   # erst nach dem Start laden: vorher gibt es Game noch nicht
var MatchState
var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("TRANSPORT ", "OK " if ok else "FEHLER ", label)
	if not ok:
		failures += 1

func wait_until(cond: Callable, seconds: float) -> bool:
	var until: float = game.time + seconds
	while game.time < until:
		if cond.call():
			return true
		await physics_frame
	return cond.call()

func squad(id: String, n: int, at: Vector3) -> Array:
	var out := []
	for i in n:
		var c: Vector2i = game.nearest_free(game.world_to_cell(at + Vector3(i % 3 * 2.0, 0, i / 3 * 2.0)))
		out.append(game.spawn_unit(id, 0, game.cell_center(c)))
	return out

func issue(cmd: Array) -> void:
	game.exec_cmd(0, cmd)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = root.get_node("Game")
	Transport = load("res://scripts/transport.gd")
	MatchState = load("res://scripts/match_state.gd")
	for i in 300:
		if game.running:
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)
	for b in game.buildings:
		if b.owner_id != 0:
			b.weapon = null
	var fac: String = game.players[0].faction
	var home: Vector3 = game.cell_center(game.nearest_free(game.world_to_cell(game.players[0].start.lerp(Vector3.ZERO, 0.45))))
	var count0: int = game.unit_count(0)

	# Boden: zehn wollen mit, die Plätze reichen nicht für alle
	var apc = game.spawn_unit(fac + "_apc", 0, home)
	var seats: int = apc.def["transport"]
	var men := squad(fac + "_inf", seats + 2, home + Vector3(8, 0, 4))
	game.ctrl.set_selection([men[0]])
	check(game.ctrl.loading_at(apc) == [apc, [men[0]]], "Rechtsklick auf den Transporter verlädt die Auswahl")
	issue(["load", game.nids(men), game.nid(apc)])
	check(await wait_until(func(): return apc.passengers.size() == seats, 25.0), "Radpanzer voll: %d/%d" % [apc.passengers.size(), seats])
	await process_frame
	check(not game.ctrl.selection.has(men[0]) or game.units.has(men[0]), "Mitfahrer fallen aus der Auswahl")
	check(men.filter(func(u): return game.units.has(u)).size() == 2, "zwei bleiben stehen")
	check(apc.passengers.all(func(u): return not u.visible and u.alive), "Mitfahrer unsichtbar und am Leben")
	check(game.unit_count(0) == count0 + 1 + men.size(), "Einheitenlimit zählt Mitfahrer mit")
	var rider = apc.passengers[0]
	var hp0: float = rider.hp
	game.apply_damage(rider, 50.0, "bullet", 1)
	check(rider.hp == hp0, "Mitfahrer sind nicht direkt zu treffen")
	issue(["move", [game.nid(rider)], [home], false])
	check(rider.order == "aboard", "Befehle an Mitfahrer werden abgelehnt")
	var goal: Vector3 = game.cell_center(game.nearest_free(game.world_to_cell(home.lerp(Vector3.ZERO, 0.35))))
	issue(["unload", [game.nid(apc)], goal])
	check(await wait_until(func(): return apc.passengers.is_empty() and apc.order == "idle", 60.0), "am Ziel abgesetzt")
	check(game.flat_dist(apc.position, goal) < 5.0, "Radpanzer steht am Ziel (%.1f m)" % game.flat_dist(apc.position, goal))
	check(men.all(func(u): return game.units.has(u) and u.carrier == null), "alle wieder im Feld")
	await wait_until(func(): return false, 3.0)
	check(men.slice(0, 2).all(func(u): return game.is_free(game.world_to_cell(u.position))), "Absetzplätze begehbar")

	# Zerstörung am Boden: Truppe rettet sich mit höchstens halben Lebenspunkten
	men = men.filter(func(u): return game.flat_dist(u.position, apc.position) < 30.0)
	issue(["load", game.nids(men), game.nid(apc)])
	await wait_until(func(): return apc.passengers.size() == men.size() or apc.passengers.size() == seats, 25.0)
	var inside: Array = apc.passengers.duplicate()
	var saved: Dictionary = MatchState.capture(current_scene).duplicate(true)
	apc.die(-1, null)
	check(not inside.is_empty() and inside.all(func(u): return u.alive and game.units.has(u) and u.hp <= u.max_hp * 0.5 + 0.01), "%d retten sich aus dem Wrack" % inside.size())
	for u in men:
		if u.alive:
			u.die(-1, null)

	# Luft: Einsteigen erst nach der Landung, Abschuss kostet alle
	var lift = game.spawn_unit(fac + "_lift", 0, home)
	men = squad(fac + "_at", 5, home + Vector3(14, 0, 0))
	issue(["load", game.nids(men), game.nid(lift)])
	check(await wait_until(func(): return lift.passengers.size() == 5, 30.0), "Heli nimmt fünf auf (%d)" % lift.passengers.size())
	check(lift.land_t > 0.5, "Heli ist dafür gelandet")
	issue(["unload", [game.nid(lift)], goal])
	check(await wait_until(func(): return lift.passengers.is_empty(), 40.0), "Heli setzt ab")
	issue(["load", game.nids(men), game.nid(lift)])
	await wait_until(func(): return lift.passengers.size() == 5, 30.0)
	var losses: int = game.players[0]["losses"]
	lift.die(-1, null)
	check(men.all(func(u): return not is_instance_valid(u) or not u.alive), "Abschuss nimmt alle mit")
	check(game.players[0]["losses"] >= losses, "Verluste gezählt")

	# See: vom Strand an einen anderen Strand
	var shore := _shores()
	check(shore.size() == 2, "zwei Strände gefunden")
	if shore.size() == 2:
		var boat = game.spawn_unit(fac + "_lander", 0, shore[0][0])
		men = squad(fac + "_inf", 4, shore[0][1])
		issue(["load", game.nids(men), game.nid(boat)])
		check(await wait_until(func(): return boat.passengers.size() == 4, 40.0), "Boot nimmt vier auf (%d)" % boat.passengers.size())
		issue(["unload", [game.nid(boat)], shore[1][1]])
		check(await wait_until(func(): return boat.passengers.is_empty(), 90.0), "Boot setzt am anderen Ufer ab")
		check(men.all(func(u): return game.flat_dist(u.position, shore[1][1]) < 25.0), "Truppe steht drüben an Land")

	# Aufgeben räumt auch die Mitfahrer ab
	var last = game.spawn_unit(fac + "_apc", 0, home)
	men = squad(fac + "_inf", 2, home + Vector3(4, 0, 0))
	issue(["load", game.nids(men), game.nid(last)])
	await wait_until(func(): return last.passengers.size() == 2, 20.0)

	# Spielstand mit Besatzung laden
	var ids := {}
	for item in saved.objects:
		if not item.get("riders", []).is_empty():
			ids[item.id] = item.riders
	check(ids.size() == 1, "Spielstand enthält den besetzten Radpanzer")
	check(MatchState.valid(saved), "Spielstand gültig")
	MatchState.restore(current_scene, saved)
	for id in ids:
		var t = game.obj(id)
		check(t != null and game.nids(t.passengers) == ids[id], "Besatzung nach dem Laden an Bord")
		check(t.passengers.all(func(u): return u.carrier == t and not u.visible and not game.units.has(u)), "geladene Mitfahrer bleiben verborgen")
		issue(["unload", [id], null])
		check(await wait_until(func(): return t.passengers.is_empty(), 15.0), "geladene Besatzung steigt aus")
	if game.verify_motion:
		print("MOTION Schritte ",game.motion_steps," Abweichungen ",game.motion_errors)
		check(game.motion_steps > 0 and game.motion_errors == 0,"Bewegungsvergleich")
	print("TRANSPORT ERGEBNIS ", "bestanden" if failures == 0 else "%d Fehler" % failures)
	quit(1 if failures > 0 else 0)

## Zwei voneinander entfernte Stellen mit Wasser und begehbarem Ufer, per Boot verbunden: [[Wasser, Land], …]
func _shores() -> Array:
	var found := []
	for z in range(8, game.GRID - 8, 3):
		for x in range(8, game.GRID - 8, 3):
			var c := Vector2i(x, z)
			if not game.is_free(c, true):
				continue
			var w: Vector3 = game.cell_center(c)
			var land = Transport.shore_cell(w, w)
			if land == null or game.flat_dist(land, w) > 9.0:
				continue
			if found.is_empty():
				found.append([w, land])
			elif game.flat_dist(w, found[0][0]) > 50.0 and not game.find_path(found[0][0], w, true).is_empty():
				found.append([w, land])
				return found
	return found
