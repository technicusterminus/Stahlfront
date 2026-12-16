extends "res://tools/model_views.gd"
## Reproduzierbare Bewegungsphasen und Fahrzeugansichten auf dem Wolfsfjord.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(14.0,0)
	game.rng.seed = 41
	prefix = current_scene.args.get("prefix",prefix)
	var roles := [["arty","dunebuggy","jet"],["dozer","heavy","heli"],["tech","buggy","glider"]]
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
		var pid: int = game.add_player(f,false,at).id
		for role in roles[i]+["inf"]:
			var id: String = f+"_"+role
			var u = game.spawn_unit(id,pid,at)
			u.body.rotation.y = -0.24
			if role=="inf":
				var ap: AnimationPlayer = u.model.anim
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				ap.play("Walk",0)
				view(u.position+Vector3.UP*1.12,4.9,0.57,-10)
				for step in 8:
					ap.seek(ap.current_animation_length*step/8.0,true)
					for tick in 3:
						await process_frame
					await shot(f+"_walk_step"+str(step))
				u.pinned = true
				u.speed_now = 0
				for tick in 40:
					u._animate_foot(1.0/60)
					ap.advance(1.0/60)
				await capture(f+"_low",u.position+Vector3.UP*0.99,4.8,0.47,-12)
			else:
				var air: bool = role==roles[i][2]
				if air:
					u.position.y += 7.0
				await capture(id,u.position+Vector3.UP*(0.5 if air else 1.15),
					19 if air else 13,0.52,-30 if air else -17)
			game.remove_object(u)
			u.queue_free()
			await process_frame
	quit(errors)
