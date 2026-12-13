extends SceneTree
## C1–C7 und R1–R3. Aufruf und Testbedingungen in docs/kampagnen-spieltest.md.
var game
var r
var builder
var west
var last_id := ""
var since := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--missionauto") or not args.has("--missionexit") or args.has("--missionplay"):
		push_error("--missionauto und --missionexit ohne --missionplay verwenden.")
		quit(2)
		return
	var scenario_seed := 41
	for arg in args:
		if arg.begins_with("--seed="):
			scenario_seed = int(arg.trim_prefix("--seed="))
	seed(scenario_seed)
	game = root.get_node("Game")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for frame in 120:
		if game.mission != null:
			break
		await process_frame
	r = game.mission
	if r == null or r.m.id not in ["c1", "c2", "c3", "c4", "c5", "c6", "c7", "r1", "r2", "r3"]:
		push_error("C1–C7 oder R1–R3 wählen.")
		quit(2)
		return
	west = load("res://scripts/mission_west_bot.gd").new(r)
	builder = load("res://scripts/mission_act_bot.gd").new()
	print("FELDTEST ", r.m.id, " Seed ", scenario_seed, " Mission ", r.mission_rng.seed)
	var next_order := 1.0
	var snapshot := 0.0
	var split_orders := false
	var probe = load("res://tools/campaign_order_probe.gd").new()
	while not r.finished:
		await process_frame
		var t: float = game.time - r.t0
		if not r.started or t < next_order:
			continue
		next_order = t + 3.0
		if not probe.check(r):
			quit(1)
			return
		if t > (1800.0 if r.m.id == "c7" else 900.0):
			push_error("Zeitlimit bei %s / %s" % [r.m.id, last_id])
			quit(1)
			return
		var pending: Array = r._objs.filter(func(o):
			var detour: bool = o.id in ["cavern", "backup"] and not args.has("--direct")
			return not r.done.has(o.id) and r._visible(o) and (detour or not o.get("optional", false)))
		if args.has("--mast-first") and pending.any(func(o): return o.id == "readout"):
			pending = pending.filter(func(o): return o.id == "readout")
		if split_orders and pending.any(func(o): return o.id == "roadblock"):
			pending = pending.filter(func(o): return o.id == "roadblock")
		if pending.is_empty():
			continue
		var goal: Dictionary = pending.front()
		if goal.id != last_id or t >= snapshot:
			_report(t, goal)
			snapshot = t + 45.0
		if goal.id != last_id:
			last_id = goal.id
			since = t
			if goal.has("select_party"):
				r._convoy_button.pressed.emit()
				if not r._convoy_button.is_visible_in_tree() or game.ctrl.selected_units() != r._objective_party(goal.c):
					push_error("Falsche Gruppenauswahl bei " + last_id)
					quit(1)
					return
				print("GRUPPE ", last_id, " ", game.ctrl.selected_units().size())
		if t - since > 360.0 and r.m.id not in ["c1", "r1"]:
			push_error("Zeitlimit bei %s / %s" % [r.m.id, goal.id])
			quit(1)
			return
		if args.has("--split") and goal.id in ["clinic", "readout"]:
			if not split_orders:
				var trucks: Array = r._alive("convoy")
				var squad := _ground()
				if trucks.size() < 4:
					push_error("Für die Aufteilung fehlen vier Lkw.")
					quit(1)
					return
				for delivery in pending:
					var village: bool = delivery.id == "clinic"
					var destination: Vector3 = r._objective_destination(delivery)
					_move(trucks.slice(2) if village else trucks.slice(0, 2), destination, false)
					_move(squad.slice(4) if village else squad.slice(0, 4), destination)
				split_orders = true
				print("FELDTEST Konvoi aufgeteilt")
				continue
			# Nach Verlusten kann der andere Teil der Kolonne aushelfen.
			if not r.done.has("roadblock") and t - since < 90.0:
				continue
		if not builder.tick(r, t):
			_play(goal, t - since)

func _report(t: float, goal: Dictionary) -> void:
	var status := {}
	for tag in r.tags:
		var group: Array = r._alive(tag)
		status[tag] = group.size()
		if group.size() == 1:
			var u = group.front()
			status[tag] = "%d%% %s" % [100 * u.hp / u.max_hp, u.position.round()]
	print("FELDTEST t=%d %s Truppen %d %s" % [t, goal.id, _ground().size(), status])
	if r.m.id in ["c1", "r1"]:
		var enemies: Array = game.units.filter(func(u): return u.alive and u.owner_id == 1 and u.def.role == "combat")
		var home: Vector3 = r._anchor("me")
		print("BASIS t=%d Gefechtskontakte %s" % [t, enemies.map(func(u): return int(game.flat_dist(home, u.position)))])

func _ground() -> Array:
	return r._mine(func(u): return u.def.role == "combat" and not u.flying and not u.naval)

func _move(units: Array, point: Vector3, fight := true) -> void:
	if not units.is_empty():
		game.ctrl._formation_move(units, point, fight)

func _attack(units: Array, tag: String) -> void:
	var targets: Array = r._alive(tag)
	if not units.is_empty() and not targets.is_empty():
		game.issue(["attack", game.nids(units), game.nid(targets.front())])

func _play(goal: Dictionary, elapsed: float) -> void:
	var dest: Vector3 = r._objective_destination(goal)
	var dome: Vector3 = r._pos(["mid", 6, 45])
	match r.m.id:
		"c1", "r1":
			var army: Array = builder.build_base(r)
			var home: Vector3 = r._anchor("me")
			var front: Vector3 = home.direction_to(r._anchor("en"))
			_move(army.filter(func(u): return u.order == "idle" and game.flat_dist(u.position, home + front * 19) > 12), home + front * 19)
		"c2", "c3", "c4", "c7":
			west.play(goal, elapsed)
		"c5":
			if goal.id == "fetch":
				_move(r._alive("escort"), dest)
			elif goal.id == "home":
				_move(r._alive("falke") + r._alive("pip"), dest, false)
				if not r._alive("falke").is_empty():
					_move(r._alive("escort"), r._alive("falke")[0].position)
			else:
				_move(r._alive("escort"), r._pos(["me", 0, 5]))
		"c6":
			_move(r._alive("army"), dest if goal.id == "advance" else dome)
			if goal.id == "bombers":
				_attack(r._alive("wing"), "bombers")
			elif goal.id == "mira" and elapsed >= 15.0:
				_move(r._alive("mira") + r._alive("brandt"), dest, false)
			elif goal.id == "disarm":
				_move(r._alive("mira"), dest, false)
			elif goal.id == "final":
				_move(r._alive("mira") + r._alive("brandt"), dome, false)
				_attack(r._alive("wing"), "guard")
		"r2":
			if goal.id == "clear":
				_move(r._alive("escort"), dest)
				return
			if dest != Vector3.INF:
				_move(r._alive("escort"), dest)
				if elapsed >= 6.0:
					_move(r._alive("nastja"), dest, false)
		"r3":
			if goal.id == "carry":
				var group: Array = r._objective_party(goal.c)
				_move(group, dest, false)
				var child: Array = r._alive("mischa")
				if not child.is_empty():
					_move(r._alive("army"), child.front().position)
			elif dest != Vector3.INF:
				_move(r._alive("army"), dest)
			match goal.id:
				"march":
					_move(r._alive("convoy"), dest, false)
				"tunnel":
					_move(r._alive("funke"), dest, false)
