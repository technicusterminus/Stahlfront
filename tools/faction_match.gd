extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=bridge --faction=red --opponent=west --aiseed=41 --speed=8
## Spielt 15 Minuten oder bis zum Sieg. --duration=1200 setzt das Limit in Spielsekunden.
## --swap-starts tauscht ausschließlich die Startpositionen.
## --cover-report zählt Treffer und Deckungsziele. --no-cover deaktiviert nur die Felddeckung.
## --endgame zeigt bei höchstens fünf verbleibenden Objekten die letzten Ziele.
## --combat-report zählt gegnerische Abschüsse und verbleibende Kampfeinheiten je Typ.
## --no-west-counter schaltet die neue Schattenfront-Strategie für den Vergleich ab.
## --verlauf gibt Armee, Einkommen, Produktion und die protokollierten Verluste beider Seiten aus.
## --nachhut prüft den letzten Sichtkontakt einer Angriffswelle bei erhaltener eigener Basis.
## --schwarzmarkt misst den ersten fertigen Markt und nachfolgende Pickup-Zuweisungen.
## --no-ai-facing lässt nur die automatische Wannendrehung weg.
## --verladeposten zählt beschleunigte rote Ladevorgänge; --no-loading-posts liefert die Vergleichspartie.
## --nachschubschild zählt geschützte Westbund-Lkw; --no-convoy-shields liefert die Vergleichspartie.
## --fixed-relay-placement und --no-truck-shield schalten jeweils nur einen Teil der neuen Relaismechanik ab.
## --eskortenlage protokolliert Verteidiger beim Verlust eines Sammlers der ersten Partei.
## --convoy-three stellt für die Gegenprobe die frühere Schwelle wieder her.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var args: Dictionary = current_scene.args
	var arena := String(args.get("arena", "land"))
	var first := String(args.get("faction", "west"))
	var second := String(args.get("opponent", "red"))
	var game = root.get_node("Game")
	game.Tactics.ai_faces_threats = not args.has("no-ai-facing")
	game.convoy_shields_enabled = not args.has("no-convoy-shields") and not args.has("no-truck-shield")
	game.relay_route_placement = not args.has("no-convoy-shields") and not args.has("fixed-relay-placement")
	var factions := ["west", "red", "shadow"]
	if not (first in factions and second in factions) or first == second or game.running:
		push_error("Zwei verschiedene Fraktionen im freien Gefecht auswählen.")
		quit(2)
		return
	var map: Dictionary
	match arena:
		"land": map = load("res://scripts/maps.gd").preset(30)
		"bridge": map = load("res://scripts/missions.gd").by_id("c4").map
		"coast": map = load("res://scripts/maps.gd").preset(41)
		"hohlweg", "zweifurten", "kreuzpass":
			for hand in load("res://scripts/handmaps.gd").maps():
				if hand.name.to_lower().replace(" ", "") == arena:
					map = hand
					break
			if map.is_empty():
				push_error("Handkarte fehlt: " + arena)
				quit(2)
				return
		_:
			push_error("--arena=land|bridge|coast|hohlweg|zweifurten|kreuzpass angeben.")
			quit(2)
			return
	var swapped := args.has("swap-starts")
	var ai_seed := int(args.get("aiseed", 41))
	current_scene.start_match({"map": map, "faction": first, "enemy_factions": [second],
		"enemies": 1, "difficulty": 1, "spectate": true, "ai_seed": ai_seed, "swap_starts": swapped})
	if not game.running or not current_scene.has_node("AI_0") or not current_scene.has_node("AI_1"):
		push_error("KI-Duell konnte nicht mit beiden Gegnern starten.")
		quit(2)
		return
	game.field_cover.enabled = not args.has("no-cover")
	game.battle_review.count_combat = args.has("combat-report")
	if args.has("no-west-counter"):
		for side in game.players:
			var ai = current_scene.get_node("AI_%d" % side.id)
			if ai.shadow_facing_west:
				ai.shadow_facing_west = false
				ai.next_fleet = 240.0
	if args.has("cover-report"):
		for p in game.players:
			game.field_cover.report[p.id] = {"faction":p.faction,"hits":0,"protected":0,"saved":0.0,"searches":0,"goals":0}
	if args.has("convoy-three"):
		current_scene.get_node("AI_0").convoy_minimum_threats = 3
	if args.has("nachhut"):
		quit(await _last_contact(game, first, second))
		return
	var market_report := args.has("schwarzmarkt")
	var first_market := -1
	var first_assignment := -1
	var market_pickups := 0
	var next_market_sample := 0.0
	var loading_report := args.has("verladeposten") and first == "red"
	if args.has("no-loading-posts") and first == "red":
		current_scene.get_node("AI_0").use_loading_posts = false
	var first_load := -1
	var started_loads := 0
	var last_loading := {}
	var income_300 := -1
	var income_480 := -1
	var shield_report := args.has("nachschubschild") and first == "west"
	var shielded_ids := {}
	var next_shield_sample := 0.0
	var convoy_observation := {}
	var next_convoy_sample := 0.0
	var duration := float(args.get("duration",900))
	var next_endgame := 600.0
	while game.time < duration and not game.game_over:
		await physics_frame
		if args.has("endgame") and game.time >= next_endgame:
			next_endgame += 60.0
			for side in game.players:
				if game.player_strength(side.id) <= 5:
					var remaining := []
					for obj in game.buildings + game.units:
						if obj.owner_id == side.id and obj.alive:
							remaining.append([obj.def.id,game.world_to_cell(obj.position)])
					print("ENDGAME ",int(game.time)," ",side.faction," ",remaining)
		if args.has("eskortenlage") and game.time >= next_convoy_sample:
			next_convoy_sample = game.time + 0.5
			for id in convoy_observation.keys():
				var previous: Dictionary = convoy_observation[id]
				var truck = previous.truck
				if not is_instance_valid(truck) or not truck.alive:
					print("ESKORTENLAGE ", JSON.stringify(previous.report))
					convoy_observation.erase(id)
			for truck in game.units:
				if truck.owner_id != 0 or truck.def.role != "harvester" or not truck.alive:
					continue
				var nearby := []
				for guard in game.units:
					if guard.owner_id != 0 or not guard.alive or guard.weapon == null or guard.flying or guard.naval:
						continue
					var distance: float = game.flat_dist(guard.position, truck.position)
					if distance <= 60.0:
						nearby.append({"typ": guard.def.id, "abstand": snappedf(distance, 0.1),
							"befehl": guard.order, "ziel": guard.target.def.id if is_instance_valid(guard.target) else ""})
				convoy_observation[game.nid(truck)] = {"truck": truck, "report": {"zeit": snappedf(game.time, 0.1),
					"art":truck.h_kind,"fahrt":truck.h_state,"ladung":truck.cargo,
					"ort": [snappedf(truck.position.x, 0.1), snappedf(truck.position.z, 0.1)], "verteidiger": nearby}}
		if shield_report and game.time >= next_shield_sample:
			next_shield_sample = game.time + 1.0
			for truck in game.units:
				if truck.owner_id == 0 and truck.def.id == "west_harv" and truck.alive and truck.shield > 0.0:
					shielded_ids[game.nid(truck)] = true
		if loading_report:
			if income_300 < 0 and game.time >= 300.0:
				income_300 = int(game.players[0].income)
			if income_480 < 0 and game.time >= 480.0:
				income_480 = int(game.players[0].income)
			var active := {}
			for truck in game.units:
				if truck.owner_id != 0 or truck.def.id != "red_harv" or not truck.alive or truck.order != "harvest" or truck.h_state != "loading":
					continue
				var id: int = game.nid(truck)
				active[id] = true
				if not last_loading.has(id) and truck.h_timer <= 1.2:
					started_loads += 1
					if first_load < 0:
						first_load = roundi(game.time)
			last_loading = active
		if market_report and game.time >= next_market_sample:
			next_market_sample = game.time + 1.0
			if first_market < 0 and game.buildings.any(func(b): return b.alive and b.complete and b.def.id == "shadow_tech"):
				first_market = roundi(game.time)
			var assigned: int = game.units.filter(func(u):
				return u.alive and u.def.id == "shadow_harv" and u.can_unload_at(u.h_home) and u.h_home.def.id == "shadow_tech").size()
			market_pickups = maxi(market_pickups, assigned)
			if assigned > 0 and first_assignment < 0:
				first_assignment = roundi(game.time)
	var winner := "offen"
	if game.battle_review.count_combat:
		var remaining := {}
		for u in game.units:
			if u.alive and u.def.role == "combat":
				remaining[u.def.id] = remaining.get(u.def.id,0) + 1
		print("COMBAT ",JSON.stringify({"lost":game.battle_review.combat_losses,"alive":remaining}))
	if args.has("cover-report"):
		print("COVER ",JSON.stringify(game.field_cover.report.values()))
	if game.game_over:
		for p in game.players:
			if p.alive:
				winner = p.faction
	print("DUELL ", JSON.stringify({"arena": arena, "first": first, "second": second, "swapped": swapped,
		"seed": ai_seed, "seconds": roundi(game.time), "winner": winner}))
	if market_report:
		print("MARKTWIRTSCHAFT ", JSON.stringify({"markt_ab_s": first_market, "pickup_ab_s": first_assignment, "pickups_max": market_pickups}))
	if loading_report:
		print("VERLADEPOSTEN ", JSON.stringify({"erste_ladung_s": first_load, "ladungen": started_loads,
			"einkommen_5_min": income_300, "einkommen_8_min": income_480}))
	if shield_report:
		var losses := 0
		for event in game.battle_review.events:
			if event.player == 0 and event.kind == "Sammlerverlust" and event.time < 480:
				losses += 1
		print("NACHSCHUBSCHILD ", JSON.stringify({"lkw_mit_schild": shielded_ids.size(), "verluste_vor_8_min": losses}))
	if args.has("verlauf"):
		game.sample_battle_review(true)
		print("VERLAUF ", JSON.stringify({"samples": game.battle_review.snapshots, "events": game.battle_review.events}))
	quit()

