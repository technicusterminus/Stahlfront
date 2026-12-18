extends "res://tools/graphics_smoke.gd"

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var opponent: String = current_scene.args.get("opponent","shadow")
	var flank: bool = current_scene.args.has("flank")
	current_scene.start_match({"map":load("res://scripts/handmaps.gd").maps()[2 if flank else 0],
		"faction":"red","enemy_factions":[opponent],"enemies":1,"difficulty":1,"ai_seed":3011,
		"spectate":true,"skirmish_events":false,"swap_starts":current_scene.args.has("swap-starts")})
	var ai = current_scene.get_node("AI_0")
	var home: Vector3 = game.players[0].start
	var local = game.nearest_supply_depot(home)
	if flank:
		_check_expansion(ai, local)
		print("FLANKE Fehler ",errors)
		quit(errors)
		return
	var outer = game.nearest_supply_depot(home.normalized()*34.0)
	if local == outer or outer == null:
		check(false,"Äußeres Vorkommen fehlt")
		quit(errors)
		return
	var first = _route(local)
	var truck = _route(outer)
	if first == null or truck == null:
		quit(errors)
		return
	game.time = 180
	game.sight_mult = 1.0
	for i in 20:
		game.spawn_unit("red_at" if i < 8 else "red_inf",0,home+Vector3(i%5,0,i/5)*2)
	game.refresh_unit_index()
	ai._staff_red_loading_post()
	var post: Array = ai.loading_guards.duplicate()
	check(post.size()>=2 and post.size()<=5,"Größe der Sicherung")
	check(post.all(func(u): return u.order=="guard" and game.flat_dist(u.guard_pos,outer.position)<15),"Außenposten vor Stammlager")
	for u in post:
		u.position = u.guard_pos
	var bait = game.spawn_unit(opponent+"_harv",1,outer.position+Vector3.RIGHT*2)
	var attacker = game.spawn_unit("shadow_bike" if opponent=="shadow" else "west_dunebuggy",1,outer.position+Vector3.RIGHT*4)
	attacker.cmd_attack(truck)
	game.refresh_unit_index()
	for u in post:
		u.target = bait
	attacker.set_meta("truce",true)
	check(ai._red_raid_contact(truck.position)==null,"Geschützter Kontakt")
	attacker.remove_meta("truce")
	game.on_damaged(truck,1)
	ai._staff_red_loading_post()
	ai._defend_logistics(ai._army(),game.players[0])
	check(post.any(func(u): return u.order=="guard" and u.target==attacker),"Angreifer vor fremdem Sammler")
	check(post.all(func(u): return not ai.logistics_guards.has(u)),"Keine doppelte Zuweisung")
	check(truck._loading_seconds()==1.2,"Zwei Wachen am Verladepunkt")
	game.time += 25.0
	truck.cmd_stop()
	ai._defend_logistics(ai._army(),game.players[0])
	ai._staff_red_loading_post()
	check(post.all(func(u): return not ai.loading_guards.has(u)),"Unbenutzte Außenroute freigeben")
	print("ESKORTE ",opponent," Wachen ",post.size()," Fehler ",errors)
	quit(errors)

func _check_expansion(ai, local) -> void:
	if _route(local) == null:
		return
	var center = game.nearest_supply_depot(Vector3.ZERO)
	var site = ai._find_site("red_supply","supply")
	if site == null:
		check(false,"Kein zweiter Lagerplatz")
		return
	var position_: Vector3 = game.cell_center(site)
	var outer = game.nearest_supply_depot(position_)
	check(outer != local and outer != center and game.flat_dist(outer.position,position_) < 24.0,
		"Zweites Lager an der freien Flanke")
	check(ai._supply_clearance(outer) >= ai._supply_clearance(center) + 32.0,"Abstand zur gegnerischen Basis")
	var path: Array = game.find_path(ai.hq_pos,position_)
	check(not path.is_empty() and game.world_to_cell(path.back()) == site,"Bauplatz erreichbar")

func _route(depot):
	var site = game.suggest_supply_site("red_supply",0,depot)
	if site == null:
		check(false,"Kein Platz für Lager")
		return null
	var truck = game.spawn_unit("red_harv",0,depot.position+Vector3.LEFT*3)
	truck.h_home = game.spawn_building("red_supply",0,site,true)
	truck.cmd_harvest(depot)
	return truck
