extends SceneTree
## godot --headless --fixed-fps 60 --script res://tools/troop_orders_smoke.gd -- --autostart --map=41 --noevents
## Für die vorhandene Südbrücke stattdessen: -- --mission=c4 --missionauto

var game
var ctrl
var failures := 0
var troops: Array = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("TRUPPEN ", "OK " if ok else "FEHLER ", label)
	if not ok:
		failures += 1

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game = root.get_node("Game")
	for i in 120:
		if game.running:
			break
		await process_frame
	ctrl = game.ctrl
	if not game.running or game.spectator:
		check(false, "Test mit --autostart oder --mission=c4 --missionauto starten")
		quit(1)
		return
	for player in game.players:
		var ai := current_scene.get_node_or_null("AI_%d" % player.id)
		if ai != null:
			ai.set_physics_process(false)
	for u in game.units:
		u.set_meta("truce", true)
		u.set_physics_process(false)
		u.speed_now = 0.0
	var bridge: bool = game.sites.has("sudbrucke")
	var anchor: Vector2i = game.world_to_cell(game.sites["sudbrucke"] if bridge else Vector3.ZERO)
	if bridge:
		game.mission.set_process(false)
		if not OS.get_cmdline_user_args().has("--orders-garrison"):
			# Im Kapitel wird die Besatzung vor dem Übergang besiegt. Ein stehendes
			# Fahrzeug auf dem Brückendeck bleibt als Hindernis für den Marsch.
			for defender in game.mission._alive("bridge"):
				defender.die(-1, null)
			var parked = game.spawn_unit("west_tank", 0, game.cell_center(anchor + Vector2i(0, 1)))
			parked.set_physics_process(false)
	else:
		# Zwei Höfe mit einem nur zwei Zellen breiten, versetzten Durchgang.
		# Schwere Fahrzeuge planen auf einem eigenen Raster. Die künstlichen
		# Mauern und der Durchgang müssen für die gesamte Gruppe gelten.
		_fill_region(Rect2i(anchor - Vector2i(24, 14), Vector2i(49, 29)), true)
		for strip in [Rect2i(-22, -10, 17, 21), Rect2i(-5, -3, 6, 2),
				Rect2i(0, -3, 2, 7), Rect2i(1, 2, 7, 2), Rect2i(7, -10, 16, 21)]:
			_fill_region(Rect2i(anchor + strip.position, strip.size), false)
		_check_partial(anchor)
	var center: Vector2i = anchor + Vector2i(-15, 0)
	var faction: String = game.players[0].faction
	for i in 8:
		var start: Vector2i = game.nearest_free(center + Vector2i(-3 * (i / 4), (i % 4) * 2 - 3))
		var unit_id := faction + ("_inf" if i % 2 == 0 else "_tank")
		var u = game.spawn_unit(unit_id, 0, game.cell_center(start))
		u.set_meta("truce", true)
		troops.append(u)
	var group_test := OS.get_cmdline_user_args().has("--group-orders")
	if group_test:
		# Ruhende Reserve weit vom Durchgang, damit der echte Gruppenschwellwert greift.
		for i in maxi(0,84-game.units.size()):
			var c := Vector2i(5+i%10,5+i/10)
			var reserve = game.spawn_unit(faction+"_inf",0,game.cell_center(c))
			reserve.set_meta("truce",true)
			reserve.set_physics_process(false)
	ctrl.set_selection(troops)
	if not bridge:
		# Ein ausschließlich für schwere Fahrzeuge passierbares Ziel simulieren.
		game.refresh_unit_index()
		var obstacle: Vector2i = anchor + Vector2i(-8,0)
		game.set_land_solid(obstacle,true)
		var goal: Vector3 = game.cell_center(obstacle)
		var normal_cost: float = game.astar_heavy.get_point_weight_scale(center)
		var heavy_route: Array = game.path_around_units(troops[1],goal)
		check(not heavy_route.is_empty() and heavy_route.back() == goal,"Schweres Fahrzeug nutzt sein eigenes Ausweichraster")
		check(game.path_around_units(troops[0],goal).is_empty(),"Infanterie respektiert gesperrte Zielzelle")
		check(game.astar_heavy.get_point_weight_scale(center) == normal_cost,"Ausweichkosten zurückgesetzt")
		game.set_land_solid(obstacle,false)
		# Eine freie Formation muss die seitliche Reihenfolge über beide Reihen halten.
		var center_goal: Vector3 = game.cell_center(anchor + Vector2i(15,0))
		ctrl.command_at(center_goal, null, false)
		var crossings := 0
		for a in troops:
			for b in troops:
				if a.position.z < b.position.z and a.dest.z > b.dest.z + 0.01:
					crossings += 1
		check(crossings == 0, "Freie Formation ohne Seitenwechsel zwischen den Reihen")
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.ctrl_pressed = true
	ctrl._key(key)
	check(ctrl.formation_locked(troops), "Strg+F speichert die Aufstellung")
	if not bridge:
		ctrl.command_at(game.cell_center(anchor + Vector2i(-2, -3)), null, false)
		var slots := {}
		for u in troops:
			var cell: Vector2i = game.world_to_cell(u.dest)
			if game.is_free(cell):
				slots[cell] = true
		check(slots.size() == troops.size(), "Acht verschiedene begehbare Zielplätze im Durchgang")
	var first: Vector3 = game.cell_center(anchor + Vector2i(13, 0))
	var last: Vector3 = game.cell_center(anchor + Vector2i(18, 0))
	ctrl.command_at(first, null, false)
	ctrl.command_at(last, null, false, true)
	var desired := []
	for u in troops:
		if u.waypoints.size() != 1:
			check(false, "Wegpunkt für jede Einheit vorhanden")
			quit(1)
			return
		desired.append(u.waypoints[0].goal)
	check(troops.all(func(u): return u.march_speed > 0 and u.waypoints.size() == 1), "Marschtempo und Wegpunkt für alle acht Einheiten")
	if not bridge:
		var route_ok := true
		for i in range(1, troops.size()):
			var before: Vector3 = troops[i].position - troops[0].position
			var after: Vector3 = desired[i] - desired[0]
			if Vector2(before.x - after.x, before.z - after.z).length() > 0.1:
				route_ok = false
		check(route_ok, "Freie Zielplätze erhalten die gespeicherten Abstände")
	var blocked_step := false
	for tick in 3600:
		await physics_frame
		for u in troops:
			if not game.is_free(game.world_to_cell(u.position)):
				blocked_step = true
		if troops.all(func(u): return u.order == "idle" and game.flat_dist(u.position, u.dest) < 3.0):
			break
	var arrived := 0
	for i in troops.size():
		var u = troops[i]
		if u.order == "idle" and u.waypoints.is_empty() and game.flat_dist(u.position, desired[i]) < 3.0:
			arrived += 1
		else:
			print("TRUPPEN DIAG ", i, " ", u.order, " pos ", u.position.round(), " ziel ", desired[i].round(), " pfad ", u.path.slice(0, 2))
			for near_unit in game.units_near(u.position, 5):
				print("TRUPPEN NACHBAR ", near_unit.def.id, " ", near_unit.position, " r=", near_unit.radius, " v=", near_unit.speed_now)
	check(arrived == troops.size(), "%d/8 erreichen die Zielaufstellung auf %s" % [arrived, "der Südbrücke" if bridge else "der Engstellenkarte"])
	check(not blocked_step, "Alle Einheiten passieren auf freien Zellen")
	ctrl.toggle_formation()
	check(not ctrl.formation_locked(troops), "Aufstellung gelöst")
	if OS.get_cmdline_user_args().has("--loose-return"):
		await _return_on_foot(center)
		quit(1 if failures else 0)
		return
	if not bridge:
		await _check_guard(anchor)
	check(game.running, "Simulation aktiv")
	if group_test:
		print("VERBAND Fahrzeuge ",game.vehicle_steps," Nachbarlisten ",game.dense_steps)
		check(game.vehicle_steps>0 and game.dense_steps>0,"Fahrzeugbewegung und Nachbarlisten aktiv")
	if game.verify_motion:
		print("MOTION Schritte ",game.motion_steps," Abweichungen ",game.motion_errors)
		check(game.motion_steps > 0 and game.motion_errors == 0,"Bewegungsvergleich")
	quit(1 if failures else 0)

