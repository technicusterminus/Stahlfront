extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/campaign_field_test.gd -- --mission=r5 --missionauto --missionexit --speed=4
## Spielt die elf erweiterten Kapitel mit regulären Befehlen, Schaden, Baukosten und Laufwegen.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	if not args.has("--missionexit") or not args.has("--missionauto") or args.has("--missionplay"):
		push_error("Der Feldtest braucht --missionauto und --missionexit ohne --missionplay.")
		quit(2)
		return
	var scenario_seed := 41
	for arg in args:
		if arg.begins_with("--seed="):
			scenario_seed = int(arg.trim_prefix("--seed="))
	seed(scenario_seed)
	print("FELDTEST Seed ", scenario_seed)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for frame in 120:
		if game.mission != null:
			break
		await process_frame
	var runner = game.mission
	if runner == null or not runner.m.has("auto") or not runner._objs.any(func(o): return o.get("act", false)):
		push_error("Ein erweitertes Kapitel wählen (r4–r7 oder s1–s7).")
		quit(2)
		return
	var lost_wagons := 0
	for arg in args:
		if arg.begins_with("--lost-wagons="):
			lost_wagons = int(arg.trim_prefix("--lost-wagons="))
	if lost_wagons != 0 and (runner.m.id != "s2" or lost_wagons not in [1, 2]):
		push_error("--lost-wagons akzeptiert in S2 den Wert 1 oder 2.")
		quit(2)
		return
	var first: Dictionary = runner._objs[0]
	if first.get("act", false) or not first.has("mark"):
		push_error("Das Kapitel beginnt ohne spielbaren Handlungsauftrag.")
		quit(1)
		return
	print("ERSTER AUFTRAG %s: %s – %s" % [runner.m.id, first.id, first.text])
	for o in runner._objs:
		if not o.get("act", false) or o.c.t != "bld_dead" or o.id == "a1_camp_order" or o.id.begins_with("a1_camp_final"):
			continue
		var destination: Vector3 = runner._objective_destination(o)
		if not runner.bld_tags.get(o.c.tag, []).any(func(b): return b.alive and b.position.is_equal_approx(destination)):
			push_error("Kein angreifbares Gebäude am markierten Vorposten: %s" % o.c.tag)
			quit(1)
			return
	var builder = load("res://scripts/mission_act_bot.gd").new()
	var last_id := ""
	var convoy_checked := false
	var ordered_at := 0.0
	var next_order := 0.0
	var next_snapshot := 90.0
	var repair_interruption := 0.0
	var move_jago_offsite: bool = args.has("--interrupt-repair") and runner.m.id == "s4"
	var raid_seen := false
	var probe = load("res://tools/campaign_order_probe.gd").new()
	while not runner.finished:
		await process_frame
		var t: float = game.time - runner.t0
		# Den ersten Frame nach dem Eintreffen beobachten. Bis zum nächsten
		# Marschbefehl kann Jago den Radius schon wieder verlassen haben.
		if runner.m.id == "s4" and not raid_seen and runner.tag_total.get("workshop_raid", 0) > 0:
			if not runner.flags.has("s4_generator_repair") or runner.done.has("repair"):
				push_error("Der Werkstattangriff muss während der Reparatur beginnen.")
				quit(1)
				return
			print("FELDTEST Werkstattangriff während der Reparatur, t=", int(t))
			raid_seen = true
		if not runner.started or t < next_order:
			continue
		next_order = t + 2.0
		if not probe.check(runner):
			quit(1)
			return
		if move_jago_offsite and not runner.done.has("repair"):
			if repair_interruption == 0.0 and runner.flags.has("s4_generator_repair"):
				var jago = runner._alive("jago").front()
				jago.cmd_stop()
				jago.place_at(runner._pos(["me", 0, 18]))
				repair_interruption = t
			elif repair_interruption > 0.0 and t - repair_interruption >= 6.0:
				if runner.flags.has("s4_generator_repair"):
					push_error("Die Reparaturzeit wurde beim Verlassen der Werkstatt nicht zurückgesetzt.")
					quit(1)
					return
				print("FELDTEST Reparatur nach Verlassen zurückgesetzt, t=", int(t))
				move_jago_offsite = false
			if repair_interruption > 0.0 and move_jago_offsite:
				continue
		if t >= next_snapshot:
			next_snapshot += 90.0
			var pending: Array = runner._objs.filter(func(o): return not runner.done.has(o.id) and not o.get("optional", false))
			if not pending.is_empty():
				var objective: Dictionary = pending.front()
				var destination: Vector3 = runner._objective_destination(objective)
				var party: Array = runner._objective_party(objective.c)
				var distances := []
				for unit in party:
					distances.append(int(game.flat_dist(unit.position, destination)))
				print("FELDTEST %s t=%d Ziel %s · Zielabstand %s" % [runner.m.id, int(t), objective.id, distances])
				if runner.m.has("metro_scene") and objective.id in ["contact", "final_station"]:
					print("METRO ", runner._objective_progress(objective))
		if t > 1800.0:
			push_error("Zeitlimit bei %s, offene Ziele %s" % [runner.m.id, runner._objs.filter(func(o): return not runner.done.has(o.id)).map(func(o): return o.id)])
			quit(1)
			return
		if not convoy_checked and runner._convoy_button != null and runner._convoy_button.is_visible_in_tree():
			runner._convoy_button.pressed.emit()
			if game.ctrl.selected_units() != runner._alive("transport"):
				push_error("Die Auswahl der Transportkolonne ist unvollständig.")
				quit(1)
				return
			convoy_checked = true
			print("KOLONNE AUSGEWÄHLT ", runner.m.id, " t=", int(t))
			if lost_wagons > 0:
				var wagons: Array = runner._alive("transport")
				var positions := wagons.map(func(wagon): return wagon.position)
				print("FELDTEST Wagenpositionen: ", positions)
				if positions.size() != 3 or positions[0].distance_to(positions[1]) < 10.0 or positions[0].distance_to(positions[2]) < 10.0 or positions[1].distance_to(positions[2]) < 10.0:
					push_error("Drei räumlich getrennte Familienwagen erwartet.")
					quit(1)
					return
				for wagon in wagons.slice(0, lost_wagons):
					wagon.take_damage(10000.0, 1, null)
				print("FELDTEST Wagen gezielt verloren: ", lost_wagons)
		if builder.tick(runner, t):
			continue
		for goal in runner._objs:
			if runner.done.has(goal.id) or goal.get("optional", false):
				continue
			if goal.id != last_id:
				last_id = goal.id
				ordered_at = t
			_escort(game, runner, goal, t - ordered_at)
			break

func _escort(game, runner, goal: Dictionary, elapsed: float) -> void:
	var cfg: Dictionary = runner.m.auto
	var troops: Array = runner._auto_army(cfg)
	var heroes: Array = []
	for tag in cfg.heroes:
		heroes.append_array(runner._alive(tag))
	troops = troops.filter(func(u): return not heroes.has(u))
	if goal.has("mark_tag") or (goal.c.t == "not" and goal.c.c.t == "tag_alive"):
		var tag := String(goal.mark_tag if goal.has("mark_tag") else goal.c.c.tag)
		var targets: Array = runner._alive(tag)
		if not targets.is_empty():
			var fresh_order := troops.filter(func(u): return u.order != "attack" or u.target != targets[0])
			if not fresh_order.is_empty():
				game.issue(["attack", game.nids(fresh_order), game.nid(targets[0])])
		return
	if not goal.has("mark"):
		return
	var destination: Vector3 = runner._pos(goal.mark)
	if not troops.is_empty():
		game.ctrl._formation_move(troops, destination, true)
	if elapsed >= 8.0:
		var party: Dictionary = goal.c.presence if goal.c.t == "station_time" else goal.c
		for u in runner._objective_party(party):
			game.issue(["move", [game.nid(u)], [destination], false])
