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
	print("HELDENTEST %s · Kaserne, Modell, Animationen, F2, Porträt, Fähigkeit: %s" % [faction, "OK" if errors == 0 else "FEHLER"])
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
