extends SceneTree
## Isoliertes APPDATA für beide Aufrufe setzen. Zuerst --write-bonus, danach ohne Argument prüfen.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var isolated := OS.get_environment("STAHLFRONT_TEST_APPDATA").replace("\\", "/")
	if isolated.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(isolated + "/"):
		push_error("Kampagnenfortschritt nur im isolierten Testprofil prüfen.")
		quit(2)
		return
	var missions = load("res://scripts/missions.gd")
	if "--write-bonus" in OS.get_cmdline_user_args():
		var legacy := FileAccess.open("user://campaign.json", FileAccess.WRITE)
		legacy.store_string('{"done":["s1"]}')
		legacy.close()
		if not missions.is_done("s1") or not missions.bonus_list("s1").is_empty():
			quit(1)
			return
		missions.mark_done("s2", ["convoy_all_home"])
		missions.mark_done("s2")
		quit(0)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var row: Control = load("res://scripts/campaign_menu.gd")._row(game.hud, game.hud.menu_layer, "s2")
	var button: Button = row.get_child(0)
	var valid: bool = missions.is_done("s1") and missions.is_done("s2") and missions.unlocked("s3")
	valid = valid and missions.bonus_list("s2") == ["convoy_all_home"]
	valid = valid and button.text.ends_with(" · Bonus") and button.tooltip_text.contains("Alle drei Familienwagen gerettet")
	print("KAMPAGNENFORTSCHRITT Altstand, Bonus nach Neustart und Kapitelauswahl: ", valid)
	row.free()
	if valid and "--orders" in OS.get_cmdline_user_args():
		var hud = game.hud
		var layer: Control = hud._dim_layer()
		hud.CampaignMenu._launch(hud, layer, "s3")
		await process_frame
		var choice := layer.find_child("hold", true, false) as Button
		if choice == null:
			push_error("Nachholentscheidung für den Altstand fehlt.")
			quit(1)
			return
		choice.button_pressed = true
		choice.pressed.emit()
		valid = missions.order_for("s3") == "hold"
		var start: Button
		for button_ in layer.find_children("*", "Button", true, false):
			if button_.text == "Einsatzbesprechung":
				start = button_
		if start == null or start.disabled:
			push_error("Einsatz bleibt gesperrt.")
			quit(1)
			return
		start.pressed.emit()
		for frame in 180:
			await process_frame
			if game.mission != null and game.mission._briefing != null:
				break
		valid = valid and game.mission != null and game.mission.m.get("order") == "hold" and game.mission._briefing != null
		if valid:
			var labels: Array = game.mission._briefing.find_children("*", "Label", true, false)
			valid = labels.any(func(l): return l.text.contains("2 × Stinger-Stellung") and l.text.contains("Umschlagplatz"))
		print("FELDZUG Altstand bis zur Einsatzbesprechung: ", valid)
	quit(0 if valid else 1)
