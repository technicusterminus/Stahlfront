extends SceneTree
## Rekrutierung, Figurenwahl und gezielter Einsatz im normalen Gefecht.
## --fraktion=west|red|shadow, optional --bild für ein Bildschirmfoto in .godot/.

var game
var faction := "west"
var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, description: String) -> void:
	if not ok:
		errors += 1
		push_error("HELDENTEST %s: %s" % [faction, description])

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func tile(kind: String, id: String) -> Dictionary:
	for entry in game.hud._btns:
		if entry.kind == kind and entry.id == id:
			return entry
	return {}

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fraktion="):
			faction = arg.trim_prefix("--fraktion=")
	var capture := OS.get_cmdline_user_args().has("--bild")
	if capture and DisplayServer.get_name() == "headless":
		push_error("Für --bild das Spiel mit Grafik starten.")
		quit(2)
		return
	if faction not in ["west", "red", "shadow"]:
		quit(2)
		return
	game = root.get_node("Game")
	seed(41)
	if DisplayServer.get_name() == "headless":
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_size = Vector2i(1600, 900)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	await process_frame
	game.hud._cfg.faction = faction
	game.hud._cfg.enemy_factions = ["red" if faction != "red" else "west"]
	game.hud._cfg.ai_seed = 41
	game.hud._start(false)
	for i in 240:
		await process_frame
		if game.running:
			break
	if not game.running:
		check(false, "Gefecht nicht gestartet")
		quit(1)
		return
	game.cam.edge_scroll = false
	var other: String = game.players[1].faction
	game.spawn_unit(other + "_hero", 1, game.players[1].start)
	check(game.ctrl.next_character() == null, "Gegner über Figurenwahl erreichbar")
	var hq = game.buildings[0]
	var base: Vector2i = game.world_to_cell(hq.position)
	var barracks = game.spawn_building(faction + "_barracks", 0, base + Vector2i(6, 0), true)
	game.spawn_building(faction + "_supply", 0, base + Vector2i(0, 6), true)
	game.players[0].res.gold += 5
	game.ctrl.set_selection([barracks])
	for i in 10:
		await process_frame
	var id := faction + "_hero"
	var stats: Dictionary = root.get_node("Defs").units[id]
	var recruit := tile("train", id)
	if recruit.is_empty() or recruit.btn.disabled:
		check(false, "Figur in der Kaserne nicht verfügbar: " + barracks.can_queue(id))
		quit(1)
		return
	var portrait: Texture2D = recruit.icon.texture
	check(portrait.resource_path.begins_with("res://models/story/p_"), "Porträt fehlt")
	var credits: float = game.players[0].credits
	recruit.btn.pressed.emit()
	check(barracks.queue.has(id) and game.players[0].credits == credits - stats.cost, "Ausbildung oder Kosten falsch")
	check(not barracks.can_queue(id).is_empty(), "Zweiter Ausbildungsauftrag möglich")
	var hero
	for i in 2400:
		await physics_frame
		hero = game.ctrl.next_character()
		if hero != null:
			break
	if hero == null:
		check(false, "Ausbildung nicht abgeschlossen")
		quit(1)
		return
	check(hero.character_id == id and hero.body.get_child(0).scene_file_path == "res://models/units/%s.glb" % id, "Eigenes Modell fehlt")
	check(game.units.filter(func(u): return u.owner_id == 0 and u.def.id == id).size() == 1, "Ein Auftrag hat mehrere Helden ausgebildet")
	var anim: AnimationPlayer = hero.model.get("anim")
	for clip in ["Idle", "Walk", "Shoot", "Die"]:
		check(anim != null and anim.has_animation(clip), "Animation fehlt: " + clip)
	check(hero.has_node("HeroMark"), "Markierung fehlt")
	var dest: Vector3 = hero.position + Vector3(4, 0, 6)
	game.issue(["move", [game.nid(hero)], [dest], false])
	var destination: Vector3 = hero.dest
	game.cam.look_at_pos(hq.position)
	key(KEY_F2)
	check(game.ctrl.selection == [hero] and game.flat_dist(game.cam.position, hero.position) < 0.01, "F2 findet die Figur nicht")
	check(hero.order == "move" and hero.dest == destination, "F2 hat den Marschbefehl unterbrochen")
	for i in 12:
		await process_frame
	var button: Button = game.hud.character_button
	check(button.is_visible_in_tree() and button.icon == portrait, "Figurenknopf fehlt oder zeigt das falsche Porträt")
	game.ctrl.set_selection([hq])
	button.pressed.emit()
	check(game.ctrl.selection == [hero], "Porträt wählt die Figur nicht aus")
	game.issue(["stop", [game.nid(hero)]])
	if capture:
		game.cam.dist = 26.0
		game.cam.dist_target = 26.0
		for i in 15:
			await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg("res://.godot/held_%s.jpg" % faction, 0.94) == OK, "Bild konnte nicht gespeichert werden")
	await ability_test(hero, other)
	await secondary_test(hero, other)
	hero.die(1, null)
	for i in 16:
		await process_frame
	check(not button.visible and game.ctrl.next_character() == null, "Gefallene Figur noch anwählbar")
	if faction == "red":
		game.issue(["train", game.nid(barracks), "red_inf"])
		for i in 1200:
			await physics_frame
			if barracks.queue.is_empty():
				break
		check(game.units.filter(func(u): return u.owner_id == 0 and u.def.id == "red_inf").size() == 2, "Massenrekrutierung der regulären Infanterie fehlgeschlagen")
	print("HELDENTEST %s · Ausbildung, Figurenwahl und beide Zielbefehle: %s" % [faction, "OK" if errors == 0 else "FEHLER"])
	quit(1 if errors else 0)

