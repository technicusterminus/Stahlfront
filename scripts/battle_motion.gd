extends RefCounted
## Dieselben Knochenbahnen speisen das Skelett und die Textur der Fernansicht.
## Alle Winkel sind relativ zur Bindepose im Modellraum (+Z ist vorn).
static func build(rig: Skeleton3D, player: AnimationPlayer) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("Dive",_dive(rig,player.get_animation("Crouch"),player.get_animation("CoverShot")))
	lib.add_animation("Wounded",_hurt(rig,player.get_animation("Crouch"),false))
	lib.add_animation("Limp",_hurt(rig,player.get_animation("Walk"),true))
	lib.add_animation("Aid",_aid(rig,player.get_animation("Crouch")))
	return lib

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
