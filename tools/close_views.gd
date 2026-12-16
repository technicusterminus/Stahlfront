extends "res://tools/model_views.gd"
## Nahaufnahmen auf dem Wolfsfjord mit gleicher Schrittphase und Tageszeit.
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
		for role in (["inf"] if current_scene.args.has("portrait") else ["inf","harv",["arty","dozer","tech"][i]]):
			var id: String = f+"_"+role
			var u = game.spawn_unit(id,pid,at)
			u.body.rotation.y = -0.24
			if role=="inf":
				var head := u.body.find_child("Equipment_head",true,false) as MeshInstance3D
				head.set_instance_shader_parameter("pose_time",0.0)
				var ap: AnimationPlayer = u.model.anim
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				ap.play("Walk",0)
				ap.seek(ap.current_animation_length*0.25,true)
				await capture(f+"_helmet",u.position+Vector3.UP*1.96,1.95,0.18,-6)
				await capture(f+"_hands",u.position+Vector3.UP*1.32,2.21,0.32,-24)
				if current_scene.args.has("portrait"):
					await capture(f+"_close",u.position+Vector3.UP*2.045,1.08,-0.12,-3)
					if current_scene.args.has("eyes"):
						for step in 8:
							head.set_instance_shader_parameter("pose_time",[0.0,0.67,0.8,1.70,1.75,1.80,1.86,1.96][step])
							await process_frame
							await shot(f+"_blink_step"+str(step))
						head.set_instance_shader_parameter("pose_time",0.0)
					ap.play("Crouch",0)
					ap.seek(0.2,true)
					await capture(f+"_squat",u.position+Vector3.UP*1.15,3.7,0.51,-13)
			else:
				await capture(id,u.position+Vector3.UP*1.47,9,0.55,-15)
			game.remove_object(u)
			u.queue_free()
			await process_frame
	quit(errors)
