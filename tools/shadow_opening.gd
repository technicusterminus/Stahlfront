extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/shadow_opening.gd -- --opening=bridge --opponent=red --aiseed=41 --speed=4
## --opening=land|bridge|coast, --swap-starts tauscht nur die Startpositionen.
## --verify-opening prüft Überleben, Werkstatt und Nachschubüberfall bis 5:00.
## --midgame spielt bis 15:00 oder zur Entscheidung und misst ab 5:00.
## --endgame verlängert den Gefechtstest auf 30:00.
## --verify-win verlangt einen Sieg der Schattenfront bis 15:00, mit --endgame bis 30:00.

var game
var ai
var first := {}
var raided := {}
var fired := {}
var returned := {}
var samples := []
var first_supply_distance := -1.0
var midgame := false
var seen_vehicles := {}
var vehicle_output := {}
var raid_times := []
var previous_raid := 0.0
var max_factories := 0
var max_supplies := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	var ai_hash := FileAccess.get_sha256("res://scripts/ai.gd")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var args: Dictionary = current_scene.args
	midgame = args.has("midgame") or args.has("verify-win") or args.has("endgame")
	var kind := str(args.get("opening", "land"))
	var opponent := str(args.get("opponent", "west"))
	if kind not in ["land", "bridge", "coast"] or opponent not in ["red", "west"] or game.running:
		push_error("Freies Gefecht mit --opening=land|bridge|coast und --opponent=west|red starten.")
		quit(2)
		return
	var spec: Dictionary
	match kind:
		"land": spec = load("res://scripts/maps.gd").preset(30)
		"bridge": spec = load("res://scripts/missions.gd").by_id("c4").map
		"coast": spec = load("res://scripts/maps.gd").preset(41)
	var ai_seed := int(args.get("aiseed", 41))
	current_scene.start_match({"map": spec, "faction": "shadow", "enemy_factions": [opponent],
		"enemies": 1, "difficulty": 1, "spectate": true, "ai_seed": ai_seed, "swap_starts": args.has("swap-starts")})
	ai = current_scene.get_node("AI_0")
	var next_second := 1
	var limit := 900 if midgame else 300
	if args.has("endgame"):
		limit = 1800
	var opening_ok := false
	while game.time < limit and not game.game_over:
		await physics_frame
		if game.time >= next_second:
			_observe(next_second)
			if next_second == 300:
				opening_ok = game.players[0].alive and first.has("factory") and not fired.is_empty()
			if midgame:
				_observe_midgame(next_second)
			if next_second % 60 == 0:
				_sample(next_second)
			next_second += 1
	if samples.is_empty() or samples.back().time < int(game.time):
		_sample(int(game.time))
	var result := {"map": kind, "opponent": opponent, "swapped": args.has("swap-starts"),
		"seed": ai_seed, "ai_sha256": ai_hash, "elapsed": roundi(game.time), "alive": game.players[0].alive, "first": first,
		"supply_to_depot": first_supply_distance,
		"raiders": raided.size(), "fired_on_logistics": fired.size(), "returned_after_fire": returned.size(),
		"samples": samples, "loss_events": game.battle_review.events}
	if midgame:
		result.merge({"ended": game.game_over, "opponent_alive": game.players[1].alive,
			"vehicle_output": vehicle_output, "raid_times": raid_times,
			"max_supplies": max_supplies, "max_factories": max_factories})
	print("MIDGAME " if midgame else "OPENING ", JSON.stringify(result))
	if game.time < 300.0:
		opening_ok = game.players[0].alive and first.has("factory") and not fired.is_empty()
	if args.has("verify-win") and not (game.game_over and game.players[0].alive and not game.players[1].alive):
		printerr("Erwarteter Sieg der Schattenfront bis %d:00 ausgeblieben (Karte %s, Gegner %s, Seed %d)." % [int(limit / 60.0), kind, opponent, ai_seed])
		quit(1)
		return
	quit(1 if args.has("verify-opening") and not opening_ok else 0)

func _observe(second: int) -> void:
	for b in game.buildings:
		if b.owner_id == 0 and b.complete and not first.has(b.def.role):
			first[b.def.role] = second
		if b.owner_id == 0 and b.def.role == "supply" and first_supply_distance < 0.0:
			var depot = game.nearest_supply_depot(b.position)
			if depot != null:
				first_supply_distance = snappedf(game.flat_dist(b.position, depot.position), 0.1)
	for u in ai.raiders:
		if is_instance_valid(u) and u.alive and u.def.id == "shadow_bike":
			raided[game.nid(u)] = true
			if not first.has("raid"):
				first.raid = second
	for u in game.units:
		if u.owner_id != 0 or u.def.id != "shadow_bike" or not u.alive:
			continue
		if not first.has("bike"):
			first.bike = second
		var id: int = game.nid(u)
		if not raided.has(id):
			continue
		if is_instance_valid(u.target) and u.target.def.role in ["harvester", "dozer"] and u._last_fire_t >= game.time - 1.0:
			fired[id] = true
			if not first.has("logistics_fire"):
				first.logistics_fire = second
		if fired.has(id) and game.flat_dist(u.position, ai.hq_pos) < 35.0:
			returned[id] = true

func _sample(second: int) -> void:
	game.sample_battle_review(true)
	var frame: Dictionary = game.battle_review.snapshots.back()
	samples.append({"time": second, "sides": frame.players.duplicate(true), "next_build": ai._next_role(),
		"credits": int(game.players[0].credits), "stock": game.players[0].res.duplicate()})
	if midgame and second >= 300:
		samples.back().merge({"factories": ai._count_role("factory", false), "supplies": ai._count_role("supply", false),
			"waves": ai.wave, "raids": raid_times.size(), "vehicles": vehicle_output.duplicate()})
		print("MID_SAMPLE ", JSON.stringify(samples.back()))

func _observe_midgame(second: int) -> void:
	if ai.next_raid != previous_raid:
		previous_raid = ai.next_raid
		if second > 300 and not ai.raiders.is_empty():
			raid_times.append(second)
	if second < 300:
		return
	max_factories = maxi(max_factories, ai._count_role("factory", false))
	max_supplies = maxi(max_supplies, ai._count_role("supply", false))
	for u in game.units:
		if u.owner_id != 0 or not u.alive or u.def.get("built_at") != "factory":
			continue
		var id: int = game.nid(u)
		if not seen_vehicles.has(id):
			seen_vehicles[id] = true
			if second > 300:
				vehicle_output[u.def.id] = vehicle_output.get(u.def.id, 0) + 1
