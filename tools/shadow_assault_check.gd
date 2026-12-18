extends "res://tools/graphics_smoke.gd"
## Zwei gestaffelte Angriffe und die Zeitgrenze für die Basisabwehr.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	current_scene.start_match({"map":load("res://scripts/maps.gd").preset(30),"faction":"shadow",
		"enemy_factions":["west"],"enemies":1,"difficulty":1,"ai_seed":41,"spectate":true,"skirmish_events":false})
	var ai = current_scene.get_node("AI_0")
	check(ai._shadow_duel() and not current_scene.get_node("AI_1")._shadow_duel(),"Fraktionsgrenze")
	ai.free_match = false
	check(not ai._shadow_duel(),"Kampagne")
	ai.free_match = true
	ai.shore_duel = true
	check(not ai._shadow_duel(),"Küstenstrategie")
	ai.shore_duel = false
	ai.first_bike_raid = false
	ai.shadow_midgame = true
	var base: Vector3 = game.players[0].start
	var site = game.suggest_supply_site("west_supply",1,game.nearest_supply_depot(game.players[1].start))
	var store = game.spawn_building("west_supply",1,site,true)
	check(ai._shadow_objective(ai._enemy_target())==store,"Versorgungsziel fehlt")
	var force: Array = []
	for i in 40:
		force.append(game.spawn_unit("shadow_tech" if i<14 else "shadow_tank",0,base+Vector3(i%8,0,i/8)*3))
	check(ai._shadow_vanguard(force,7).is_empty(),"Offene Front gegen Westbund aufgeteilt")
	# Auf einer Brücke bleibt der gestaffelte Angriff erhalten.
	var original_map: Dictionary = game.map_spec
	game.map_spec = original_map.duplicate()
	game.map_spec["causeway"] = 12.0
	check(not ai._shadow_vanguard(force,7).is_empty(),"Kleine mobile Vorhut fehlt")
	var reinforced := force.duplicate()
	for i in 2:
		reinforced.append(game.spawn_unit("shadow_tank",0,base+Vector3.BACK*(18+i*3)))
	check(ai._shadow_vanguard(reinforced,7).is_empty(),"Große Angriffswelle an der Engstelle geteilt")
	for u in reinforced.slice(force.size()):
		game.remove_object(u)
		u.queue_free()
	check(ai._shadow_vanguard(force.slice(0,15),7).is_empty(),"Kleine Truppe geteilt")
	check(ai._shadow_vanguard(force.slice(10),7).is_empty(),"Zu wenige schnelle Fahrzeuge")
	game.time = 301
	ai._military()
	var first: int = ai.attackers.size()
	check(first>=7 and first<=10 and ai.attackers.all(func(u): return u.def.speed>=9.0),"Vorhut")
	game.time = 362
	game.players[0].attacked_pos = base
	game.players[0].attacked_at = game.time
	ai._military()
	check(ai.attackers.size()==first,"Gegenstoß bei Basisalarm")
	game.time = 387
	game.players[0].attacked_at = game.time
	ai._military()
	check(ai.attackers.size()>first+10,"Dauerhafter Stillstand")
	game.map_spec = original_map
	_check_training(ai,base)
	print("VORHUT ",first," MIT HAUPTGRUPPE ",ai.attackers.size()," FEHLER ",errors)
	quit(errors)

func _check_training(ai,base: Vector3) -> void:
	var p: Dictionary = game.players[0]
	var cell: Vector2i = game.world_to_cell(base)
	game.time = 410
	p.credits = 8000
	for kind in p.res:
		p.res[kind] = 500
	game.spawn_building("shadow_factory",0,cell+Vector2i(7,0),true)
	var camp = game.spawn_building("shadow_barracks",0,cell+Vector2i(0,7),true)
	check(ai._next_role()!="barracks","Leeres Ausbildungslager reicht")
	for i in 2:
		check(camp.queue_unit("shadow_at")=="","RPG-Auftrag")
	check(ai._next_role()=="barracks","Ausgelastetes Lager ohne Ausbau")
	p.credits = 1000
	check(ai._next_role()!="barracks","Kein Ausbau aus knapper Kasse")
	p.credits = 12000
	game.spawn_building("shadow_barracks",0,cell-Vector2i(0,7),false)
	check(ai._next_role()!="barracks","Laufender Bau doppelt bestellt")
