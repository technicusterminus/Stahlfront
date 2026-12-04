extends SceneTree
## Isoliertes APPDATA setzen. Mit --autostart --map=41 --faction=west --opponent=red --record-solo starten.
## --long zeichnet bis 4:30 auf und prüft, dass das reguläre erste Gefechtsereignis auftritt.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not OS.get_user_data_dir().contains("stahlfront-solo-record-test"):
		push_error("Für den Aufnahmetest ein isoliertes APPDATA setzen.")
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running or game.lockstep._rec.is_empty():
		push_error("Ein freies Einzelspielergefecht mit Aufnahme erwartet.")
		quit(2)
		return
	var long_run := "--long" in OS.get_cmdline_user_args()
	var end_tick := 16200 if long_run else 1920
	if long_run:
		# Beschleunigte Ausführung bei unveränderter Dauer eines Simulationstakts.
		game.lockstep.set_replay_speed(8)
	var builder = game.units.filter(func(u): return u.owner_id == 0 and u.def.role == "dozer").front()
	var depot = game.nearest_supply_depot(game.players[0].start)
	var site = game.suggest_supply_site("west_supply", 0, depot)
	if site == null:
		push_error("Kein Bauplatz für das Nachschubzentrum gefunden.")
		quit(1)
		return
	while game.lockstep.tick < 60:
		await physics_frame
	game.issue(["place", "west_supply", site, game.nids([builder])])
	while game.lockstep.tick < end_tick:
		await physics_frame
	if game.game_over or not game.buildings.any(func(b): return b.owner_id == 0 and b.complete and b.def.role == "supply"):
		push_error("Das aufgenommene Nachschubzentrum wurde nicht fertig.")
		quit(1)
		return
	var ai_built: bool = game.buildings.any(func(b): return b.owner_id == 1 and b.complete and b.def.role == "supply")
	var events := current_scene.get_node_or_null("SkirmishEvents")
	if long_run and (events == null or events._last_kind.is_empty()):
		push_error("Das reguläre Gefechtsereignis fehlt in der Aufnahme.")
		quit(1)
		return
	var recording: Dictionary = game.lockstep._rec
	game.lockstep.leave()
	if not ai_built or recording.cmds.size() != 1 or not recording.sums.has(1800) or not FileAccess.file_exists(recording.get("path", "")):
		push_error("Die Aufnahme muss Spielerbefehl, KI-Aufbau und Prüfsummen enthalten.")
		quit(1)
		return
	print("EINZELAUFNAHME Befehl und KI-Aufbau, Takte=", recording.ticks)
	quit()
