extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/campaign_cine_smoke.gd -- --mission=s1 --missionauto --cine --speed=4

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var args: Dictionary = current_scene.args
	if args.get("mission", "") != "s1" or not args.has("cine") or not args.has("missionauto"):
		push_error("S1 mit --missionauto --cine starten.")
		quit(2)
		return
	while game.mission == null:
		await process_frame
	var runner = game.mission
	while runner._cine and runner._alive("s1_patrol").is_empty() and runner._cine_t < 90.0:
		await process_frame
	var patrol: Array = runner._alive("s1_patrol")
	if patrol.size() != 6:
		push_error("Die Westbund-Patrouille ist nicht aufgetreten.")
		quit(1)
		return
	game.update_fog()
	var pos: Vector3 = patrol[0].position
	var cell: Vector2i = game.world_to_cell(pos)
	if game.is_explored(pos) or game.fog_img.get_pixelv(cell).r < 0.9 or not patrol.all(func(u): return u.is_visible_in_tree()):
		push_error("Der Film muss seine Darsteller und ihr Gelände außerhalb der Spielersicht zeigen.")
		quit(1)
		return
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_SPACE
	root.push_input(skip, true)
	await process_frame
	if runner._cine or not runner.started or not runner._cine_actors.is_empty() or game.is_explored(pos) or game.fog_img.get_pixelv(cell).g > 0.1:
		push_error("Nach dem Überspringen müssen Spielersicht und Missionssteuerung zurückkehren.")
		quit(1)
		return
	print("KAMPAGNENFILM OK: sechs Darsteller sichtbar, Erkundung nach dem Überspringen korrekt.")
	quit()
