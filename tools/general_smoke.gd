extends SceneTree
## Generalsfähigkeiten und Upgrades: Auswahlregeln, jede Wirkung, Spielstand. Nur Simulation, ohne Bild.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/general_smoke.gd -- --autostart --map=41 --noevents --faction=west
## (für jede Fraktion einmal mit --faction=west|red|shadow)

var game
var defs
var Up
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("GENERAL ", "OK " if ok else "FEHLER ", label)
	if not ok:
		failures += 1

func wait(seconds: float) -> void:
	var until: float = game.time + seconds
	while game.time < until:
		await physics_frame

func spawn(id: String, pid: int, at: Vector3):
	return game.spawn_unit(id, pid, game.cell_center(game.nearest_free(game.world_to_cell(at))))

func start_scene() -> void:
	for i in 300:
		if game.running:
			break
		await process_frame
	for p in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			ai.set_physics_process(false)

func give(id: String) -> void:
	game.players[0]["points"] = 1
	game.players[0]["rank"] = 5
	game.issue(["unlock", id])
	await wait(0.4)
	check(game.players[0]["unlocked"].has(id) and game.players[0]["points"] == 0, "%s freigeschaltet, Punkt verbraucht" % id)

func cast(id: String, at: Vector3) -> void:
	game.players[0]["ready_at"].clear()
	game.issue(["power", id, at])
	await wait(0.4)
	check(game.players[0]["ready_at"].has(id), "%s eingesetzt" % id)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = root.get_node("Game")
	defs = root.get_node("Defs")
	Up = load("res://scripts/upgrades.gd")
	await start_scene()
	var me: Dictionary = game.players[0]
	var fac: String = me["faction"]
	var foe_fac: String = game.players[1]["faction"]
	var powers: Array = defs.factions[fac]["powers"]

	# Daten aller Fraktionen
	for f in defs.factions:
		var list: Array = defs.factions[f]["powers"]
		var ids := list.map(func(pw): return pw["id"])
		check(list.size() == 8, "%s hat acht Fähigkeiten" % f)
		check(list.all(func(pw): return not pw.has("needs") or ids.has(pw["needs"])), "%s: jede Ausbaustufe hat eine Grundlage" % f)
		check(Up.LIST.values().filter(func(u): return u["faction"] == f).size() == 9, "%s hat neun Upgrades" % f)

	# Auswahlregeln
	game.issue(["unlock", powers.filter(func(pw): return pw.get("rank", 1) == 4)[0]["id"]])
	await wait(0.4)
	check(me["unlocked"].is_empty() and me["points"] == 1, "Rang 1 bekommt keine Fähigkeit von Rang 4")
	me["rank"] = 5
	var stage: Dictionary = powers.filter(func(pw): return pw.has("boost"))[0]
	game.issue(["unlock", stage["id"]])
	await wait(0.4)
	check(me["unlocked"].is_empty(), "Ausbaustufe nicht ohne Grundlage")
	game.issue(["unlock", "paradrop"])
	game.issue(["unlock", stage["needs"]])
	await wait(0.4)
	check(me["unlocked"].size() == 1, "Ein Punkt reicht für genau eine Fähigkeit")
	var sum: int = game.lockstep.checksum()
	me["points"] += 1
	check(sum != game.lockstep.checksum(), "Prüfsumme kennt die Generalspunkte")

	# Schauplatz abseits der Basis
	var site: Vector3 = game.cell_center(game.nearest_free(game.world_to_cell(me["start"].lerp(game.players[1]["start"], 0.4))))
	var mine: String = fac + "_tank"
	var theirs: String = foe_fac + "_tank"

	# Ausbaustufe ändert die Werte
	if not me["unlocked"].has(stage["needs"]):
		await give(stage["needs"])
	var before: Dictionary = game.powers.by_id(0, stage["needs"])
	await give(stage["id"])
	var after: Dictionary = game.powers.by_id(0, stage["needs"])
	check(stage["boost"].keys().all(func(k): return after[k] == stage["boost"][k]) and before != after, "%s verbessert %s" % [stage["id"], stage["needs"]])
	me["ready_at"].clear()
	game.issue(["power", stage["id"], site])
	await wait(0.4)
	check(me["ready_at"].is_empty(), "Dauerhafte Fähigkeit lässt sich nicht abfeuern")

	match fac:
		"west":
			await give("academy")
			var b = game.spawn_building("west_barracks", 0, game.world_to_cell(site + Vector3(0, 0, 30)), true)
			b._spawn("west_inf")
			check(game.units.back().rank == 1 and game.units.back().hp > 130.0, "Marinesoldat kommt als Veteran")
			b._spawn("west_tank")
			check(game.units.back().rank == 0, "Kampfpanzer ist zu teuer für die Offiziersschule")
			await give("repair_field")
			var t = spawn(mine, 0, site)
			t.hp = 100.0
			t.shield = 0.0
			await wait(0.5)   # die Umkreissuche kennt frische Einheiten erst nach dem nächsten Takt
			t.hp = 100.0
			await cast("repair_field", t.position)
			check(t.hp > 400.0 and t.shield > 200.0, "Reparaturschwarm heilt und lädt den Schild (%d, %d)" % [t.hp, t.shield])
			await give("emp")
			t.weapon = null
			var foe = spawn(theirs, 1, site + Vector3(8, 0, 0))
			var fb = game.spawn_building(foe_fac + "_barracks", 1, game.world_to_cell(site + Vector3(8, 0, 8)), true)
			await wait(0.5)
			await cast("emp", foe.position)
			var at: Vector3 = foe.position
			foe.cmd_move(foe.position + Vector3(20, 0, 0), false)
			var fhp: float = foe.hp
			await wait(3.0)
			check(foe.position.distance_to(at) < 0.1 and foe.hp == fhp, "Feindpanzer steht still, ohne Schaden")
			check(not fb.powered() and not "Elektronik" in t.status_text(), "Gebäude ohne Strom, eigene Panzer verschont")
			await wait(11.0)
			check(foe.position.distance_to(at) > 1.0 and fb.stun_until < game.time, "Nach 12 s läuft alles wieder")
			await give("heavy_bomb")
			fhp = fb.hp
			await cast("heavy_bomb", fb.position)
			await wait(3.0)
			check(not is_instance_valid(fb) or not fb.alive or fb.hp < fhp * 0.7, "Schwere Bombe trifft die Kaserne")
		"red":
			await give("drill")
			if not me["unlocked"].has("paradrop"):
				await give("paradrop")
			await cast("paradrop", site)
			await wait(3.0)
			var militia: Array = game.units.filter(func(u): return u.owner_id == 0 and u.def["id"] == "red_inf" and game.flat_dist(u.position, site) < 10.0)
			check(militia.size() >= 8 and militia.all(func(u): return u.rank == 1), "Volksmiliz landet als Veteranen (%d)" % militia.size())
			await give("frenzy")
			var m0: float = militia[0].dmg_mult()
			await cast("frenzy", site)
			check(is_equal_approx(militia[0].dmg_mult(), m0 * 1.3), "Sturmbefehl gibt 30 % mehr Schaden")
			await wait(20.5)
			check(is_equal_approx(militia[0].dmg_mult(), m0), "Sturmbefehl läuft aus")
			await give("war_economy")
			check(is_equal_approx(game.powers.passive(0, "build_speed", 1.0), 1.2), "Kriegswirtschaft wirkt")
			await give("firestorm")
			var fb2 = game.spawn_building(foe_fac + "_barracks", 1, game.world_to_cell(site + Vector3(30, 0, 0)), true)
			var fhp2: float = fb2.hp
			await cast("firestorm", fb2.position)
			await wait(4.0)
			var half: float = fb2.hp
			await wait(8.0)
			check(half < fhp2 and (not is_instance_valid(fb2) or not fb2.alive or fb2.hp < half), "Feuersturm brennt weiter (%d → %d)" % [fhp2, half])
		"shadow":
			await give("bounty")
			var prey = spawn(theirs, 1, site)
			var cr: float = me["credits"]
			prey.die(0, null)
			check(is_equal_approx(me["credits"] - cr, float(prey.def["cost"]) * 0.35), "Kopfgeld 35 %% (%d)" % int(me["credits"] - cr))
			await give("wreckers")
			var w = game.spawn_building("shadow_factory", 0, game.world_to_cell(site + Vector3(0, 0, 30)), true)
			w._spawn("shadow_tech")
			check(game.units.back().rank == 1, "Technical kommt als Veteran")
			await give("sabotage")
			var fb3 = game.spawn_building(foe_fac + "_barracks", 1, game.world_to_cell(site + Vector3(30, 0, 0)), true)
			game.players[1]["credits"] = 500.0
			cr = me["credits"]
			await cast("sabotage", fb3.position)
			check(not fb3.powered() and game.players[1]["credits"] < 5.0 and me["credits"] - cr >= 499.0, "Sabotage legt lahm und stiehlt höchstens, was da ist")
			await give("rocket_rain")
			var fhp3: float = fb3.hp
			await cast("rocket_rain", fb3.position)
			await wait(8.0)
			check(not is_instance_valid(fb3) or not fb3.alive or fb3.hp < fhp3 - 200.0, "Raketenregen trifft")

	# Upgrades: jedes anwenden, Wirkung an einer passenden Einheit oder einem Gebäude
	var spot := site + Vector3(-25, 0, 0)
	for id in Up.LIST:
		var u: Dictionary = Up.LIST[id]
		if u["faction"] != fac or u.has("capture"):   # Einnehmen prüft tools/capture_smoke.gd
			continue
		var obj = null
		if u.has("buildings"):
			obj = game.spawn_building(fac + "_defense", 0, game.world_to_cell(spot), true)
		else:
			for uid in defs.units:
				var d: Dictionary = defs.units[uid]
				if d["faction"] == fac and d["role"] == "combat" and not d["hero"] and not d["naval"] and d["weapon"] != null:
					var probe = spawn(uid, 0, spot)
					if Up.affects(u, probe):
						obj = probe
						break
					probe.die(-1, null)
		if obj == null:
			check(false, "%s: nichts passt" % id)
			continue
		var was := [obj.max_hp, float(obj.weapon["dmg"]), float(obj.weapon["range"]), float(obj.weapon["rof"])]
		var base: Dictionary = obj.def["weapon"].duplicate()
		var extra := [obj.max_shield, obj.speed_mult, obj.regen] if obj.is_unit else [0.0, 1.0, 0.0]
		Up.grant(0, id)
		var ok: bool = is_equal_approx(obj.max_hp, was[0] * float(u.get("hp", 1.0)))
		ok = ok and is_equal_approx(float(obj.weapon["dmg"]), was[1] * float(u.get("dmg", 1.0)))
		ok = ok and is_equal_approx(float(obj.weapon["range"]), was[2] * float(u.get("range", 1.0)))
		ok = ok and is_equal_approx(float(obj.weapon["rof"]), was[3] * float(u.get("rof", 1.0)))
		if obj.is_unit:
			ok = ok and is_equal_approx(obj.max_shield, extra[0] * float(u.get("shield", 1.0)))
			ok = ok and is_equal_approx(obj.speed_mult, extra[1] * float(u.get("speed", 1.0)))
			ok = ok and is_equal_approx(obj.regen, maxf(extra[2], float(u.get("regen", 0.0))))
		check(ok and obj.def["weapon"] == base, "%s wirkt auf %s, Grundwerte unberührt" % [u["name"], obj.def["name"]])
		await physics_frame
		if obj.is_unit:
			obj.die(-1, null)
		else:
			obj._remove(false)

	# Fenster: Karten stehen, Knöpfe werden zwischen zwei Takten nicht ersetzt
	game.hud.toggle_powers()
	check(game.hud._power_cards.size() == 8, "Fenster zeigt acht Karten")
	var btn = game.hud._power_cards[0][1]
	await wait(0.6)
	check(is_instance_valid(btn) and btn == game.hud._power_cards[0][1], "Knöpfe bleiben beim Auffrischen stehen")

	# Spielstand
	var keep = game.spawn_building(fac + "_defense", 0, game.world_to_cell(spot), true)
	keep.stun_until = game.time + 50.0
	var kid: int = game.nid(keep)
	var khp: float = keep.max_hp
	var krange: float = keep.weapon["range"]
	var n: int = me["unlocked"].size()
	var MatchState = load("res://scripts/match_state.gd")
	var saved: Dictionary = bytes_to_var(var_to_bytes(MatchState.capture(current_scene)))
	check(MatchState.valid(saved), "Spielstand gültig")
	if not saved.is_empty():
		game.pending_save = saved
		game.reset_match()
		reload_current_scene()
		await scene_changed
		for i in 300:
			if game.running and game.pending_save.is_empty():
				break
			await process_frame
		var k = game.obj(kid)
		check(k != null and is_equal_approx(k.max_hp, khp) and is_equal_approx(float(k.weapon["range"]), krange) and k.stun_until > game.time, "Spielstand: Gebäude-Upgrade und Lähmung genau einmal")
		check(game.players[0]["unlocked"].size() == n, "Spielstand: Fähigkeiten erhalten")
	else:
		check(false, "Spielstand nicht aufrufbar")

	print("GENERAL Ergebnis ", "bestanden" if failures == 0 else "%d Fehler" % failures)
	quit(0 if failures == 0 else 1)
