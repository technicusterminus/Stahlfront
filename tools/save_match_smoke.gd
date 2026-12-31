extends SceneTree
## Zwei getrennte Programmstarts pro Fall. Die Aufnahmen liegen im Importverzeichnis des Projekts.
## --fall=s1|s7|r4|c4|c5|c6|t1|gefecht|kueste|vierer|helden und beim zweiten Start zusätzlich --laden.

const SWING := 0.01   # rad, rund ein halbes Grad Seitenneigung der Panzerwanne

var game
var saves
var sample: String
var errors := 0
var compared := false
var expected: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	if not ok:
		errors += 1
		push_error("SPIELSTAND %s: %s" % [sample, description])

func _button(parent: Node, label: String) -> Button:
	for button in parent.find_children("*", "Button", true, false):
		if button.text.begins_with(label) and button.is_visible_in_tree():
			return button
	return null

func _run() -> void:
	seed(41)
	game = root.get_node("Game")
	saves = load("res://scripts/save_games.gd")
	sample = "s1"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fall="):
			sample = arg.trim_prefix("--fall=")
	if sample not in ["s1", "s7", "r4", "c4", "c5", "c6", "t1", "gefecht", "kueste", "vierer", "helden"]:
		quit(2)
		return
	saves.directory = "res://.godot/spielstandtest/" + sample
	if sample == "vierer":
		Engine.time_scale = 4.0
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	if OS.get_cmdline_user_args().has("--laden"):
		await _load_game()
	else:
		await _save_game()
	quit(1 if errors else 0)

func _tank_hull():
	return game.units.filter(func(u): return u.def.id == "west_tank").front().model.hull_motion

func _saved_swing(state: Dictionary) -> float:
	var tank: Dictionary = state.objects.filter(func(o): return o.type == "west_tank").front()
	return absf(tank.get("hull_motion", {}).get("motion", Vector3.ZERO).z)

