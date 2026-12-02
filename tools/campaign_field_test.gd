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
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for frame in 120:
		if game.mission != null:
			break
		await process_frame
	var runner = game.mission
	if runner == null or not runner.m.has("auto") or not runner._objs[0].get("act", false):
		push_error("Ein erweitertes Kapitel wählen (r4–r7 oder s1–s7).")
		quit(2)
		return
	var builder = load("res://scripts/mission_act_bot.gd").new()
	var last_id := ""
	var ordered_at := 0.0
	var next_order := 0.0
	while not runner.finished:
		await process_frame
		var t: float = game.time - runner.t0
		if not runner.started or t < next_order:
			continue
		next_order = t + 2.0
		if t > 1800.0:
			push_error("Zeitlimit bei %s, offene Ziele %s" % [runner.m.id, runner._objs.filter(func(o): return not runner.done.has(o.id)).map(func(o): return o.id)])
			quit(1)
			return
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
			game.issue(["attack", game.nids(troops), game.nid(targets[0])])
		return
	if not goal.has("mark"):
		return
	var destination: Vector3 = runner._pos(goal.mark)
	if not troops.is_empty():
		game.ctrl._formation_move(troops, destination, true)
	if elapsed >= 8.0:
		var moving: Array = heroes
		if runner.m.id == "r7":
			moving = runner._alive("ilja" if goal.id == "done" else "funke")
		for u in moving:
			game.issue(["move", [game.nid(u)], [destination], false])
