extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/music_cues_smoke.gd -- --autostart --faction=red

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var music = root.get_node("Music")
	var sound = root.get_node("Audio")
	if not _check(game.running, "Mit --autostart starten."):
		return
	await create_timer(3.0).timeout
	var faction: String = game.faction_of(game.human)
	if not _check(music.track == faction + "_build", "Falsches Aufbaustück."):
		return
	# Testaufbau fern beider Basen, damit vor dem Umschalten kein Treffer erklingt.
	var building = game.spawn_building(faction + "_super", game.human, game.world_to_cell(Vector3.ZERO), true)
	var target := Vector3(45, 0, 15)
	game.powers.fire_super(building, target)
	if not _check(music._last_fight < 0, "Nicht bereite Superwaffe löst Alarm aus."):
		return
	building.super_ready = true
	game.powers.fire_super(building, target)
	await process_frame
	await process_frame
	if not _check(music.track == faction + "_combat", "Die Abschusswarnung erreicht die Musik nicht."):
		return
	var data: Dictionary = load("res://scripts/missions.gd").by_id("r5")
	var duration := 0.0
	for event in data.intro:
		if event.get("do") == "radio":
			duration = sound.line(event.text)
			if duration > 1.0:
				break
	if not _check(duration > 1.0, "Keine vertonte Funkzeile gefunden."):
		return
	await create_timer(0.4).timeout
	if not _check(is_equal_approx(music._radio_gain_db, music.RADIO_DUCK_DB), "Musik lässt der Funkstimme keinen Platz."):
		return
	sound.stop_line()
	await create_timer(1.0).timeout
	if not _check(is_zero_approx(music._radio_gain_db), "Die Musik bleibt nach dem Funk gedämpft."):
		return
	print("MUSIK-CUES OK ", faction, " · Abschuss, Funkabsenkung, Rückkehr")
	quit()
