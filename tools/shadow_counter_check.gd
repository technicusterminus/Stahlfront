extends "res://tools/graphics_smoke.gd"
## Küstenpatrouille, Zielwahl, Tarnung und Marschbefehl im freien Duell.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	current_scene.start_match({"map":load("res://scripts/maps.gd").preset(41),"faction":"shadow",
		"enemy_factions":["west"],"enemies":1,"difficulty":1,"ai_seed":41,"spectate":true,"skirmish_events":false})
	var ai = current_scene.get_node("AI_0")
	check(ai.shadow_facing_west and not current_scene.get_node("AI_1").shadow_facing_west,"Gegner")
	var dock = {"def":root.get_node("Defs").buildings.shadow_dock,"queue":[]}
	for id in ["shadow_minisub","shadow_minisub","shadow_skiff"]:
		check(ai._patrol_unit(dock)==id,"Patrouille "+id)
		dock.queue.append(id)
	var at: Vector3 = game.players[0].start
	var gun = game.spawn_unit("shadow_at",0,at)
	var truck = game.spawn_unit("west_dunebuggy",1,at+Vector3.RIGHT*12)
	var tank = game.spawn_unit("west_tank",1,at+Vector3.FORWARD*14)
	game.sight_mult = 1.0
	game.refresh_unit_index(0.04)
	ai._shadow_fire_control()
	check(gun.target==tank,"Panzerpriorität")
	tank.stealthed = true
	ai._shadow_fire_control()
	check(gun.target==truck,"Tarnung")
	tank.stealthed = false
	tank.hp = 10
	tank.shield = 0
	var second = game.spawn_unit("shadow_at",0,at+Vector3.LEFT)
	ai._shadow_fire_control()
	check(gun.target==tank and second.target==truck,"Salve auf zweites Ziel verteilen")
	second.cmd_attack(truck)
	tank.hp = tank.max_hp
	ai._shadow_fire_control()
	check(second.order=="attack" and second.target==truck,"Angriffsbefehl")
	gun.cmd_move(at+Vector3.BACK*6)
	ai._shadow_fire_control()
	check(gun.order=="move" and gun.target==null,"Marschbefehl")
	_check_harbor(ai)
	_check_alarm(ai,at)
	print("KÜSTENABWEHR Fehler ",errors)
	quit(errors)

func _check_harbor(ai) -> void:
	var west = current_scene.get_node("AI_1")
	var site = ai._find_site("shadow_dock","dock")
	var other = west._find_site("west_dock","dock")
	if site == null or other == null:
		check(false,"Werftstandorte fehlen")
		return
	game.spawn_building("shadow_dock",0,site,true)
	var rival = game.spawn_building("west_dock",1,other,true)
	var water: Vector3 = game.cell_center(game.nearest_free(site,12,true))
	var ships := []
	for id in ["shadow_minisub","shadow_minisub","shadow_skiff","shadow_minisub"]:
		ships.append(game.spawn_unit(id,0,water))
	var pair := ships.slice(0,2)
	ai._screen_harbor(pair,1)
	check(pair.size()==1,"Auch ohne Kutter muss ein Angreifer bleiben")
	var outgoing := ships.duplicate()
	ai._screen_harbor(outgoing,1)
	check(outgoing.size()==2 and outgoing.has(ships[2]),"Kutter muss auslaufen")
	check(ships.filter(func(u): return u.order=="guard").size()==2,"Zwei Tauchboote sichern die Werft")
	game.remove_object(rival)
	rival.queue_free()
	outgoing = ships.duplicate()
	ai._screen_harbor(outgoing,1)
	check(outgoing.size()==ships.size(),"Flotte nach Verlust der feindlichen Werft freigeben")

func _check_alarm(ai,at: Vector3) -> void:
	ai.first_bike_raid = false
	var p: Dictionary = game.players[0]
	p.attacked_at = game.time
	p.attacked_pos = at
	for i in 8:
		game.spawn_unit("shadow_inf",0,at+Vector3.LEFT*(i+1))
	game.refresh_unit_index(0.04)
	check(not ai._defend_base(ai._army(),p) and ai.base_guards.size()<=3,"Kleiner Alarm")
	for i in 3:
		game.spawn_unit("west_tank",1,at+Vector3.FORWARD*(i+5))
	game.refresh_unit_index(0.04)
	check(ai._defend_base(ai._army(),p) and ai.base_guards.size()>3,"Basisverteidigung")
