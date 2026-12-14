extends SceneTree
## Gegnerische Gebäude einnehmen: Regeln, Dauer, Abbruch, Besitzwechsel, Nutzung, Spielstand, KI. Nur Simulation, ohne Bild.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/capture_smoke.gd -- --autostart --map=41 --noevents --faction=west

var game
var Up
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("EINNAHME ", "OK " if ok else "FEHLER ", label)
	if not ok:
		failures += 1

func wait(seconds: float) -> void:
	var until: float = game.time + seconds
	while game.time < until:
		await physics_frame

func wait_until(cond: Callable, seconds: float) -> bool:
	var until: float = game.time + seconds
	while game.time < until:
		if cond.call():
			return true
		await physics_frame
	return cond.call()

func men_at(b, n: int, pid := 0) -> Array:
	var out := []
	for i in n:
		var at: Vector3 = b.position + Vector3(-2 + i * 2, 0, b.radius + 4.0)
		out.append(game.spawn_unit(game.faction_of(pid) + "_inf", pid, game.cell_center(game.nearest_free(game.world_to_cell(at)))))
	return out

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = root.get_node("Game")
	Up = load("res://scripts/upgrades.gd")
	for i in 300:
		if game.running:
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)
	var me: Dictionary = game.players[0]
	var foe: Dictionary = game.players[1]
	var foe_fac: String = foe["faction"]
	var up_id: String = game.ctrl.Capture.upgrade_of(me["faction"])
	var site: Vector3 = me["start"].lerp(foe["start"], 0.4)
	var fac = game.spawn_building(foe_fac + "_factory", 1, game.nearest_free(game.world_to_cell(site)), true)

	# Regeln
	var men := men_at(fac, 3)
	for u in men:
		u.weapon = u.weapon.duplicate()
		u.weapon["dmg"] = 0.0
	await wait(0.5)
	game.issue(["capture", game.nids(men), game.nid(fac)])
	await wait(0.5)
	check(men.all(func(u): return u.order != "capture"), "Ohne Forschung kein Einnehmen")
	Up.grant(0, up_id)
	check(game.ctrl.Capture.why_not(fac, 0) == "" and game.ctrl.Capture.why_not(game.buildings[0], 0) != "", "Nach der Forschung nur gegnerische Gebäude")
	var tank = game.spawn_unit(me["faction"] + "_tank", 0, men[0].position + Vector3(6, 0, 4))
	tank.weapon = null
	game.issue(["capture", [game.nid(tank)], game.nid(fac)])
	await wait(0.4)
	check(tank.order != "capture", "Panzer können es nicht")

	# Ein Mann, Abbruch, Rückgang
	fac.hp = fac.max_hp * 0.6
	game.issue(["capture", [game.nid(men[0])], game.nid(fac)])
	check(await wait_until(func(): return fac.cap_t > 4.0, 20.0), "Ein Mann fängt an")
	check(float(foe.get("attacked_at", -1.0)) > game.time - 1.0, "Der Besitzer wird alarmiert")
	var sum: int = game.lockstep.checksum()
	fac.cap_t += 1.0
	check(sum != game.lockstep.checksum(), "Prüfsumme kennt den Fortschritt")
	fac.cap_t -= 1.0
	game.issue(["stop", [game.nid(men[0])]])
	await wait(4.0)
	check(fac.cap_t == 0.0 and fac.cap_by == -1 and fac.owner_id == 1, "Abbruch setzt den Fortschritt zurück")

	# Zu dritt, Besitzwechsel mitten in der Produktion
	Up.grant(1, "red_up_concrete" if foe_fac == "red" else foe_fac + "_up_capture")
	foe["credits"] = 99999.0
	for k in foe["res"]:
		foe["res"][k] = 9999.0
	fac.queue_unit(foe_fac + "_tank")
	fac.prod_t = -99.0
	fac.hp = fac.max_hp * 0.6
	var node_id: int = game.nid(fac)
	game.issue(["capture", game.nids(men), node_id])
	check(await wait_until(func(): return fac.cap_t > 0.0, 20.0), "Drei Mann fangen an")
	var t0: float = game.time
	check(await wait_until(func(): return fac.owner_id == 0, 25.0), "Fabrik gehört jetzt uns")
	var took: float = game.time - t0
	check(took > 8.5 and took < 13.0, "Zu dritt dauert es rund 10 s (%.1f s)" % took)
	check(fac.queue.is_empty() and absf(fac.hp / fac.max_hp - 0.6) < 0.02 and is_equal_approx(fac.max_hp, float(fac.def["hp"])), "Schaden bleibt, Produktion weg, fremde Upgrades weg")
	check(fac.model["root"] == fac.body and is_instance_valid(fac.ring), "Modell neu aufgebaut")
	await wait(0.5)
	check(men.all(func(u): return u.order == "idle"), "Die Truppe ist wieder frei")

	# Nutzung: baut Einheiten der fremden Fraktion für uns
	me["credits"] = 99999.0
	for k in me["res"]:
		me["res"][k] = 9999.0
	game.spawn_building(me["faction"] + "_barracks", 0, game.nearest_free(game.world_to_cell(site + Vector3(-30, 0, 0))), true)
	me["power_prod"] = 999
	var before: int = game.units.filter(func(u): return u.owner_id == 0 and u.def["id"] == foe_fac + "_tank").size()
	game.issue(["train", node_id, foe_fac + "_tank"])
	await wait(0.4)
	check(fac.queue.size() == 1, "Erbeutetes Werk nimmt Aufträge an (%s)" % fac.can_queue(foe_fac + "_tank"))
	fac.prod_t = 99.0
	await wait(0.5)
	check(game.units.filter(func(u): return u.owner_id == 0 and u.def["id"] == foe_fac + "_tank").size() == before + 1, "Es liefert einen fremden Panzer unter unserer Flagge")

	# Zurückerobern wäre möglich, Verteidiger an der Wand halten es auf
	var def_b = game.spawn_building(foe_fac + "_barracks", 1, game.nearest_free(game.world_to_cell(site + Vector3(30, 0, 0))), true)
	men = men_at(def_b, 1)
	men[0].weapon = men[0].weapon.duplicate()
	men[0].weapon["dmg"] = 0.0
	await wait(0.4)
	game.issue(["capture", game.nids(men), game.nid(def_b)])
	check(await wait_until(func(): return def_b.cap_t > 3.0, 20.0), "Kaserne wird eingenommen")

	# Spielstand mitten in der Einnahme
	var MatchState = load("res://scripts/match_state.gd")
	var bid: int = game.nid(def_b)
	var saved: Dictionary = bytes_to_var(var_to_bytes(MatchState.capture(current_scene)))
	check(MatchState.valid(saved), "Spielstand gültig")
	var part: float = def_b.cap_t
	game.pending_save = saved
	game.reset_match()
	reload_current_scene()
	await scene_changed
	for i in 300:
		if game.running and game.pending_save.is_empty():
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)
	var lf = game.obj(node_id)
	var lb = game.obj(bid)
	check(lf != null and lf.owner_id == 0 and lf.def["faction"] == foe_fac, "Erbeutete Fabrik überlebt den Spielstand")
	check(lb != null and lb.cap_t >= part - 0.1, "Fortschritt überlebt den Spielstand")
	check(await wait_until(func(): return lb.owner_id == 0, 25.0), "Einnahme läuft nach dem Laden zu Ende")

	# KI nimmt ein unverteidigtes Gebäude ein
	var ai = current_scene.get_node_or_null("AI_1")
	if ai != null:
		Up.grant(1, game.ctrl.Capture.upgrade_of(foe_fac))
		for u in game.units.duplicate():
			if u.alive and u.owner_id == 0 and u.weapon != null:
				u.die(-1, null)
		for u in men_at(lb, 4, 1):
			ai.attackers.append(u)
		await wait(0.5)
		ai._capture()
		check(game.units.any(func(u): return u.alive and u.owner_id == 1 and u.order == "capture"), "KI schickt einen Trupp los")
		check(await wait_until(func(): return lb.owner_id == 1 or lf.owner_id == 1, 60.0), "KI erobert zurück")
	print("EINNAHME ERGEBNIS ", "bestanden" if failures == 0 else "%d Fehler" % failures)
	quit(mini(failures, 1))
