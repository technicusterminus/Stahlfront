extends SceneTree
## Zwei Instanzen mit --host=PORT und --join=127.0.0.1:PORT, jeweils im selben isolierten APPDATA.

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	if not _check(OS.get_user_data_dir().contains("stahlfront-disconnect-test"), "Ein isoliertes APPDATA für den Abbruchtest verwenden."):
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var deadline := Time.get_ticks_msec() + 90000
	while game.lockstep.tick < 420:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Das LAN-Gefecht kam nicht bis Takt 420."):
			return
	if game.human == 0:
		await create_timer(0.7, true, false, true).timeout
		game.lockstep.leave()
		quit()
		return
	while game.lockstep.online:
		await process_frame
		if not _check(Time.get_ticks_msec() < deadline, "Der Gast hat den Host-Abbruch nicht verarbeitet."):
			return
	var start_time: float = game.time
	var own = game.units.filter(func(u): return u.owner_id == game.human).front()
	game.issue(["move", game.nids([own]), [own.position.lerp(Vector3.ZERO, 0.1)], false])
	var moved: bool = own.order == "move"
	while game.time < start_time + 1.0:
		await physics_frame
		if not _check(Time.get_ticks_msec() < deadline, "Die Partie läuft beim Gast nicht weiter."):
			return
	var store = load("res://scripts/replay.gd")
	var suffix := "_%d.sfw" % OS.get_process_id()
	var recordings: Array = store.files().filter(func(path): return path.ends_with(suffix))
	var saved: Dictionary = store.load_file(recordings.front()) if not recordings.is_empty() else {}
	if not _check(moved and game.lockstep.peer == null and int(saved.get("ticks", 0)) >= 420,
		"Der Gast muss Befehle annehmen und seine Aufzeichnung abschließen."):
		return
	print("HOST-ABBRUCH Gast spielt allein weiter, Aufzeichnung gespeichert bis Takt ", saved.ticks)
	quit()
