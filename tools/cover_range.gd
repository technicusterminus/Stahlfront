extends "res://tools/graphics_smoke.gd"
## Dauerbeschuss am Reichweitenrand. Auch ein kürzeres Gewehr muss antworten können.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.rng.seed = 41
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
		var at: Vector3 = game.cell_center(cell)
		var pid: int = game.add_player(f,false,at).id
		var enemy: int = game.add_player("shadow" if i==0 else "west",false,at).id
		var size: int = root.get_node("Defs").buildings[f+"_barracks"].size
		game.spawn_building(f+"_barracks",pid,cell-Vector2i.ONE*(size-size/2),true)
		var u = game.spawn_unit(f+"_inf",pid,at)
		var shooter = game.spawn_unit("shadow_inf" if i==0 else "west_inf",enemy,at+Vector3.FORWARD*14)
		if current_scene.args.has("guard"):
			u.cmd_guard(at)
		u.heading = PI
		u.target = shooter
		u.cd = 0
		var reply := -1.0
		var sheltered := false
		var begin: float = game.time
		for tick in 120:
			game.running = true
			game.time += 1.0/30
			game.refresh_unit_index(1.0/30)
			if tick%15==0:
				game.apply_damage(u,u.max_hp*0.46 if tick==0 else 6.0,"bullet",enemy,shooter)
			u._physics_process(1.0/30)
			game.running = false
			if game.field_cover.protected_from(u.position,shooter.position):
				sheltered = true
			if u._last_fire_t>begin and reply<0:
				reply = game.time-begin
		print("REPLY ",f," covered=",sheltered," first=",reply," offset=",u.position-at)
		check(sheltered and reply>0 and reply<=3.5,f+" Deckung oder rechtzeitiges Gegenfeuer fehlt")
		if current_scene.args.has("guard"):
			check(u.order=="guard" and game.flat_dist(at,u.position)<3.5,f+" Wachposten verlassen")
		for obj in [u,shooter]:
			game.remove_object(obj)
			obj.queue_free()
		await process_frame
	# Auch der stumme Audiotreiber gibt laufende Schüsse erst beim nächsten Mischen frei.
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in root.find_children("*",kind,true,false):
			player.stop()
	await process_frame
	OS.delay_msec(100)
	quit(errors)
