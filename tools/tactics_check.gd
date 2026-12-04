extends SceneTree
## Prüft die Regeln aus scripts/tactics.gd mit Attrappen: Flanke, Höhe, Niederhalten.
## godot --headless --script res://tools/tactics_check.gd
## Gerenderter Klicktest: godot --script res://tools/tactics_check.gd -- --ui-click --autostart --map=41 --opponent=red --aiseed=41

const Tactics = preload("res://scripts/tactics.gd")

class Dummy:
	var is_unit = true
	var is_vehicle = false
	var flying = false
	var heading = 0.0
	var position = Vector3.ZERO
	var def = {"hero": false}
	var garrison = -1
	var hp = 100.0
	var max_hp = 100.0
	var suppress = 0.0
	var pinned = false
	var last_hit_t = -99.0

var fails := 0

func check(name: String, got: float, want: float) -> void:
	var ok := absf(got - want) < 0.001
	if not ok:
		fails += 1
	print("%s %s: %.3f (erwartet %.3f)" % ["OK  " if ok else "FEHL", name, got, want])

func _init() -> void:
	var tank := Dummy.new()
	tank.is_vehicle = true
	var shooter := Dummy.new()
	# heading 0 = Blick nach +z
	shooter.position = Vector3(0, 0, 20)
	check("Panzer von vorn", Tactics.position_mod(tank, shooter, "shell"), 1.0)
	shooter.position = Vector3(20, 0, 0)
	check("Panzer von der Seite", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_SIDE)
	shooter.position = Vector3(0, 0, -20)
	check("Panzer von hinten", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_REAR)
	check("Artillerie ohne Flanke", Tactics.position_mod(tank, shooter, "artillery"), 1.0)
	shooter.position = Vector3(0, 4, 20)
	check("Panzer von vorn, von oben", Tactics.position_mod(tank, shooter, "shell"), Tactics.HIGH)
	shooter.position = Vector3(0, -4, -20)
	check("Panzer von hinten, von unten", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_REAR * Tactics.LOW)
	var soldier := Dummy.new()
	shooter.position = Vector3(0, 0, -20)
	check("Infanterie ohne Flanke", Tactics.position_mod(soldier, shooter, "bullet"), 1.0)
	shooter.flying = true
	shooter.position = Vector3(0, 30, 0)
	check("Flieger ohne Höhenbonus", Tactics.position_mod(soldier, shooter, "bullet"), 1.0)
	check("ohne Angreifer", Tactics.position_mod(soldier, null, "bullet"), 1.0)

	Tactics.press(soldier, 20.0, "bullet")
	check("Druck nach 20 % Schaden", soldier.suppress, 0.5)
	check("noch nicht niedergehalten", float(soldier.pinned), 0.0)
	Tactics.press(soldier, 20.0, "bullet")
	check("niedergehalten nach 40 %", float(soldier.pinned), 1.0)
	Tactics.press(soldier, 50.0, "bullet")
	check("Druck gedeckelt", soldier.suppress, 1.5)
	var hero := Dummy.new()
	hero.def = {"hero": true}
	Tactics.press(hero, 90.0, "bullet")
	check("Held bleibt standhaft", hero.suppress, 0.0)
	var sapper := Dummy.new()
	Tactics.press(sapper, 90.0, "shell")
	check("Kanone hält nicht nieder", sapper.suppress, 0.0)
	_check_feedback.call_deferred()