func ability_test(hero, other: String) -> void:
	var pos: Vector3 = hero.position + Vector3(3, 0, 0)
	var target_type := other + ("_inf" if faction == "west" else "_tank")
	var target = game.spawn_unit(target_type, 1, pos)
	game.cam.look_at_pos(target.position)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.cam.cam.unproject_position(target.aim_point())
	click.global_position = click.position
	key(KEY_D)
	check(game.ctrl.mode == "ability", "D öffnet die Zielwahl nicht")
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	if hero.ability_target != target:
		check(false, "Zielklick bei %s verfehlt (sichtbar %s, Oberfläche %s, Auswahl %s)" % [click.position, target.visible, game.hud.mouse_over_ui(click.position), game.ctrl.pick(click.position)])
		return
	for i in 3:
		await physics_frame
	check(hero.ability_ready_t > game.time, "Fähigkeit nicht ausgelöst")
	if faction == "west":
		check(not is_instance_valid(target) or not target.alive, "Kopfschuss hat die Infanterie nicht ausgeschaltet")
	else:
		var delay := 3.0 if faction == "shadow" else 5.0
		var fired: float = hero.ability_ready_t - (60.0 if faction == "shadow" else 30.0)
		while game.time < fired + delay - 0.15:
			await physics_frame
		check(is_instance_valid(target) and target.alive and target.owner_id == 1, "Wirkung vor Ablauf der Zeit")
		while game.time < fired + delay + 0.15:
			await physics_frame
		if faction == "shadow":
			check(game.units.any(func(u): return u.alive and u.owner_id == 0 and u.def.id == target_type), "Fahrzeug nicht übergelaufen")
		else:
			check(not is_instance_valid(target) or not target.alive, "Sprengladung hat den Panzer nicht zerstört")
	for i in 12:
		await process_frame
	var ability := tile("ability", "")
	check(not ability.is_empty() and ability.btn.disabled, "Abklingzeit im Befehlsfeld fehlt")

