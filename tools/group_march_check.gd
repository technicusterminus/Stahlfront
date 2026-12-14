extends SceneTree
## Wie viele Einheiten einer großen Gruppe kommen nach einem Marschbefehl an, und wer hängt fest?
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/group_march_check.gd -- --autostart --map=41 --noevents --seed=41 --aiseed=41

const SECONDS := 120

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for n in [50, 200]:
		seed(41)
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		var game = root.get_node("Game")
		while not game.running:
			await physics_frame
		for p in game.players:
			var ai := current_scene.get_node_or_null("AI_%d" % p.id)
			if ai != null:
				ai.set_physics_process(false)
		for u in game.units.duplicate():
			if u.owner_id != 0:
				u.die(-1, null)
		var home: Vector3 = game.players[0].start
		var faction: String = game.players[0].faction
		var us: Array = []
		for i in n:
			var c: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(-7 + i % 15, -7 + i / 15))
			us.append(game.spawn_unit(faction + ("_inf" if i % 2 == 0 else "_tank"), 0, game.cell_center(c)))
		for i in 5:
			await physics_frame
		var centre := Vector3(-home.x * 0.45, 0, -home.z * 0.45)
		# Aufstellung wie beim Rechtsklick im Spiel
		game.ctrl._formation_move(us.duplicate(), centre, false)
		var goals: Array = us.map(func(u): return u.dest)
		var arrived_at: Array = []
		var tick := 0
		while tick < SECONDS * 60:
			await physics_frame
			tick += 1
			if tick % 60 == 0:
				var done := us.filter(func(u): return u.alive and u.order == "idle").size()
				while arrived_at.size() < done:
					arrived_at.append(tick / 60)
				if done == us.size():
					break
		var alive := us.filter(func(u): return u.alive)
		for i in 1800:
			await physics_frame
		var before: Array = alive.map(func(u): return u.position)
		for i in 120:
			await physics_frame
		var restless := 0
		for i in alive.size():
			restless += 1 if alive[i].position.distance_to(before[i]) > 0.5 else 0
		print("MARSCH %3d Einheiten: 30 s später bewegen sich noch %d" % [n, restless])
		var moving := alive.filter(func(u): return u.order != "idle")
		var far := 0
		var worst := 0.0
		for u in alive:
			var d: float = game.flat_dist(u.position, goals[us.find(u)])
			worst = maxf(worst, d)
			if d > 6.0:
				far += 1
		var half: int = arrived_at[arrived_at.size() / 2] if not arrived_at.is_empty() else -1
		print("MARSCH %3d Einheiten: nach %d s am Ziel %d, noch unterwegs %d, weiter als 6 m vom Platz %d (max %.0f m), halbe Gruppe nach %d s" % [n, tick / 60, alive.size() - moving.size(), moving.size(), far, worst, half])
	quit()
