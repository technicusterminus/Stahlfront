extends SceneTree
## godot --headless --script res://tools/campaign_ai_smoke.gd -- --mission=r5 --missionauto

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	if not current_scene.args.has("mission") or not current_scene.args.has("missionauto"):
		push_error("Mit --mission=r5 --missionauto starten.")
		quit(2)
		return
	var game = root.get_node("Game")
	while game.mission == null or not game.mission.started:
		await physics_frame
	var runner = game.mission
	var ai := current_scene.get_node_or_null("AI_1")
	var initial: bool = runner.m.get("ai", "off") != "off"
	if ai == null or ai.can_process() != initial:
		push_error("Der Startzustand der Gegner-KI passt nicht zur Mission.")
		quit(1)
		return
	for enabled in [not initial, initial]:
		runner._do({"do": "ai", "on": enabled})
		if ai.can_process() != enabled:
			push_error("Der Missionsauslöser konnte die Gegner-KI nicht umschalten.")
			quit(1)
			return
	print("MISSIONS-KI OK ", runner.m.id)
	quit()