func _save_game() -> void:
	if sample in ["gefecht", "kueste", "vierer", "helden"]:
		game.hud._cfg.map = load("res://scripts/maps.gd").preset(41 if sample == "kueste" else 30)
		game.hud._cfg.ai_seed = 41
		game.hud._cfg.coastal_control = sample == "kueste"
		if sample == "vierer":
			game.hud._cfg.enemies = 3
		game.hud._start(false)
	else:
		if sample in ["c5", "s7"]:
			current_scene.args["missionauto"] = true
			current_scene.args["route"] = "mobile"
		game.hud.start_mission(sample)
	for i in 240:
		await process_frame
		if game.running:
			break
	if game.mission != null:
		var runner = game.mission
		if sample == "s7":
			# Isolierter Speicherfall mitten im zweiten Gespräch.
			for o in runner._objs:
				runner.done[o.id] = true
				if o.id == "contact":
					break
			var meeting: Dictionary = runner._metro.sites.back()
			runner._alive("army").front().place_at(meeting.node.position)
			runner.flags[meeting.goal.c.key] = game.time - 7.0
			runner._atmosphere.tick()
			runner.flags.grid_time = game.time - 7.0
			runner._refresh_objectives()
			_check(meeting.node.visible and runner._cond(meeting.post), "Gespräch am Brunnen fehlt")
		elif sample == "c5":
			current_scene.match_config.veterans = [{"id": "west_inf", "rank": 2, "xp": 720.0}]
			runner.Missions.Veterans.deploy(runner)
			var bot = load("res://scripts/mission_act_bot.gd").new()
			while game.time < 240.0 and not runner.finished and runner.flags.get("factory_output", 0) < 2:
				await physics_frame
				bot.tick(runner, game.time)
			_check(runner.done.has("base_supply") and runner.flags.get("factory_output", 0) >= 2, "Basis oder Fahrzeugproduktion fehlt")
		else:
			_check(not saves.available(), "Speichern vor dem Einsatz möglich")
			runner._start_mission()
			if runner._cine:
				runner._end_cine()
		if sample in ["s1", "r4"]:
			var objective: Dictionary = runner._objs[0]
			var party: Array = runner._objective_party(objective.c)
			var goal: Vector3 = runner._objective_destination(objective)
			for u in party:
				game.issue(["move", [game.nid(u)], [goal], false])
			for i in 4200:
				await physics_frame
				if runner.done.has(objective.id):
					break
			_check(runner.done.has(objective.id), "Erster Handlungsauftrag vor dem Speichern noch offen")
			if sample == "r4":
				for i in 2300:
					await physics_frame
					if runner.flags.has("call_start") and game.time - runner.flags.call_start > 4.0:
						break
				_check(runner._incident.visible and not runner.flags.has("call_choice"), "Offener Funkruf vor dem Speichern fehlt")
	if sample == "gefecht":
		game.set_rain(0.85)
		var hq = game.buildings[0]
		var dz = game.units[0]
		game.issue(["train", game.nid(hq), dz.def.id])
		var depot = game.nearest_supply_depot(hq.position)
		var site = game.suggest_supply_site("west_supply", 0, depot)
		game.issue(["place", "west_supply", site, [game.nid(dz)]])
		game.issue(["unlock", "paradrop"])
		game.issue(["power", "paradrop", dz.position])
		_check(not hq.queue.is_empty() and dz.build_target != null and not game.lockstep._jobs.is_empty(), "Bau, Produktion oder geplanter Abwurf fehlt")
		game.ctrl.set_selection([dz])
		game.ctrl.groups[2] = [dz]
		current_scene.get_node("SkirmishEvents")._spawn_event()
		var falke = game.spawn_unit("west_tank", 0, dz.position + Vector3(8, 0, 0))
		falke.model.field_drive.collect(22.0, 110.0, 1.0, false, 2.0, "")
		falke.shield = 0.0
		falke.take_damage(0.54*falke.max_hp,1,null)
	if sample == "kueste":
		_check(game.coastal_control != null, "Küstenkontrolle fehlt")
	if sample == "helden":
		current_scene.get_node("AI_1").process_mode = Node.PROCESS_MODE_DISABLED
		var base: Vector2i = game.world_to_cell(game.players[0].start)
		var depot = game.spawn_building("red_supply", 1, base + Vector2i(9, 5), true)
		var asha = game.spawn_unit("shadow_hero", 0, depot.position + Vector3(depot.radius + 1, 0, 0))
		var mira = game.spawn_unit("west_hero", 0, asha.position + Vector3(3, 0, 0))
		var tank = game.spawn_unit("red_tank", 1, asha.position + Vector3(6, 0, 0))
		game.issue(["ability", game.nid(mira), game.nid(tank), "mark"])
		game.issue(["ability", game.nid(asha), game.nid(depot), "divert"])
		for i in 45:
			await physics_frame
		_check(tank.marked_for(0) and asha.ability_state == "channel", "Kein laufender Heldenbefehl zum Speichern")
	if sample == "c4":
		game.set_rain(0.0)
		_check(game.terrain.road_cells.find(1) >= 0, "Fahrbahn der Südbrücke fehlt")
	if sample == "vierer":
		while game.time < 300.0 and not game.game_over:
			await physics_frame
		if game.game_over:
			_check(false, "Partie vor der fünften Minute beendet")
			return
		_check(game.players.size() == 4 and game.buildings.size() > 4 and game.units.size() > 10, "KI-Aufbau nach fünf Minuten fehlt")
	for i in 12:
		# Der Stoß klingt in Bruchteilen einer Sekunde aus. Zwei Takte vor dem Speichern
		# schwingt die Wanne bei --speed=1 bis 8 deutlich.
		if sample == "gefecht" and i == 10:
			_tank_hull().kick(PI/2.0,0.0)
		await physics_frame
	if sample == "c4":
		var squad: Array = game.units.filter(func(u): return u.owner_id == 0 and u.weapon != null).slice(0, 2)
		game.ctrl.set_selection(squad)
		game.ctrl.toggle_formation()
		var target = game.buildings.filter(func(b): return b.owner_id == 1).front()
		var weapon: Dictionary = root.get_node("Defs").units.west_tank.weapon
		var shot = load("res://scripts/projectile.gd").new()
		game.fx_root.add_child(shot)
		shot.launch(squad[0], 0, weapon, squad[0].position, target, target.position, 19.0)
		_check(game.ctrl.formation_locked(squad), "Keine gemeinsame Aufstellung")
		# Isolierter Speicherfall direkt nach der Entscheidung am Nordufer.
		if OS.get_cmdline_user_args().has("--funk"):
			var r = game.mission
			r.done.cross = true
			r.flags.north = game.time
			r._incident.tick()
			r._incident.answers[1].pressed.emit()
			_check(r.flags.get("call_choice") == 1, "Peilung vor dem Speichern fehlt")
		elif OS.get_cmdline_user_args().has("--altstand"):
			current_scene.match_config.erase("field_call")
	game.hud.toggle_pause()
	_check(paused and game.hud.save_button.visible, "Speichern im Pausemenü fehlt")
	game.hud.save_button.pressed.emit()
	var entries: Array = saves.list_files()
	if entries.is_empty() or game.hud.save_button.text != "Gespeichert":
		_check(false, "Keine neue Datei")
		return
	var data: Dictionary = saves.read_state(entries[0].path)
	if data.is_empty():
		_check(false, "Datei konnte nicht eingelesen werden")
		return
	_check(data.tick == game.lockstep.tick and is_equal_approx(data.game.time, game.time), "Spieluhr falsch")
	if sample == "gefecht":
		_check(_saved_swing(data) > SWING, "Wanne schwingt beim Speichern nicht")
	print("SPEICHERN %s Takt %d · %d Objekte · %s" % [sample, data.tick, data.objects.size(), "OK" if errors == 0 else "FEHLER"])

