extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/supply_alert_smoke.gd -- --autostart --faction=west

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running or game.spectator:
		push_error("Ein freies Gefecht mit --autostart starten.")
		quit(2)
		return
	var own: int = game.human
	var enemy := 1 - own
	var faction: String = game.faction_of(own)
	var base: Vector3 = game.players[own].start
	var tank = game.spawn_unit(faction + "_tank", own, base)
	var truck = game.spawn_unit(faction + "_harv", own, base + Vector3(12, 0, 0))
	var supply = game.spawn_building(faction + "_supply", own, game.world_to_cell(base + Vector3(20, 0, 6)), true)
	var messages: Array[String] = []
	game.message.connect(func(line: String, _color: Color): messages.append(line))
	game.time = 200.0
	tank.take_damage(1.0, enemy, null)
	game.time += 1.0
	truck.take_damage(1.0, enemy, null)
	var first_alert: bool = messages.size() == 2 and messages.back().contains(truck.def.name) and game.last_alert_pos == truck.position
	truck.take_damage(1.0, enemy, null)
	tank.take_damage(1.0, enemy, null)
	var quiet: bool = messages.size() == 2 and game.last_alert_pos == truck.position
	game.time += 15.0
	tank.take_damage(1.0, enemy, null)
	supply.take_damage(1.0, enemy, null)
	var new_attack: bool = messages.size() == 4 and messages.back().contains(supply.def.name) and game.last_alert_pos == supply.position
	game.time += 15.0
	truck.take_damage(1.0, own, null)
	game.spectator = true
	truck.take_damage(1.0, enemy, null)
	var personal: bool = messages.size() == 4 and game.last_alert_pos == supply.position
	print("NACHSCHUBALARM ", JSON.stringify({"erste_warnung": first_alert, "kein_doppelalarm": quiet,
		"lagerangriff": new_attack, "nur_eigene_gefahr": personal}))
	quit(0 if first_alert and quiet and new_attack and personal else 1)
