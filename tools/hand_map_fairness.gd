extends SceneTree
## Wegstrecken beider Startplätze zu den Vorkommen und zueinander auf einer Handkarte.
## godot --headless --audio-driver Dummy --script res://tools/hand_map_fairness.gd -- --autostart --map=56 --noevents

func _initialize() -> void:
	_run.call_deferred()

func _len(game, a: Vector3, b: Vector3) -> float:
	var path: Array = game.find_path(a, b, false, false)
	if path.is_empty():
		return INF
	var total := 0.0
	var at := a
	for p in path:
		total += game.flat_dist(at, p)
		at = p
	return total

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	while not game.running:
		await physics_frame
	var starts: Array = current_scene.starts_all
	var G: int = game.GRID
	var blocked: PackedByteArray = game.terrain.blocked
	var mismatch := 0
	for cz in G:
		for cx in G:
			if blocked[cz * G + cx] != blocked[(G - 1 - cz) * G + (G - 1 - cx)]:
				mismatch += 1
	print("FAIRNESS Gelände: %d von %d Zellen nicht punktsymmetrisch" % [mismatch, G * G])
	var errors := 0
	var line := ""
	var totals: Array = []
	for s in 2:
		var from := Vector3(starts[s].x, 0, starts[s].y)
		var lens: Array = []
		for d in game.depots:
			lens.append(_len(game, from, d.position))
		lens.sort()
		var near := 0.0
		for i in mini(9, lens.size()):
			near += lens[i]
		totals.append(near)
		line += " Start %d: neun nächste Vorkommen %.0f m," % [s + 1, near]
	var across := _len(game, Vector3(starts[0].x, 0, starts[0].y), Vector3(starts[1].x, 0, starts[1].y))
	var spread: float = absf(totals[0] - totals[1]) / maxf(totals[0], totals[1])
	print("FAIRNESS %s:%s Abstand der Basen %.0f m, Unterschied %.1f %%" % [game.map_spec["name"], line, across, spread * 100.0])
	if spread > 0.05 or is_inf(across):
		errors += 1
		print("FAIRNESS FEHLER")
	quit(1 if errors else 0)