func _load_game() -> void:
	var entries: Array = saves.list_files()
	if entries.is_empty():
		_check(false, "Kein Spielstand im Hauptmenü")
		return
	var saved: Dictionary = saves.read_state(entries[0].path)
	var open = _button(game.hud.menu_layer, "Spielstand laden")
	if open == null or saved.is_empty():
		_check(false, "Hauptmenü oder Spielstand fehlt")
		return
	open.pressed.emit()
	var choice = _button(game.hud.root.get_node("Spielstaende"), entries[0].title)
	if choice == null:
		_check(false, "Eintrag im Lademenü fehlt")
		return
	expected = saved
	game.message.connect(func(msg, _col):
		if msg == "Spielstand geladen.":
			_compare(expected))
	choice.pressed.emit()
	await scene_changed
	if not compared:
		_check(false, "Spielstand nicht wiederhergestellt")
		return
	if sample == "r4":
		var r = game.mission
		_check(r._incident.visible and game.time - r.flags.call_start >= 4.0 and r._incident.answers[1].visible, "Offener Funkruf nach dem Laden fehlt")
		var truck = r._alive("convoy").front()
		var speed: float = truck.def.speed
		r._incident.answers[1].pressed.emit()
		r._incident.answers[1].pressed.emit()
		_check(is_equal_approx(truck.def.speed, speed * 1.5), "Umrüstung nach dem Laden fehlt oder doppelt")
	if sample == "c5":
		_check(game.mission.m.get("order") == "mobile" and game.mission.flags.get("factory_output", 0) >= 2, "Auftrag oder Produktionsstand verloren")
		var vets: Array = game.mission._alive("veterans")
		_check(vets.size() == 1 and vets[0].rank == 2 and vets[0].xp == 720.0, "Veteran fehlt oder wurde beim Laden dupliziert")
		_check(game.mission._objs.any(func(o): return o.id == "base_factory") and game.mission.done.has("base_supply"), "Falsche Ziele nach dem Laden")
	if sample == "s7":
		var r = game.mission
		var city = r._atmosphere.city
		_check(city.phase == 0 and city.scene.kind == "mist" and game.time - city.scene.start >= 7.0, "Nebel nach dem Laden neu gestartet")
		var meeting: Dictionary = r._metro.sites.back()
		_check(r.done.has("contact") and not r._metro.sites.front().node.visible and meeting.ring.visible, "Falscher Treffpunkt nach dem Laden")
		_check(r._cond(meeting.post) and game.time - r.flags.get(meeting.goal.c.key, game.time) >= 7.0, "Gesprächsfortschritt verloren")
		for i in 1000:
			await physics_frame
			if r.done.has("final_station"):
				break
		_check(r.done.has("final_station") and not meeting.node.visible, "Gespräch nach dem Laden nicht abgeschlossen")
		_check(city.phase == 1 and city.scene.kind == "route", "Lichtweg nach dem Gespräch fehlt")
	if sample in ["c6", "r4", "s1"]:
		var tag: String = {"c6": "mira", "r4": "funke", "s1": "asha"}[sample]
		var character = game.mission.tags[tag][0]
		var model_id: String = load("res://scripts/heroes.gd").CAST[tag]
		_check(character.body.get_child(0).scene_file_path == "res://models/units/%s.glb" % model_id, "Modell der Kampagnenfigur fehlt")
		game.ctrl.focus_character()
		_check(game.ctrl.selection.has(character) and not character.def.hero, "Kampagnenrolle oder Figurenwahl verloren")
	if sample == "c4":
		_check(game.ctrl.formation_locked(game.ctrl.selected_units()), "Formation nach dem Laden getrennt")
		if OS.get_cmdline_user_args().has("--funk"):
			var r = game.mission
			_check(r.flags.get("call_choice") == 1 and r._objs.any(func(o): return o.id == "bearing" and o.c.s == 16), "Peildauer nach dem Laden falsch")
		elif OS.get_cmdline_user_args().has("--altstand"):
			_check(game.mission._incident == null, "Neue Funkentscheidung in altem Spielstand")
		var airborne: Array = game.fx_root.get_children().filter(func(o): return o.get_script() == load("res://scripts/projectile.gd"))
		_check(not airborne.is_empty() and airborne[0].src != null and airborne[0].target != null, "Geschoss hat Werfer oder Ziel verloren")
	var before: float = game.time
	var own: Array = game.units.filter(func(u): return u.owner_id == 0)
	if sample == "c4":
		var road: int = game.terrain.road_cells.find(1)
		_check(road >= 0 and is_equal_approx(game.astar.get_point_weight_scale(Vector2i(road % game.GRID, road / game.GRID)), 1.0), "Straßengewicht nach Regenende falsch")
	if sample == "helden":
		var asha = game.units.filter(func(u): return u.def.id == "shadow_hero").front()
		var tank = game.units.filter(func(u): return u.def.id == "red_tank").front()
		var allied_money: float = game.players[0].credits
		var enemy_money: float = game.players[1].credits
		var cancel := OS.get_cmdline_user_args().has("--abbrechen")
		_check(asha.ability_state == "channel" and asha.ability_option == "divert" and asha.ability_target.def.role == "supply" and tank.marked_for(0), "Aktiver Befehl, Depot oder Zielmarke nach dem Laden verloren")
		if cancel:
			game.issue(["stop", [game.nid(asha)]])
		while game.time < asha.ability_t + 1.0:
			await physics_frame
		var amount := 0.0 if cancel else 500.0
		_check(game.players[0].credits == allied_money + amount and game.players[1].credits == enemy_money - amount, "Falsche Buchung nach dem Laden")
	elif sample == "gefecht":
		_check(is_equal_approx(game.rain_target, 0.85), "Wetterwechsel beim Laden verloren")
		_check(game.units.any(func(u): return u.def.id == "west_tank" and u.model.field_drive.residue.y > 0.8), "Belag am Panzer beim Laden verloren")
		var hull = _tank_hull()
		_check(_saved_swing(saved) > SWING, "Datei enthält kein Wanken")
		_check(absf(hull.motion.z) > SWING and absf(hull.transform.basis.y.x) > SWING, "Wanken beim Laden verloren")
		var tank = game.units.filter(func(u): return u.def.id=="west_tank").front()
		var damage = tank.armor_impacts
		_check(damage!=null and damage.broken and damage.marks.has(damage.TURRET)
			and tank.model.sight.mesh!=tank.model.intact_sight, "Treffermarken oder zerstörte Optik beim Laden verloren")
		var site = game.buildings.filter(func(b): return b.def.role == "supply" and b.owner_id == 0).front()
		for i in 3600:
			await physics_frame
			if site.complete and game.buildings[0].queue.is_empty() and game.time > before + 3.0:
				break
		_check(game.units.filter(func(u): return u.owner_id == 0 and u.def.id == "west_inf").size() == 6, "Abwurf von sechs Fallschirmjägern blieb aus")
		_check(site.complete and game.buildings[0].queue.is_empty(), "Bau und Ausbildung wurden nicht abgeschlossen")
	elif sample == "s1":
		var runner = game.mission
		var second: Dictionary = runner._objs[1]
		for u in runner._objective_party(second.c):
			game.issue(["move", [game.nid(u)], [runner._objective_destination(second)], false])
		for i in 4800:
			await physics_frame
			if runner.done.has(second.id):
				break
		_check(runner.done.has(second.id), "Zweite Feuerstelle nach dem Laden nicht erreicht")
	else:
		for i in 10:
			await physics_frame
	var unit = own[0]
	game.issue(["move", [game.nid(unit)], [unit.position + Vector3(6, 0, 6)], false])
	_check(unit.order == "move", "Marschbefehl nach dem Laden fehlgeschlagen")
	_check(game.time > before and game.running, "Nach dem Laden steht die Simulation")
	if sample == "gefecht":
		await _reload_from_pause(entries[0].path)
	print("LADEN %s Takt %d · Befehle und Spieluhr %s" % [sample, saved.tick, "OK" if errors == 0 else "FEHLER"])

