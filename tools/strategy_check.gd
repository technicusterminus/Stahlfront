extends "res://tools/graphics_smoke.gd"

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	current_scene.start_match({"map":load("res://scripts/maps.gd").preset(41),"faction":"red",
		"enemy_factions":["west"],"enemies":1,"difficulty":1,"ai_seed":3011,"spectate":true,"skirmish_events":false})
	var red = current_scene.get_node("AI_0")
	var west = current_scene.get_node("AI_1")
	for ai in [red,west]:
		var p: Dictionary = game.players[ai.pid]
		p.credits = 12000
		for kind in p.res:
			p.res[kind] = 500
		p.res.iron = 425
		var jobs := []
		for i in 8:
			jobs.append(ai._harvest_kind(i))
		check(jobs.count("iron")==1 and jobs.count("supply")==7,"Ein kleiner Eisenmangel bindet nur einen Fahrer")
		p.res.iron = 80
		check(ai._harvest_kind(5)=="iron" and ai._harvest_kind(0)=="supply","Zweiter Fahrer bei Eisenmangel")
	_check_fleet(west)
	_check_crossing(red)
	print("STRATEGIE Fehler ",errors)
	quit(errors)

func _check_fleet(west) -> void:
	var site = west._find_site("west_dock","dock")
	if site == null:
		check(false,"Keine Küste")
		return
	var at: Vector3 = game.cell_center(game.nearest_free(site,12,true))
	var fleet := []
	for i in 5:
		fleet.append(game.spawn_unit("west_corvette",1,at+Vector3.RIGHT*i))
	var first = game.spawn_unit("red_speedboat",0,at+Vector3.LEFT*6)
	var second = game.spawn_unit("red_speedboat",0,at+Vector3.RIGHT*9)
	var far = game.spawn_unit("red_speedboat",0,at+Vector3.BACK*80)
	var pair := fleet.slice(0,2)
	west._intercept_ships(pair,[first,second])
	check(pair.is_empty() and fleet[0].target==first and fleet[1].target==second,"Zwei Bedrohungen getrennt abfangen")
	var free := fleet.duplicate()
	west._intercept_ships(free,[first,far])
	check(free.size()==3 and free.has(fleet[4]),"Drei Schiffe bleiben für den Vorstoß frei")

func _check_crossing(red) -> void:
	var p: Dictionary = game.players[0]
	var cell: Vector2i = game.world_to_cell(p.start)
	game.map_spec = game.map_spec.duplicate()
	game.map_spec.causeway = 5.0
	check(not red._red_crossing(),"Werft auf Küstenkarten behalten")
	red.shore_duel = false
	red.free_match = false
	check(not red._red_crossing(),"Kampagne unverändert")
	red.free_match = true
	game.time = 240
	game.spawn_building("red_power",0,cell+Vector2i(0,7),true)
	game.spawn_building("red_power",0,cell+Vector2i(0,-7),true)
	var camp = game.spawn_building("red_barracks",0,cell+Vector2i(-7,0),true)
	var factory = game.spawn_building("red_factory",0,cell+Vector2i(7,0),true)
	for x in [-7,7]:
		game.spawn_building("red_supply",0,cell+Vector2i(x,7),true)
	game.recalc_power(0)
	p.res.steel = 45.0
	check(red._next_role()=="tech","Technik vor dem Ausbau der Flotte")
	red._production()
	check(factory.queue.is_empty(),"Stahl für das Zentrum bleibt erhalten")
	game.spawn_building("red_tech",0,cell+Vector2i(-7,-7),true)
	p.res.steel = 45.0
	red._production()
	check(factory.queue==["red_arty"],"Erste Haubitze statt eines weiteren Nahkämpfers")
	camp.queue.clear()
	for i in 2:
		check(camp.queue_unit("red_inf")=="","Kaserne auslasten")
	check(red._next_role()!="barracks","Kein Ausbau vor der ersten Welle")
	red.wave = 1
	check(red._next_role()=="barracks","Zweite Kaserne am Übergang")
	game.map_spec.causeway = 0.0
	check(red._next_role()!="barracks","Im offenen Gelände bleibt die Baufolge erhalten")
	game.map_spec.causeway = 5.0
	game.spawn_building("red_barracks",0,cell+Vector2i(7,-7),false)
	check(red._next_role()!="barracks","Kein doppelter Ausbau")
	var defs = root.get_node("Defs")
	var next: String = red._next_role()
	var reserve: float = defs.buildings["red_"+next].cost * 0.6
	p.res.steel = 0.0
	for i in 12:
		camp.queue.clear()
		p.credits = reserve + defs.units.red_inf.cost
		red._production()
		check(camp.queue==["red_inf"] and is_equal_approx(p.credits,reserve),"Bezahlbare Einheit trotz knapper Kasse")