func click_position(pos: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = pos
		click.global_position = pos
		click.pressed = down
		root.push_input(click, true)

func secondary_test(hero, other: String) -> void:
	var heroes = load("res://scripts/heroes.gd")
	var choice: String = heroes.SECONDARY[hero.def.ability]
	var slot := tile("ability", choice)
	if slot.is_empty():
		check(false, "Zweite Fähigkeit fehlt")
		return
	check(slot.btn.disabled, "R direkt nach D verfügbar")
	key(KEY_R)
	check(game.ctrl.mode != "ability", "R umgeht die gemeinsame Abklingzeit")
	while game.time < hero.ability_ready_t + 0.3:
		await physics_frame
	check(not slot.btn.disabled, "Zweiter Befehl nach der Wartezeit noch gesperrt")
	game.players[0].team = 2
	var ally: int = game.add_player(faction, false, game.players[0].start).id
	game.players[ally].team = 2
	game.spawn_building(faction + "_hq", ally, game.world_to_cell(game.players[0].start) + Vector2i(12, 0), true)
	var pos: Vector3 = hero.position + Vector3(4, 0, 0)
	var target
	match choice:
		"mark":
			target = game.spawn_unit("red_heavy", 1, pos)
			target.weapon = null
			target.set_physics_process(false)
		"repair":
			target = game.spawn_unit(faction + "_tank", ally, pos)
			target.hp -= 340.0
		"divert":
			var site: Vector2i = game.world_to_cell(hero.position) + Vector2i(0, 6)
			var supply := other + "_supply"
			var found := false
			for x in range(-6, 7):
				for z in range(-4, 7):
					var cell := site + Vector2i(x, z)
					if game.can_place(supply, cell, -1) == "":
						target = game.spawn_building(supply, 1, cell, true)
						found = true
						break
				if found:
					break
			if not found:
				check(false, "Kein Bauplatz für das Testdepot")
				return
			hero.place_at(target.position + Vector3(target.radius + 2, 0, 0))
	game.cam.look_at_pos(target.position)
	game.update_fog()
	check_ai_choice(hero, target, ally, other, choice)
	click_position(slot.btn.get_global_rect().get_center())
	check(game.ctrl.mode == "ability" and game.ctrl.ability_choice == choice, "Zweiter Knopf öffnet nicht den passenden Befehl")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(game.ctrl.mode == "ability" and game.ctrl.ability_choice == choice, "R öffnet nicht den passenden Befehl")
	click_position(game.cam.cam.unproject_position(hero.aim_point()))
	check(game.ctrl.mode == "ability" and hero.ability_state == "", "Unzulässiges Ziel verbraucht den Befehl")
	# Derselbe Befehl erreicht die Simulation auch über alte Aufnahmen und über LAN.
	game.exec_cmd(1, ["ability", game.nid(hero), game.nid(target), choice])
	game.exec_cmd(0, ["ability", game.nid(hero), game.nid(target), "unbekannt"])
	check(hero.ability_state == "", "Fremder Besitzer oder fremde Fähigkeit angenommen")
	var target_point: Vector2 = game.cam.cam.unproject_position(target.aim_point())
	if target.is_building and game.ctrl.pick(target_point) != target:
		for side in [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
			target_point = game.cam.cam.unproject_position(target.aim_point() + side * target.half * 0.7)
			if game.ctrl.pick(target_point) == target:
				break
	click_position(target_point)
	if hero.ability_target != target or hero.ability_option != choice:
		var picked = game.ctrl.pick(target_point)
		check(false, "Zielklick für %s: erwartet %s, getroffen %s, Modus %s, Befehl %s" % [choice, target.def.id, picked.def.id if picked != null and not picked.is_depot else "-", game.ctrl.mode, hero.ability_option])
		return
	var hp_before: float = target.hp
	for i in 4:
		await physics_frame
	check(hero.ability_ready_t > game.time, "Zweite Fähigkeit nicht ausgelöst")
	match choice:
		"mark":
			check(target.marked_for(ally) and not target.marked_for(1), "Markierung gilt für das falsche Team")
			var near_pos: Vector3 = target.position + Vector3(4.0, 0, 0)
			var other_tank = game.spawn_unit("red_heavy", 1, near_pos)
			other_tank.weapon = null
			other_tank.set_physics_process(false)
			game.refresh_unit_index()
			var observer: Vector3 = near_pos + Vector3(8.0, 0, 0)
			check(game.find_target(ally, observer, 20.0, false, true) == target, "Verbündete ignorieren die Zielmarke bei der freien Zielwahl")
			var before: float = target.hp
			game.apply_damage(target, 100.0, "shell", ally)
			check(is_equal_approx(before - target.hp, 140.0), "Markierter Treffer des Verbündeten erreicht keine 140 TP")
			before = target.hp
			game.apply_damage(target, 100.0, "shell", 1)
			check(is_equal_approx(before - target.hp, 100.0), "Anderes Team erhält Markierungsbonus")
			var until: float = target.target_marks.get(0, 0.0)
			while game.time <= until:
				await physics_frame
			check(game.find_target(ally, observer, 20.0, false, true) == other_tank, "Verband bevorzugt die abgelaufene Marke")
			before = target.hp
			game.apply_damage(target, 100.0, "shell", ally)
			check(is_equal_approx(before - target.hp, 100.0), "Markierung endet nicht")
		"repair":
			check(is_equal_approx(target.hp - hp_before, 300.0), "Notreparatur des Verbündeten stellt keine 300 TP her")
		"divert":
			check(hero.ability_state == "channel", "Asha hat die Umleitung nicht begonnen")
			var until: float = hero.ability_t
			while game.time < until - 0.06:
				await physics_frame
			game.players[1].credits = 173.5
			var before: float = game.players[0].credits
			while game.time < until + 0.03:
				await physics_frame
			check(game.players[1].credits == 0.5 and game.players[0].credits == before + 173, "Umleitung bucht das vorhandene Guthaben nicht genau einmal um")
	check(hero.ability_ready_t > game.time, "Nach R sofort wieder einsatzbereit")
	key(KEY_D)
	check(game.ctrl.mode != "ability", "D umgeht die Wartezeit nach R")

func check_ai_choice(hero, target, ally: int, other: String, choice: String) -> void:
	var heroes = load("res://scripts/heroes.gd")
	game.refresh_unit_index()
	if choice == "mark":
		heroes.ai_use(hero)
		check(hero.ability_target == target and hero.ability_option == "", "Mira allein wartet auf Feuerunterstützung")
		game.issue(["stop", [game.nid(hero)]])
		for i in 2:
			var tank = game.spawn_unit("west_tank", ally, target.position + Vector3(8, 0, 2 + i * 4))
			tank.cd = tank.weapon.rof
		game.refresh_unit_index()
		target.hp = 140.0
		heroes.ai_use(hero)
		check(hero.ability_target == target and hero.ability_option == "", "Mira markiert ein bereits mit einem Schuss ausschaltbares Ziel")
		game.issue(["stop", [game.nid(hero)]])
		target.hp = target.max_hp
	elif choice == "repair":
		var hp: float = target.hp
		target.hp = target.max_hp
		heroes.ai_use(hero)
		check(hero.ability_state == "", "Funke verschwendet die Reparatur auf intakte Panzer")
		target.hp = hp
	heroes.ai_use(hero)
	check(hero.ability_target == target and hero.ability_option == choice and hero.ability_state == "approach", "KI wählt %s trotz geeignetem Ziel nicht" % choice)
	game.issue(["stop", [game.nid(hero)]])
	if choice == "mark":
		for tank in game.units:
			if tank.owner_id == ally and tank.def.id == "west_tank":
				tank.weapon = null
	if choice == "divert":
		var tank = game.spawn_unit(other + "_tank", 1, hero.position + Vector3(3, 0, 0))
		game.refresh_unit_index()
		heroes.ai_use(hero)
		check(hero.ability_target == tank and hero.ability_option == "", "Asha übersieht den wertvolleren Panzer neben dem Depot")
		game.issue(["stop", [game.nid(hero)]])
		tank.die(-1, null)
