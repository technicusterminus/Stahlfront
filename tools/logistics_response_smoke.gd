extends "res://tools/graphics_smoke.gd"
## --autostart --map=41 --faction=west --opponent=red
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var depot = game.nearest_supply_depot(game.players[0].start)
	var pos: Vector3 = depot.position + Vector3.RIGHT * 3
	var west = game.spawn_unit("west_harv", 0, pos)
	var shadow = game.spawn_unit("shadow_harv", 0, pos)
	for truck in [west, shadow]:
		truck.cmd_harvest(depot)
		check(truck._loading_seconds() == 2.4, "Ohne Bonus")
	west.shield_link = true
	west.shield = 50.0
	west.take_damage(20.0, 1, null)
	check(west._hit_flash_t == 0.0 and west.shield == 30.0, "Reiner Schildtreffer")
	west.take_damage(90.0, 1, null)
	check(west._hit_flash_t > game.time, "Schwerer Treffer")
	west._do_harvest(0.0)
	shadow._do_harvest(0.0)
	check(west.h_timer == 1.8 and shadow.h_timer == 1.5, "Verladezeit")
	game.faction_openings = false
	check(west._loading_seconds() == 2.4 and shadow._loading_seconds() == 2.4, "Kampagnenregeln")
	game.faction_openings = true
	game.players[0].logistics_hit_at = game.time - 20.0
	check(shadow._loading_seconds() == 2.4, "Eilverladung abgelaufen")
	shadow._do_harvest(1.51)
	check(shadow.cargo == 300.0, "Keine Zusatzressourcen")
	var unit = game.spawn_unit("west_inf", 0, pos)
	unit.scan_t = 0.4
	unit.cmd_guard(pos)
	check(unit.scan_t == 0.0, "Wache")
	unit.scan_t = 0.4
	unit.cmd_move(pos + Vector3.RIGHT * 10, true)
	check(unit.scan_t == 0.0, "Vorrücken")
	print("LOGISTIK Fehler ", errors)
	quit(errors)
