extends "res://tools/graphics_smoke.gd"
## Gleiches Licht, dieselbe Kameraposition und feste Phasen des Schrittpaars.
func _run() -> void:
	for f in ["west","red","shadow"]:
		for variant in ["inf","inf_at","worker","hero"]:
			check_rig(f+"_"+variant)
	print("RIGS 12 Fehler ",errors)
	if "--rigs" in OS.get_cmdline_user_args():
		quit(1 if errors else 0)
		return
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	prefix = String(current_scene.args.get("prefix","figur_"))
	var start: Vector2 = current_scene.starts_all.front()
	var origin: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,origin).id
		var group := []
		for i in 3:
			var u = game.spawn_unit(f+["_inf","_hero","_at"][i],pid,origin+Vector3((i-1)*1.54,0,0))
			group.append(u)
			u.body.rotation.y = (1-i)*0.23
			var player: AnimationPlayer = u.model.anim
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play("Idle",0)
			player.seek(0.0,true)
		var hero = group[1]
		var head: Vector3 = hero.position+Vector3.UP*hero.body.scale.y*1.3*1.66
		view(head,1.22,0.14,-4)
		for i in 6:
			await process_frame
		await shot(f+"_face")
		view(origin+Vector3.UP*1.34,5.9,0.0,-9)
		await process_frame
		await shot(f+"_stand")
		for u in group:
			u.body.rotation.y = -1.22
			u.model.anim.play("Walk",0)
		for phase in (0 if current_scene.args.has("portraits") else 12):
			for u in group:
				u.model.anim.seek(u.model.anim.current_animation_length*phase/12.0,true)
			await process_frame
			await shot(f+"_step"+str(phase))
		for u in group:
			game.remove_object(u)
			u.queue_free()
		await process_frame
		print("FIGUREN ",f," Fehler ",errors)
	quit(1 if errors else 0)

func check_rig(id: String) -> void:
	var unit := (load("res://models/units/"+id+".glb") as PackedScene).instantiate()
	root.add_child(unit)
	var ap: AnimationPlayer = unit.find_children("*","AnimationPlayer",true,false)[0]
	var rig: Skeleton3D = unit.find_children("*","Skeleton3D",true,false)[0]
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name in ["Idle","Walk","Shoot","Die"]:
		check(ap.has_animation(name),id+" "+name)
		if name not in ["Idle","Walk"] or not ap.has_animation(name):
			continue
		var clip := ap.get_animation(name)
		for t in clip.get_track_count():
			var end := clip.track_get_key_count(t)-1
			if end < 1:
				continue
			var first = clip.track_get_key_value(t,0)
			var last = clip.track_get_key_value(t,end)
			if first is Quaternion:
				check(absf(first.dot(last))>0.99998,id+" "+name+" "+str(clip.track_get_path(t)))
			elif first is Vector3:
				check(first.distance_to(last)<0.0001,id+" "+name+" Position")
	ap.play("Walk")
	ap.advance(0.0)
	for side in ["L","R"]:
		var bone := rig.find_bone("foot."+side)
		check(bone >= 0,id+" Fuß "+side)
		if bone < 0:
			continue
		var heights := []
		for i in 24:
			ap.seek(i/24.0*ap.current_animation_length,true)
			heights.append(rig.get_bone_global_pose(bone).origin.y)
		heights.append(heights[0])
		var stance := heights.slice(0,13) if side=="L" else heights.slice(12,25)
		# Knöchel im Modell 10 cm über der Sohle. Aufsetzpunkt und
		# anschließende Lastphase separat gegen die Sollhöhe prüfen.
		check(absf(stance[0]-0.10)<0.005,id+" "+side+" Aufsetzen")
		for y in stance.slice(1):
			check(absf(y-0.10)<0.002,id+" "+side+" Stand "+str(y))
		check(heights.max()>0.19,id+" "+side+" Anheben")
	unit.free()
