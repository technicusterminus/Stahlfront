extends SceneTree
## Die C++-Glättung muss Punkt für Punkt dieselben Wege liefern wie GDScript (Land, schwer, See).
## godot --headless --audio-driver Dummy --script res://tools/path_smooth_check.gd -- --autostart --map=41 --noevents --seed=41

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	while not game.running:
		await process_frame
	game.running = false
	var native: Callable = game.native_smooth
	if not native.is_valid():
		print("GLAETTUNG FEHLER C++-Erweiterung fehlt (native/build.cmd)")
		quit(1)
		return
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var errors := 0
	var half: float = game.HALF
	var blocks := 0
	# Zweiter Durchgang mit zusätzlichen Sperren, damit auch geänderte Raster geprüft werden.
	for phase in 2:
		if phase == 1:
			for i in 400:
				var c := Vector2i(r.randi_range(5, game.GRID - 6), r.randi_range(5, game.GRID - 6))
				game.set_cells([c, c + Vector2i.RIGHT], true)
				blocks += 1
		for mode in [[false, false], [false, true], [true, false]]:
			var pairs: Array = []
			for i in 300:
				pairs.append([Vector3(r.randf_range(-half, half), 0, r.randf_range(-half, half)),
					Vector3(r.randf_range(-half, half), 0, r.randf_range(-half, half))])
			var results: Array = []
			var times: Array = []
			for use_native in [false, true]:
				game.native_smooth = native if use_native else Callable()
				var routes: Array = []
				var t := Time.get_ticks_usec()
				for p in pairs:
					routes.append(game.find_path(p[0], p[1], mode[0], mode[1]))
				times.append((Time.get_ticks_usec() - t) / 1000.0)
				results.append(routes)
			var differ := 0
			var found := 0
			for i in pairs.size():
				differ += 0 if results[0][i] == results[1][i] else 1
				found += 1 if not results[0][i].is_empty() else 0
			errors += differ
			print("GLAETTUNG %s Lauf %d %s: %d Wege, %d Abweichungen, Skript %.0f ms, C++ %.0f ms" % ["OK" if differ == 0 else "FEHLER", phase, "See" if mode[0] else ("schwer" if mode[1] else "Land"), found, differ, times[0], times[1]])
	print("GLAETTUNG Fehler ", errors)
	quit(1 if errors else 0)
