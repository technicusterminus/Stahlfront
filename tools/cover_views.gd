extends "res://tools/model_views.gd"
## Kontrollierter Beschuss an einer Gebäudeecke, Simulationszeit unabhängig von der Bildrate.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(14.0,0)
	game.rng.seed = 41
	game.spectator = true
	prefix = current_scene.args.get("prefix",prefix)
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
		var at: Vector3 = game.cell_center(cell)
		var pid: int = game.add_player(f,false,at).id
		var enemy: int = game.add_player("red" if f!="red" else "west",false,at).id
		var size: int = root.get_node("Defs").buildings[f+"_barracks"].size
		var wall = game.spawn_building(f+"_barracks",pid,cell-Vector2i(size-1-size/2+1,size-1-size/2+1),true)
		var u = game.spawn_unit(f+"_inf",pid,at)
		var shooter = game.spawn_unit("west_inf" if f=="red" else "red_inf",enemy,at+Vector3.FORWARD*14)
		u.cd = 20
		u.heading = PI
		u.rotation.y = PI
		var ap: AnimationPlayer = u.model.anim
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.play("Idle",0)
		ap.seek(0.2,true)
		view(at+Vector3.UP*1.12,6.6,1.88,-12)
		for tick in 12:
			await process_frame
		game.apply_damage(u,u.max_hp*0.46,"bullet",enemy,shooter)
		var detail = ap.get_meta("formation")
		check(detail._flinch!=null,f+" Trefferreaktion fehlt")
		check(get_node_count_in_group("ground_cloud")>0,f+" Staub fehlt")
		for tick in 60:
			game.running = true
			game.time += 1.0/30
			game.refresh_unit_index(1.0/30)
			u._physics_process(1.0/30)
			game.running = false
			ap.advance(1.0/30)
			if tick in [2,6,12]:
				await process_frame
				await shot(f+"_impact"+str(tick))
			if tick==13:
				view(at+Vector3(-1,1.15,0),11.5,0.64,-29)
			if tick in [15,22,29,36,43,50,57]:
				await process_frame
				await shot(f+"_dash_step"+str((tick-15)/7))
		print("COVER ",f," ",u.position-at," ",u.hp," ",wall.cells.back())
		check(detail._flinch!=null and detail._flinch.age>0.0,f+" Skelettreaktion")
		check(game.field_cover.protected_from(u.position,shooter.position),f+" Deckung nicht erreicht")
		check(not game.field_cover.protected_from(u.position,u.position+Vector3.RIGHT*10),f+" Flanke")
		var before: float = u.hp
		game.apply_damage(u,10.0,"bullet",enemy,shooter)
		check(absf(before-u.hp-7.2)<0.01,f+" Schadensminderung")
		u.cmd_move(at+Vector3.RIGHT*4)
		game.apply_damage(u,5.0,"bullet",enemy,shooter)
		check(not u.cover_goal.is_finite() and u.order=="move",f+" Marschbefehl")
		for obj in [u,shooter]:
			game.remove_object(obj)
			obj.queue_free()
		await process_frame
	quit(errors)