func _return_on_foot(center: Vector2i) -> void:
	var foot := troops.filter(func(u): return not u.is_vehicle)
	var goal: Vector3 = game.cell_center(center)
	game.ctrl._formation_move(foot,goal,false)
	var cells := {}
	var depths := {}
	for u in foot:
		cells[game.world_to_cell(u.dest)] = true
		depths[snappedf(u.dest.x,0.1)] = true
	check(cells.size()==4 and depths.size()>=3,"Vier eigene Plätze in gestaffelten Reihen")
	var blocked := false
	for tick in 3600:
		await physics_frame
		for u in foot:
			if not game.is_free(game.world_to_cell(u.position)):
				blocked = true
		if foot.all(func(u): return u.order=="idle" and game.flat_dist(u.position,u.dest)<3.0):
			break
	check(not blocked,"Rückweg durch freie Zellen")
	check(foot.all(func(u): return u.order=="idle" and game.flat_dist(u.position,u.dest)<3.0),
		"Vier Infanteristen erreichen die lockere Aufstellung")

func _fill_region(rect: Rect2i, solid: bool) -> void:
	game.astar_heavy.fill_solid_region(rect,solid)
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			game.set_land_solid(Vector2i(x,z),solid)

func _check_partial(anchor: Vector2i) -> void:
	var start: Vector2i = anchor + Vector2i(-20,-8)
	var end: Vector2i = start + Vector2i(12,12)
	for heavy in [false,true]:
		var route: Array = game.find_path(game.cell_center(start), game.cell_center(end), false, heavy)
		check(route == [game.cell_center(end)],"Freie Diagonale ohne Zwischenstopp")
		var corner := Rect2i(start + Vector2i(6,5),Vector2i.ONE)
		_fill_region(corner,true)
		route = game.find_path(game.cell_center(start),game.cell_center(end),false,heavy)
		var last := start
		var clear := route.size() > 1
		for point in route:
			var cell: Vector2i = game.world_to_cell(point)
			clear = clear and game.line_clear(last,cell,false,heavy)
			last = cell
		check(clear and last == end,"Diagonale umgeht die gesperrte Ecke")
		_fill_region(corner,false)
	var isolated := anchor + Vector2i(0, -11)
	game.set_land_solid(isolated, false)
	var p: Array = game.find_path(game.cell_center(anchor + Vector2i(-10, 0)), game.cell_center(isolated))
	check(not p.is_empty() and game.world_to_cell(p.back()) != isolated, "Teilpfad endet vor der isolierten Zielzelle")