func _reload_from_pause(original: String) -> void:
	var hud = game.hud
	hud.toggle_pause()
	hud.save_button.pressed.emit()
	var latest: Dictionary = saves.list_files()[0]
	_check(latest.path != original and not saves.read_state(original).is_empty(), "Der vorige Stand wurde überschrieben")
	var bytes := FileAccess.get_file_as_bytes(latest.path)
	bytes[-1] ^= 1
	var broken: String = saves.directory.path_join("unterbrochener-test.tmp")
	var file := FileAccess.open(broken, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	hud.load_button.pressed.emit()
	var menu = hud.root.get_node("Spielstaende")
	var status = menu.find_children("*", "Label", true, false).back()
	saves._load_entry(broken, hud, status)
	_check(paused and game.pending_save.is_empty() and status.text.contains("beschädigt"), "Beschädigte Datei hat das laufende Gefecht verdrängt")
	DirAccess.remove_absolute(broken)
	expected = saves.read_state(latest.path)
	compared = false
	var entry = _button(menu, latest.title)
	if entry == null:
		_check(false, "Spielstand im Pausemenü fehlt")
		return
	entry.pressed.emit()
	await scene_changed
	_check(compared and not paused, "Gefecht aus dem Pausemenü nicht fortgesetzt")

func _compare(saved: Dictionary) -> void:
	compared = true
	var now: Dictionary = load("res://scripts/match_state.gd").capture(current_scene)
	for k in ["people", "next_id", "rng", "tick", "jobs", "seq", "depots", "formations", "shots", "ai", "groups", "selection", "fog", "visible", "camera", "ground", "review", "day", "game", "objects", "mission", "outposts", "events", "coast", "houses"]:
		_check(now.get(k) == saved.get(k), "Abweichung bei " + k)
