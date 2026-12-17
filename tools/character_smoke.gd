extends "res://tools/graphics_smoke.gd"
## Gleiches Licht, dieselbe Kameraposition und feste Phasen des Schrittpaars.
func _run() -> void:
	# Kein laufender Menütrack beim schnellen Beenden des Figurentests.
	var music := root.get_node("Music")
	music.set_process(false)
	for player in music.get_children():
		if player is AudioStreamPlayer:
			player.stop()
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
		var motion = hero.face_motion
		check(motion != null,f+" Gesichtsnetz fehlt")
		if motion != null:
			motion.set_process(false)
			var shaders := {}
			for part in hero.body.find_children("*","MeshInstance3D",true,false):
				for index in part.mesh.get_surface_count():
					var mat := part.get_active_material(index) as ShaderMaterial
					if mat != null and mat.shader != null:
						shaders[mat.shader.resource_path.get_file()] = true
			for surface in ["hero_eye","hero_hair","hero_skin"]:
				check(shaders.has(surface+".gdshader"),f+" "+surface)
			motion.look_at_offset(Vector2.ZERO)
			motion.pose(Vector2.ZERO,Vector3.ZERO,0)
		var head: Vector3 = hero.position+Vector3.UP*hero.body.scale.y*1.3*1.66
		view(head,1.22,0.14,-4)
		for i in 6:
			await process_frame
		await shot(f+"_face")
		if current_scene.args.has("profil"):
			view(head,1.15,1.02,-3)
			await process_frame
			await shot(f+"_profil")
			view(head,1.22,0.14,-4)
			await process_frame
		if motion != null and current_scene.args.has("mimik"):
			for i in 12:
				motion.look_at_offset(Vector2(0.115 if i<5 else -0.11,0.018 if i<5 else -0.042))
				var jaw: float = [0,0.35,0.86,0.55,0.1,0.0,0.43,0.61,0.13,0.38,0.7,0.22][i]
				var roundness: float = [0,0.13,0,0.43,0.08,0,0.8,0.69,0.1,0,0,0][i]
				var expression := Vector3(0.55,0,0.78) if i<6 else Vector3(0,0,-0.8)
				motion.pose(Vector2(jaw,roundness),expression*sin(PI*(i%6)/6.0),1.0 if i==5 else 0.0)
				await process_frame
				await shot(f+"_speech_step"+str(i))
			motion.pose(Vector2.ZERO,Vector3.ZERO,0.0)
			motion.look_at_offset(Vector2.ZERO)
		if motion != null and current_scene.args.has("dialog"):
			await check_voice(hero,f)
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

func check_voice(hero, faction: String) -> void:
	var sound = root.get_node("Audio")
	var motion = hero.face_motion
	motion.set_process(true)
	var line: String = {"west":"Ich sehe es.","red":"Was brennt heute?","shadow":"Wohin?"}[faction]
	sound.hero_line(line,hero)
	var peak := Vector2.ZERO
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec()-began < 4500:
		await process_frame
		peak = peak.max(motion.voice)
		if motion.player == null and Time.get_ticks_msec()-began>1400:
			break
	await create_timer(0.35).timeout
	check(peak.x>0.1 and peak.y>0.01,faction+" Artikulation")
	check(motion.voice.length()<0.01,faction+" Sprechpause")
	print("STIMME ",faction," Kiefer/Rundung ",peak," Pause ",motion.voice)
	motion.set_process(false)
	motion.aim = Vector2(0.09,-0.03)
	motion.fixation = motion.clock+1.0
	motion.next_blink = motion.clock
	motion._process(0.07)
	check(motion.gaze.distance_to(motion.aim)<0.02,faction+" Blickwechsel")
	check(motion.eyes.get_shader_parameter("closure")>0.98,faction+" Lidschluss")
	motion._process(0.16)
	check(motion.eyes.get_shader_parameter("closure")<0.01,faction+" Öffnen")
	motion.look_at_offset(Vector2.ZERO)
	motion.pose(Vector2.ZERO,Vector3.ZERO,0)

