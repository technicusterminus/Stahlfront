extends SceneTree
## godot --headless --fixed-fps 60 --script res://tools/base_defense_smoke.gd -- --seed=41
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ABWEHR FEHLER ", label)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	game.difficulty = 1
	game.faction_openings = true
	game.time = 360.0
	var start: Vector2 = current_scene.starts_all.front()
	var center: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
	var sides := ["west","red","shadow"]
	for i in 3:
		var cell: Vector2i = game.nearest_free(center + Vector2i(12*i,0))
		game.add_player(sides[i],true,game.cell_center(cell))
		game.spawn_building(sides[i]+"_hq",i,cell,true)
	for pid in 3:
		var home: Vector3 = game.players[pid].start
		var cell: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(0, -8))
		var barracks = game.spawn_building(sides[pid]+"_barracks",pid,cell,true)
		var reserve = load("res://scripts/ai.gd").new()
		reserve.setup(pid,41)
		game.players[pid].attacked_at = game.time
		game.players[pid].attacked_pos = home
		reserve._production()
		check(barracks.queue == [sides[pid]+"_inf"],"Verstärkung bei ungeschützter Basis")
		reserve._production()
		check(barracks.queue.size() == 1,"Laufenden Auftrag nicht doppelt bestellen")
		game.time += 9.0
		check(not reserve._reinforce_base(),"Werftpause endet nach dem Alarm")
		reserve.free()
		var squad := []
		for i in 10:
			squad.append(game.spawn_unit(sides[pid]+"_inf",pid,home + Vector3(i*2,0,10)))
		for step in [1,2]:
			var opponent: int = (pid+step)%3
			for p in game.players:
				p.alive = p.id == pid or p.id == opponent
			for u in squad:
				u.cmd_stop()
			var brain = load("res://scripts/ai.gd").new()
			brain.setup(pid,41)
			brain.next_attack = 0.0
			game.players[pid].attacked_at = game.time
			game.players[pid].attacked_pos = home + Vector3(0,0,12)
			check(not brain._reinforce_base(),"Genug Verteidiger für reguläre Produktion")
			brain._military()
			check(brain.base_guards.size() == 3,"drei Verteidiger")
			check(brain.attackers.size() == 7 and brain.target_pid == opponent,"Gegenangriff auf den aktiven Gegner")
			for u in squad.slice(0,3):
				check(brain.base_guards.has(u) and not brain.attackers.has(u) and u.dest == game.players[pid].attacked_pos,"kurze Anfahrt und unveränderter Auftrag")
			brain._military()
			check(brain.base_guards.size() == 3,"Alarm bleibt im nächsten Denkzyklus aktiv")
			game.time += 9.0
			brain._military()
			check(brain.base_guards.is_empty(),"Freigabe nach dem Alarm")
			print("ABWEHR ",sides[pid]," gegen ",sides[opponent]," Welle ",brain.attackers.size())
			brain.free()
	print("ABWEHR Fehler ",failures)
	quit(1 if failures else 0)
