extends "res://tools/model_views.gd"
## Die gleiche Gehphase in Ruhe, bei Anstrengung, nach einem Treffer und beim Erholen.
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
		var u = game.spawn_unit(f+"_inf",pid,at)
		u.body.rotation.y = -0.24
		u.process_mode = Node.PROCESS_MODE_DISABLED
		var head := u.body.find_child("Equipment_head",true,false) as MeshInstance3D
		head.set_instance_shader_parameter("pose_time",0.0)
		var ap: AnimationPlayer = u.model.anim
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		ap.play("Walk",0)
		ap.seek(ap.current_animation_length*0.25,true)
		var detail = ap.get_meta("formation")
		view(u.position+Vector3.UP*2.045,1.15,-0.13,-3)
		for tick in 10:
			await process_frame
		for step in 8:
			for tick in 8:
				detail.react(1.0/60,1.0 if step in [1,2] else 0.0,step in [3,4],step==5)
			var mood: Vector4 = head.get_instance_shader_parameter("expression")
			if step==2:
				check(mood.x>0.25,f+" Anstrengung")
			if step==4:
				check(mood.y>0.9,f+" Konzentration")
			if step==5:
				check(mood.z>0.9,f+" Treffer")
			if step==7:
				check(mood.z<0.2,f+" Erholung")
			await process_frame
			await shot(f+"_react_step"+str(step))
		view(u.position+Vector3.UP*1.17,4.5,0.36,-12)
		for step in 8:
			ap.seek(ap.current_animation_length*step/8.0,true)
			for tick in 3:
				await process_frame
			await shot(f+"_stride_step"+str(step))
		game.remove_object(u)
		u.queue_free()
		await process_frame
		print("PORTRAIT ",f)
	quit(errors)
