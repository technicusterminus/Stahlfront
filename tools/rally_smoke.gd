extends "res://tools/graphics_smoke.gd"
## --autostart --map=44 --faction=west --opponent=red
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var c = game.ctrl
	prefix = current_scene.args.get("prefix",prefix)
	var home: Vector2i = game.world_to_cell(game.players[0].start)
	var dest: Vector3 = game.cell_center(game.nearest_free(home+Vector2i(6,-6)))
	var i := 0
	for role in ["barracks", "factory", "airfield"]:
		var b = game.spawn_building("west_"+role,0,home+Vector2i(-7+7*i,7),true)
		i += 1
		c.set_selection([b])
		game.hud._rebuild_grid()
		var buttons: Array = game.hud._btns.filter(func(e): return e.kind == "rally")
		check(buttons.size()==1, "Schaltfläche "+role)
		buttons.front().btn.pressed.emit()
		check(c.mode=="rally", "Zielmodus")
		c.command_at(dest,null,false)
		c.cancel_mode()
		check(b.has_rally and b.rally.distance_to(dest)<1.0,"Ziel "+role)
		b._spawn_one(b.def.produces[0], Vector3.ZERO)
		check(game.units.back().dest.distance_to(dest)<4.0,"Ziel übernommen "+role)
		if role == "barracks":
			for frame in 10:
				await process_frame
			await shot("kaserne")
		c.begin_rally(true)
		check(not b.has_rally,"Ziel gelöscht")
	print("SAMMELPUNKT Fehler ",errors)
	quit(errors)
