extends "res://tools/model_views.gd"
## Derselbe Bildausschnitt und dieselben Zeitpunkte für beide Infanterierollen.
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
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
		var pid: int = game.add_player(f,false,at).id
		for role in ["inf","at"]:
			var id := f+"_"+str(role)
			var u = game.spawn_unit(id,pid,at)
			u.process_mode = Node.PROCESS_MODE_DISABLED
			u.body.rotation.y = -0.24
			u.body.find_child("Equipment_head",true,false).set_instance_shader_parameter("pose_time",0.0)
			var ap: AnimationPlayer = u.model.anim
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			ap.play("Walk",0)
			ap.seek(0.25,true)
			await capture(id+"_carry",u.position+Vector3.UP*1.43,3.05,0.84,-13)
			ap.play("Crouch",0)
			ap.seek(0.2,true)
			await capture(id+"_cover",u.position+Vector3.UP*1.04,4.2,0.81,-9)
			if ap.has_animation("CoverShot"):
				ap.play("CoverShot",0)
				ap.seek(0.083,true)
				await capture(id+"_return",u.position+Vector3.UP*1.04,4.2,0.81,-9)
			ap.play("Shoot",0)
			view(u.position+Vector3.UP*1.62,3.45,1.02,-7)
			for step in 8:
				ap.seek([0.0,0.042,0.083,0.125,0.167,0.25,0.333,0.45][step],true)
				for tick in 3:
					await process_frame
				await shot(id+"_fire_step"+str(step))
			game.remove_object(u)
			u.queue_free()
			await process_frame
	quit(errors)