func _check_guard(anchor: Vector2i) -> void:
	var u = troops[0]
	ctrl.set_selection([u])
	var post: Vector3 = game.cell_center(anchor + Vector2i(12, 4))
	ctrl.command_at(post, null, false)
	ctrl.command_at(post + Vector3(2, 0, 0), null, true, true)
	ctrl.begin_guard()
	check(ctrl.mode == "guard", "Wachmodus aktiv")
	ctrl.guard_at(post)
	ctrl.cancel_mode()
	check(u.order == "guard" and u.waypoints.is_empty(), "Wachbefehl ersetzt die Route")
	for i in 600:
		await physics_frame
		if game.flat_dist(u.position, post) < 1.5:
			break
	check(game.flat_dist(u.position, post) < 1.5, "Wache bezieht ihren Posten")
	var intruder = game.spawn_unit("red_tank", 1, post + Vector3(9, 0, 0))
	intruder.set_physics_process(false)
	for i in 120:
		await physics_frame
		if u.target == intruder:
			break
	check(u.target == intruder, "Wache reagiert auf einen Gegner am Posten")
	intruder.position = post + Vector3(75, 0, 0)
	u.position = post + Vector3(6, 0, 0)
	for i in 360:
		await physics_frame
		if u.target == null and game.flat_dist(u.position, post) < 1.5:
			break
	check(u.order == "guard" and u.target == null and game.flat_dist(u.position, post) < 1.5, "Wache bricht Verfolgung ab und kehrt zurück")
	ctrl.command_at(post + Vector3(4, 0, 0), null, false)
	ctrl.command_at(post, null, true, true)
	game.issue(["stop", game.nids([u])])
	check(u.order == "idle" and u.waypoints.is_empty(), "Stopp verwirft alle weiteren Wegpunkte")
