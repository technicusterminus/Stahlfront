extends RefCounted
## Dieselben Knochenbahnen speisen das Skelett und die Textur der Fernansicht.
## Alle Winkel sind relativ zur Bindepose im Modellraum (+Z ist vorn).
static func build(rig: Skeleton3D, player: AnimationPlayer) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("Dive",_dive(rig,player.get_animation("Crouch"),player.get_animation("CoverShot")))
	lib.add_animation("Wounded",_hurt(rig,player.get_animation("Crouch"),false))
	lib.add_animation("Limp",_hurt(rig,player.get_animation("Walk"),true))
	lib.add_animation("Aid",_aid(rig,player.get_animation("Crouch")))
	lib.add_animation("Pull",_pull(rig,player.get_animation("LowWalk")))
	lib.add_animation("Dragged",_dragged(rig,player.get_animation("Crouch")))
	lib.add_animation("Brace",_brace(rig,player.get_animation("Crouch")))
	lib.add_animation("Escape",_escape(rig,player.get_animation("Walk")))
	return lib

## Lauf ohne Gewehr. Die Arme schwingen gegenläufig, der Oberkörper
## bleibt beim Antritt nach dem Absprung nach vorne geneigt.
static func _escape(rig: Skeleton3D, source: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for i in clip.get_track_count():
		if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D:
			continue
		var joint := clip.track_get_path(i).get_subname(0)
		var bone := rig.find_bone(joint)
		if bone<0:
			continue
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		var side := 1.0 if String(joint).ends_with(".L") else -1.0
		for k in clip.track_get_key_count(i):
			var swing := side*cos(TAU*clip.track_get_key_time(i,k)/clip.length)
			var angle := Vector3.ZERO
			match joint:
				&"spine": angle = Vector3(16,6*swing,0)
				&"upperarm.L",&"upperarm.R": angle = Vector3(4+33*swing,0,9*side)
				&"forearm.L",&"forearm.R": angle = Vector3(-61+8*swing,0,0)
				&"hand.L",&"hand.R": angle.x = -6
				_: continue
			clip.track_set_key_value(i,k,(rest*_rotate(rig,bone,angle)).normalized())
	return clip

## Der Helfer setzt die Füße rückwärts und greift an den Tragegurt.
static func _pull(rig: Skeleton3D, source: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for i in clip.get_track_count():
		var joint := clip.track_get_path(i).get_subname(0)
		var bone := rig.find_bone(joint)
		if bone<0:
			continue
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		for k in clip.track_get_key_count(i):
			var t := clip.length-clip.track_get_key_time(i,k)
			var lift := sin(TAU*t/clip.length)
			if clip.track_get_type(i)==Animation.TYPE_POSITION_3D:
				clip.track_set_key_value(i,k,source.position_track_interpolate(i,t))
			elif clip.track_get_type(i)==Animation.TYPE_ROTATION_3D:
				var q := source.rotation_track_interpolate(i,t)
				var angle := Vector3.ZERO
				match joint:
					&"spine": angle.x = 7+4*lift
					&"head": angle.x = 13
					&"upperarm.L",&"upperarm.R":
						q = rest
						angle = Vector3(-2+4*lift,0,9 if joint==&"upperarm.L" else -9)
					&"forearm.L",&"forearm.R":
						q = rest
						angle = Vector3(-18-4*lift,0,0)
					&"hand.L",&"hand.R": q = rest
				clip.track_set_key_value(i,k,(rest*_rotate(rig,bone,angle)*rest.inverse()*q).normalized())
	return clip

## Beim Schleifen bleiben Hüfte und Stiefel unten, der Oberkörper ruht am Helfer.
static func _dragged(rig: Skeleton3D, source: Animation) -> Animation:
	var clip := Animation.new()
	clip.length = 0.84
	clip.loop_mode = Animation.LOOP_LINEAR
	for i in source.get_track_count():
		var path := source.track_get_path(i)
		var joint := path.get_subname(0)
		var bone := rig.find_bone(joint)
		var kind := source.track_get_type(i)
		if bone<0 or (kind!=Animation.TYPE_ROTATION_3D and not (kind==Animation.TYPE_POSITION_3D and joint==&"root")):
			continue
		var track := clip.add_track(kind)
		clip.track_set_path(track,path)
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		for k in 9:
			var sway := sin(k*PI/4.0)
			var t := clip.length*k/8.0
			if kind==Animation.TYPE_POSITION_3D:
				clip.position_track_insert_key(track,t,Vector3(0,0.19+0.016*absf(sway),0))
				continue
			var angle := Vector3.ZERO
			var q := rest
			match joint:
				&"root": angle = Vector3(-48,0,0)
				&"spine": angle = Vector3(6+3*sway,0,3*sway)
				&"neck": angle.x = 20
				&"head": angle = Vector3(18+3*sway,11,0)
				&"thigh.L": angle = Vector3(-51,4,-3)
				&"thigh.R": angle = Vector3(-61,-7,4)
				&"shin.L": angle.x = 25
				&"shin.R": angle.x = 44
				&"foot.L",&"foot.R": angle.x = 12
				&"upperarm.L": angle = Vector3(40,0,-12)
				&"forearm.L": angle.x = -44
				&"upperarm.R",&"forearm.R",&"hand.R":
					q = source.rotation_track_interpolate(i,0.0)
					if joint==&"upperarm.R":
						angle = Vector3(49,-22,0)
			clip.rotation_track_insert_key(track,t,(rest*_rotate(rig,bone,angle)*rest.inverse()*q).normalized())
	return clip

static func _brace(rig: Skeleton3D, source: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for i in clip.get_track_count():
		if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D:
			continue
		var joint := clip.track_get_path(i).get_subname(0)
		var bone := rig.find_bone(joint)
		if bone<0:
			continue
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		for k in clip.track_get_key_count(i):
			var angle := Vector3.ZERO
			match joint:
				&"spine": angle = Vector3(24,12,8)
				&"head": angle = Vector3(31,-22,0)
				&"upperarm.L": angle = Vector3(-38,12,16)
				&"forearm.L": angle = Vector3(-33,-20,0)
				&"upperarm.R": angle = Vector3(12,-28,-8)
				_: continue
			var q: Quaternion = clip.track_get_key_value(i,k)
			clip.track_set_key_value(i,k,(rest*_rotate(rig,bone,angle)*rest.inverse()*q).normalized())
	return clip

## Im Knien die Waffe rechts absenken und mit links nach vorn greifen.
static func _aid(rig: Skeleton3D, source: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for track in clip.get_track_count():
		if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:
			continue
		var joint := clip.track_get_path(track).get_subname(0)
		var bone := rig.find_bone(joint)
		if bone<0:
			continue
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		for k in clip.track_get_key_count(track):
			var pulse := sin(TAU*clip.track_get_key_time(track,k)/clip.length)
			var angle := Vector3.ZERO
			match joint:
				&"spine": angle = Vector3(8+3*pulse,0,0)
				&"head": angle = Vector3(12+4*pulse,0,0)
				&"upperarm.R": angle = Vector3(15,-38,-14)
				&"hand.R": angle = Vector3(18,-12,0)
				&"upperarm.L": angle = Vector3(-12+5*pulse,16,0)
				&"forearm.L": angle = Vector3(10-9*pulse,0,0)
				_: continue
			var q: Quaternion = clip.track_get_key_value(track,k)
			clip.track_set_key_value(track,k,(rest*_rotate(rig,bone,angle)*rest.inverse()*q).normalized())
	return clip

static func _rotate(rig: Skeleton3D, bone: int, angles: Vector3) -> Quaternion:
	var axes := rig.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	return axes.inverse()*Quaternion.from_euler(angles*(PI/180.0))*axes

static func _hurt(rig: Skeleton3D, source: Animation, moving: bool) -> Animation:
	var clip := source.duplicate() as Animation
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var joint := clip.track_get_path(track).get_subname(0)
		if joint not in [&"spine",&"chest",&"neck",&"head"]:
			continue
		var bone := rig.find_bone(joint)
		for k in clip.track_get_key_count(track):
			var phase := TAU*clip.track_get_key_time(track,k)/clip.length
			# Einseitiges Entlasten beim Auftreten, im Stand schweres Atmen.
			var load_side := pow(maxf(0.0,cos(phase)),2.0) if moving else 0.5+0.5*sin(phase)
			var angle := Vector3(9+9*load_side, -6, 6+7*load_side)
			match joint:
				&"chest": angle = Vector3(3*load_side, 4, -3)
				&"neck": angle = Vector3(-5,0,-4)
				&"head": angle = Vector3(5+4*load_side,8,-2)
			var q: Quaternion = clip.track_get_key_value(track,k)
			clip.track_set_key_value(track,k,(q*_rotate(rig,bone,angle)).normalized())
	return clip

static func _dive(rig: Skeleton3D, low: Animation, aim: Animation) -> Animation:
	var clip := Animation.new()
	clip.length = 1.6
	# Erst Knie beugen, dann auf den Unterarmen abfangen. Der Brustkorb
	# kommt vor dem Becken hoch, der hintere Fuß wird wieder untergesetzt.
	var times := [0.0,0.15,0.31,0.43,0.56,0.98,1.15,1.36,1.6]
	var weights := [0.0,0.24,0.80,1.0,1.0,1.0,0.91,0.38,0.0]
	var heights := [0.62,0.53,0.36,0.19,0.215,0.22,0.26,0.47,0.60]
	var shifts := [0.0,0.11,0.27,0.35,0.37,0.36,0.32,0.16,0.0]
	for i in low.get_track_count():
		var path := low.track_get_path(i)
		var joint := path.get_subname(0)
		var bone := rig.find_bone(joint)
		var kind := low.track_get_type(i)
		if kind == Animation.TYPE_POSITION_3D and joint == &"root":
			var root := clip.add_track(kind)
			clip.track_set_path(root,path)
			for k in times.size():
				clip.position_track_insert_key(root,times[k],Vector3(0,heights[k],shifts[k]))
		if kind != Animation.TYPE_ROTATION_3D or bone < 0:
			continue
		var track := clip.add_track(kind)
		clip.track_set_path(track,path)
		var crouch := low.rotation_track_interpolate(i,0.0)
		var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		var aimed := aim.find_track(path,kind)
		var brace := aim.rotation_track_interpolate(aimed,0.0) if aimed >= 0 else crouch
		for k in times.size():
			var lift := 1.0 if k==6 else (0.25 if k==4 else 0.0)
			var angle := Vector3.ZERO
			var base := rest
			match joint:
				&"root": angle = Vector3(85,0,0)
				&"spine": angle = Vector3(-7-11*lift,0,0)
				&"chest": angle = Vector3(-4,0,-3)
				&"neck": angle = Vector3(-29,0,0)
				&"head": angle = Vector3(-29 if k!=3 else -15,6,0)
				&"thigh.L": angle = Vector3(-9,-16,-7)
				&"thigh.R": angle = Vector3(-4,4,4)
				&"shin.L": angle = Vector3(24,18,0)
				&"shin.R": angle = Vector3(12,-5,0)
				&"foot.L",&"foot.R": angle = Vector3(-49,0,0)
				&"upperarm.L",&"upperarm.R":
					base = brace
					angle = Vector3(-52+11*lift,0,0)
				_: base = brace
			var prone := (rest*_rotate(rig,bone,angle)*rest.inverse()*base).normalized()
			clip.rotation_track_insert_key(track,times[k],crouch.slerp(prone,weights[k]))
	return clip