func check_rig(id: String) -> void:
	var unit := (load("res://models/units/"+id+".glb") as PackedScene).instantiate()
	root.add_child(unit)
	for side in ["L","R"]:
		var hand := unit.find_child("Equipment_hand_"+side,true,false) as MeshInstance3D
		check(hand != null and hand.get_parent() is BoneAttachment3D,id+" Handgelenk "+side)
		if hand == null:
			continue
		var glove := false
		for index in hand.mesh.get_surface_count():
			var mat := hand.get_active_material(index)
			if mat != null and mat.resource_name=="Gloves":
				glove = hand.mesh.surface_get_array_len(index)>=300
		check(glove,id+" Handfläche und Finger "+side)
	if not id.ends_with("_hero"):
		var head := unit.find_child("Equipment_head",true,false) as MeshInstance3D
		var detailed := false
		if head != null:
			for i in head.mesh.get_surface_count():
				var skin := head.get_active_material(i) as BaseMaterial3D
				if skin == null or skin.resource_name!="FieldSkin":
					continue
				detailed = skin.albedo_texture!=null and skin.normal_enabled and skin.normal_texture!=null
				if detailed:
					check(skin.albedo_texture.get_size()==Vector2(512,384) and skin.normal_texture.get_size()==skin.albedo_texture.get_size(),id+" Hautauflösung")
		check(detailed,id+" Gesichtsfarbe und Relief")
	if id.ends_with("_hero"):
		var face := unit.find_child("Portrait",true,false) as MeshInstance3D
		check(face != null,id+" Kopf")
		if face != null:
			check(face.get_blend_shape_count()==6,id+" Mimik")
			var found := false
			for index in face.mesh.get_surface_count():
				var mat := face.get_active_material(index) as BaseMaterial3D
				if mat == null or mat.resource_name != "PortraitSkin":
					continue
				found = true
				check(mat.normal_enabled and mat.normal_texture != null,id+" Normalen")
				check(mat.albedo_texture != null,id+" Haut")
				if mat.normal_texture != null and mat.albedo_texture != null:
					check(mat.normal_texture.get_size()==Vector2(1024,768) and mat.normal_texture.get_size()==mat.albedo_texture.get_size(),id+" Auflösung")
				check((face.mesh.surface_get_format(index) & Mesh.ARRAY_FORMAT_TANGENT)!=0,id+" Tangenten")
			check(found,id+" Hautmaterial")
	var ap: AnimationPlayer = unit.find_children("*","AnimationPlayer",true,false)[0]
	var rig: Skeleton3D = unit.find_children("*","Skeleton3D",true,false)[0]
	var body := rig.get_node("Body") as MeshInstance3D
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		check(weights.size()==4*arrays[Mesh.ARRAY_VERTEX].size(),id+" Hautgewichte")
		for i in range(0,weights.size(),4):
			var total := 0.0
			for j in 4:
				total += weights[i+j]
				check(bones[i+j]<body.skin.get_bind_count(),id+" Knochenindex")
			check(absf(1.0-total)<0.001,id+" Gewichtssumme")
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if id.ends_with("_inf") or id.ends_with("_inf_at"):
		var left := rig.find_bone("hand.L")
		var right := rig.find_bone("hand.R")
		for motion in ["Idle","Walk","Crouch","LowWalk","Shoot","CoverShot"]:
			check(ap.has_animation(motion),id+" "+motion)
			if not ap.has_animation(motion):
				continue
			ap.play(motion,0)
			ap.advance(0.0)
			var start := rig.get_bone_global_pose(right)
			var grip := start.inverse()*rig.get_bone_global_pose(left)
			var recoil := 0.0
			for frame in 24:
				ap.seek(frame/24.0*ap.current_animation_length,true)
				var a := rig.get_bone_global_pose(left).origin
				var wrist := rig.get_bone_global_pose(right)
				var b := wrist.origin
				var span := a.distance_to(b)
				check(absf(span-0.3432)<0.006,id+" "+motion+" Handabstand %.4f" % span)
				check((wrist*grip.origin).distance_to(a)<0.006,id+" "+motion+" Griffkontakt")
				if motion in ["Shoot","CoverShot"]:
					recoil = maxf(recoil,start.origin.z-b.z)
					for side in ["L","R"]:
						var ankle := rig.get_bone_global_pose(rig.find_bone("foot."+side)).origin
						check(absf(ankle.y-0.1)<0.005,id+" "+motion+" Stand "+side)
			if motion in ["Shoot","CoverShot"]:
				check(recoil>0.015 and recoil<0.12,id+" "+motion+" Rückstoß %.4f" % recoil)
				check(start.origin.distance_to(rig.get_bone_global_pose(right).origin)<0.002,id+" "+motion+" Rückkehr")
	for name in ["Idle","Walk","Shoot","Die","Crouch","LowWalk"]:
		check(ap.has_animation(name),id+" "+name)
		if name not in ["Idle","Walk","Crouch","LowWalk"] or not ap.has_animation(name):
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
	for clip in ["Crouch","LowWalk"]:
		ap.play(clip,0)
		ap.advance(0.0)
		for frame in 24:
			ap.seek(frame/24.0*ap.current_animation_length,true)
			for side in ["L","R"]:
				if clip=="Crouch" or (frame<12)==(side=="L"):
					var foot := rig.get_bone_global_pose(rig.find_bone("foot."+side)).origin
					check(absf(foot.y-0.1)<0.005,id+" "+clip+" Bodenkontakt "+side+" Frame %d Höhe %.5f" % [frame,foot.y])
	unit.free()