func _last_contact(game, first: String, second: String) -> int:
	var ai = current_scene.get_node("AI_0")
	ai.set_physics_process(false)
	current_scene.get_node("AI_1").set_physics_process(false)
	# Nach der Eröffnung sind die ersten Sammelpunkte der Fraktionen abgelaufen.
	game.time = 420.0
	for b in game.buildings.duplicate():
		if b.owner_id == 1:
			b.take_damage(b.hp, 0, null)
	for u in game.units.duplicate():
		u.die(-1, null)
	var truck_cell: Vector2i = game.nearest_free(game.world_to_cell(game.players[1].start))
	var truck_pos: Vector3 = game.cell_center(truck_cell)
	var truck = game.spawn_unit(second + "_harv", 1, truck_pos)
	truck.set_physics_process(false)
	var tank
	for i in 8:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 52.0
		var pos: Vector3 = game.cell_center(game.nearest_free(game.world_to_cell(truck_pos + offset)))
		var path: Array = game.find_path(pos, truck_pos)
		if game.flat_dist(pos, truck_pos) > 45.0 and not path.is_empty() and game.world_to_cell(path.back()) == truck_cell:
			tank = game.spawn_unit(first + "_tank", 0, pos)
			break
	if tank == null or ai._spotted_units().has(truck):
		push_error("Nachhut-Test braucht einen befahrbaren Weg und einen anfangs ungesehenen Lkw.")
		return 2
	ai.attackers.append(tank)
	ai._military()
	if tank.target == truck or (tank.order == "attackmove" and game.flat_dist(tank.dest, truck_pos) < 3.0):
		push_error("Nachhut greift einen ungesehenen Lkw an.")
		return 1
	var guard_cell: Vector2i = game.nearest_free(game.world_to_cell(game.players[0].start))
	var guard = game.spawn_unit(first + "_inf", 0, game.cell_center(guard_cell))
	guard.cmd_guard(guard.position)
	# Der Bautrupp meldet den Lkw. Der Panzer ist noch außerhalb seiner eigenen Sichtweite.
	var scout_pos: Vector3 = game.cell_center(game.nearest_free(truck_cell + Vector2i(2, 0)))
	game.spawn_unit(first + "_dozer", 0, scout_pos)
	var escort = game.spawn_unit(second + "_inf", 1, truck_pos)
	escort.set_physics_process(false)
	var contacts: Array = ai._spotted_units()
	if not contacts.has(truck) or not contacts.has(escort):
		push_error("Der Bautrupp muss Lkw und Begleitschutz sehen.")
		return 2
	ai._military()
	if tank.target != null:
		push_error("Freier Panzer verlässt für den bewachten Lkw die Gefechtsplanung.")
		return 1
	escort.die(0, null)
	var start: float = game.time
	ai._military()
	var assigned: bool = tank.target == truck
	var next_order: float = start + 1.2
	while game.time < start + 45.0 and not game.game_over:
		if game.time >= next_order:
			ai._military()
			next_order += 1.2
		await physics_frame
	var won: bool = game.game_over and game.players[0].alive and not game.players[1].alive
	var guarding: bool = guard.order == "guard"
	print("NACHHUT ", JSON.stringify({"partei": first, "karte": game.map_spec.name, "wache": guarding,
		"zielbefehl": assigned, "sieg": won, "sekunden": snappedf(game.time - start, 0.1)}))
	return 0 if assigned and guarding and won else 1
