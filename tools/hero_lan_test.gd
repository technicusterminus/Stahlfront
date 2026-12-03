extends SceneTree
## Zwei Instanzen mit --host=PORT bzw. --join=127.0.0.1:PORT und --netlog starten.

var game
var mira
var funke
var asha
var marked_tank
var damaged_tank
var depot
var result := 1

func _initialize() -> void:
	_run.call_deferred()

func _setup_field() -> void:
	var base: Vector2i = game.world_to_cell(game.players[0].start)
	depot = game.spawn_building("west_supply", 0, base + Vector2i(7, 0), true)
	var edge: Vector3 = depot.position + Vector3(0, 0, depot.half + 2.0)
	mira = game.spawn_unit("west_hero", 0, edge + Vector3(0, 0, 4))
	funke = game.spawn_unit("red_hero", 0, edge + Vector3(4, 0, 4))
	asha = game.spawn_unit("shadow_hero", 1, edge)
	marked_tank = game.spawn_unit("red_tank", 1, edge + Vector3(5, 0, 2))
	damaged_tank = game.spawn_unit("west_tank", 0, edge + Vector3(5, 0, 5))
	for u in [mira, funke, asha, marked_tank, damaged_tank]:
		u.weapon = null
	# Trefferpunkte messen, ohne Funkes passive Reparatur gleichzeitig mitzuzählen.
	funke.last_hit_t = game.time + 6.0
	damaged_tank.hp -= 400.0

func _run() -> void:
	game = root.get_node("Game")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var last_tick := -1
	var limit := Time.get_ticks_msec() + 120000
	var ls = game.lockstep
	while Time.get_ticks_msec() < limit:
		await physics_frame
		if not ls.online or game.players.size() != 2 or not ls._running_match() or last_tick == ls.tick:
			continue
		last_tick = ls.tick
		match last_tick:
			1:
				_setup_field()
			15:
				if game.human == 0:
					game.issue(["ability", game.nid(mira), game.nid(marked_tank), "mark"])
					game.issue(["ability", game.nid(funke), game.nid(damaged_tank), "repair"])
				else:
					game.issue(["ability", game.nid(asha), game.nid(depot), "divert"])
			65:
				game.apply_damage(marked_tank, 100.0, "shell", 0)
			305:
				var commands: Array = ls._rec.cmds
				var correct: bool = commands.size() == 3 and marked_tank.marked_for(0) and marked_tank.hp == marked_tank.max_hp - 140.0
				correct = correct and damaged_tank.hp == damaged_tank.max_hp - 100.0 and game.players[0].credits == 4500.0 and game.players[1].credits == 5500.0
				result = 0 if correct and ls.desynced == -1 else 1
				print("HELDEN-LAN P%d: %d Befehle, Treffer %.0f, Reparatur %.0f, Konten %.0f/%.0f, Prüfsumme %d · %s" % [game.human, commands.size(), marked_tank.max_hp - marked_tank.hp, damaged_tank.hp - damaged_tank.max_hp + 400.0, game.players[0].credits, game.players[1].credits, ls.checksum(), "OK" if result == 0 else "FEHLER"])
			360:
				quit(result)
				return
	push_error("HELDEN-LAN: Zeitlimit bei Takt %d" % last_tick)
	quit(1)