func _check_feedback() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running:
		current_scene.start_match({"map": load("res://scripts/maps.gd").preset(41), "faction": "west",
			"enemy_factions": ["red"], "enemies": 1, "difficulty": 1, "ai_seed": 41, "spectate": false})
	var start: Vector3 = game.players[0].start
	var tank = game.spawn_unit("west_tank", 0, start)
	var enemy = game.spawn_unit("red_tank", 1, start + Vector3(0, 0, -10))
	tank.heading = 0.0
	enemy.position.y = tank.position.y
	game.apply_damage(tank, 20.0, "shell", 1, enemy)
	game.ctrl.set_selection([tank])
	game.hud._update_info()
	check("Hecktreffer im HUD", float(game.hud.info_status.text.contains("+35 % Schaden")), 1.0)
	enemy.position = tank.position + Vector3(0, 4, 10)
	game.apply_damage(tank, 20.0, "shell", 1, enemy)
	game.hud._update_info()
	check("Höhenvorteil im HUD", float(game.hud.info_status.text.contains("+15 % Schaden")), 1.0)
	var soldier = game.spawn_unit("west_inf", 0, start + Vector3(4, 0, 0))
	game.apply_damage(soldier, soldier.max_hp * 0.45, "bullet", 1)
	game.ctrl.set_selection([soldier])
	game.hud._update_info()
	check("Niederhalten im HUD", float(game.hud.info_status.text.contains("Niedergehalten")), 1.0)
	game.time += 3.0
	Tactics.relax(soldier, 3.0, game.time)
	game.hud._update_info()
	check("Entwarnung im HUD", float(not game.hud.info_status.text.contains("Niedergehalten")), 1.0)
	enemy.position = game.players[1].start
	tank.cmd_stop()
	var pivot_cell: Vector2i = game.nearest_free(game.world_to_cell(start + start.direction_to(Vector3.ZERO) * 20.0))
	tank.place_at(game.cell_center(pivot_cell))
	var pivot: Vector3 = tank.position
	var rear: Vector3 = pivot + Vector3(0, 0, -10)
	tank.heading = 0.0
	game.hud._rebuild_grid()
	check("Infanterie ohne Ausrichten-Kachel", float(_face_button(game.hud.action_grid) == null), 1.0)
	game.ctrl.set_selection([tank, soldier])
	game.hud._rebuild_grid()
	var face := _face_button(game.hud.action_grid)
	check("Ausrichten-Kachel in gemischter Auswahl", float(face != null), 1.0)
	if face != null:
		face.pressed.emit()
	check("Kachel öffnet Richtungswahl", float(game.ctrl.mode == "face"), 1.0)
	var cancel := InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	game.ctrl._mouse_button(cancel)
	check("Rechtsklick bricht Richtungswahl ab", float(game.ctrl.mode.is_empty() and tank.order != "face"), 1.0)
	if "--ui-click" in OS.get_cmdline_user_args() and face != null:
		game.cam.look_at_pos(pivot.lerp(rear, 0.5))
		for frame in 4:
			await process_frame
		face = _face_button(game.hud.action_grid)
		if face == null:
			push_error("Ausrichten-Kachel fehlt nach dem HUD-Neuaufbau.")
			quit(1)
			return
		var world_target := Vector3(rear.x, game.terrain.ground_y(rear.x, rear.z), rear.z)
		var goal_pixel: Vector2 = game.cam.cam.unproject_position(world_target)
		print("ZIELPIXEL ", goal_pixel, " Fenster=", root.size, " Kachel=", face.get_global_rect())
		check("Zielpunkt außerhalb der Befehlsleiste", float(not game.hud.mouse_over_ui(goal_pixel)), 1.0)
		_click(face.get_global_rect().get_center())
		check("Mausklick auf Kachel öffnet Richtungswahl", float(game.ctrl.mode == "face"), 1.0)
		var motion := InputEventMouseMotion.new()
		motion.position = goal_pixel
		root.push_input(motion, true)
		await process_frame
		await process_frame
		check("Vorschau hat ein Gelände-Ziel", float(game.ctrl.hover_ground != null and tank.order != "face"), 1.0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/tactics_face_ui.png")
		_click(goal_pixel)
		check("Mausklick ins Gelände gibt den Drehbefehl", float(tank.order == "face" and game.ctrl.mode.is_empty()), 1.0)
	else:
		game.ctrl.face_at(rear)
	check("Infanterie behält ihren Befehl", float(soldier.order != "face"), 1.0)
	for frame in 90:
		await physics_frame
		if tank.order != "face":
			break
	check("Wanne dreht zum Ziel", float(absf(angle_difference(tank.heading, PI)) < 0.02), 1.0)
	check("Drehung hält Stellung", game.flat_dist(tank.position, pivot), 0.0)
	enemy.position = rear
	enemy.position.y = tank.position.y
	game.apply_damage(tank, 20.0, "shell", 1, enemy)
	check("Front statt Heck nach Drehung", tank.last_position_mod, 1.0)
	enemy.position = game.players[1].start
	var wing_cell: Vector2i = game.nearest_free(game.world_to_cell(pivot + Vector3(10, 0, 0)))
	var wing = game.spawn_unit("west_tank", 0, game.cell_center(wing_cell))
	var center: Vector3 = (tank.position + wing.position) * 0.5
	var nearby := center + Vector3(0, 0, 3)
	game.ctrl.set_selection([tank, wing])
	check("Ohne Formation drehen Fahrzeuge zum Zielpunkt", float(not game.ctrl.formation_face_offset(nearby, [tank, wing]).is_finite()), 1.0)
	game.ctrl.toggle_formation()
	check("Formationsvorschau zeigt gemeinsame Richtung", game.ctrl.formation_face_offset(nearby, [tank, wing]).distance_to(Vector3(0, 0, 3)), 0.0)
	game.ctrl.face_at(nearby)
	for frame in 90:
		await physics_frame
		if tank.order != "face" and wing.order != "face":
			break
	check("Erster Panzer richtet sich parallel aus", absf(angle_difference(tank.heading, 0.0)), 0.0)
	check("Zweiter Panzer richtet sich parallel aus", absf(angle_difference(wing.heading, 0.0)), 0.0)
	var defender = game.spawn_unit("red_tank", 1, pivot + Vector3(0, 0, 35))
	var threat = game.spawn_unit("west_tank", 0, defender.position + Vector3(0, 0, -12))
	threat.position.y = defender.position.y
	defender.heading = 0.0
	threat.heading = 0.0
	defender.cd = 10.0
	threat.cd = 10.0
	check("KI-Panzer zeigt zuerst das Heck", Tactics.position_mod(defender, threat, "shell"), Tactics.FLANK_REAR)
	for frame in 150:
		defender._engage(threat, 1.0 / 60.0)
		threat._engage(defender, 1.0 / 60.0)
	check("KI-Panzer richtet die Front zum aktiven Gegner", Tactics.position_mod(defender, threat, "shell"), 1.0)
	check("Eigener Panzer behält die gewählte Wannenrichtung", threat.heading, 0.0)
	print("TACTICS %s" % ("ok" if fails == 0 else "%d Fehler" % fails))
	quit(1 if fails else 0)

func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = pressed
		root.push_input(event, true)

func _face_button(grid: Control) -> Button:
	for button in grid.get_children():
		if button is Button and button.tooltip_text.begins_with("Richtung im Gelände"):
			return button
	return null
