extends "res://tools/graphics_smoke.gd"
## Lastwechsel, Kettenkontakt, Rückstoßrichtungen und die Trennung von
## sichtbarer Mündung und Flugzeit für alle sechs Panzer.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const DT := 1.0/60.0

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	view(at+Vector3.UP,13.0,1.92,-18.0)
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	var peaks := {}
	for id in VEHICLES:
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at)
		u.visible = true
		var hull = u.model.hull_motion
		var t = u.model.get("track_visual",u.model.get("track_belt"))
		check(hull.is_ancestor_of(u.turret) and hull.is_ancestor_of(u.model.field_drive.engine),id+" Wanne und Turm")
		check(not hull.is_ancestor_of(t) and t.get_parent()==u.body,id+" unabhängiges Laufwerk")
		for panel in u.model.panels:
			check(hull.is_ancestor_of(panel),id+" Schürzen")
		if id=="west_tank":
			u.upgrades.append("west_up_armor")
			load("res://scripts/upgrade_visuals.gd").show_on(u)
			check(hull.has_node("Up_west_up_armor"),id+" Zusatzpanzerung")
		_drive(id,u,hull,t)
		_damping(id,hull)
		peaks[id] = _shots(id,u,hull)
		print("LAST ",id," Rückstoß ° ",snappedf(rad_to_deg(peaks[id]),0.01)," Fehler ",errors)
		game.remove_object(u)
		u.queue_free()
		await process_frame
	check(peaks.west_laser<peaks.red_flame and peaks.red_flame<peaks.west_tank*0.25,"Abgestufte Waffenimpulse")
	check(peaks.shadow_tank>peaks.red_heavy,"Leichte Wanne reagiert stärker auf einen Einzelschuss")
	print("WANNENTEST Gesamtfehler ",errors)
	quit(1 if errors else 0)

func _drive(id: String,u,h,t) -> void:
	var fixed: Transform3D = t.global_transform
	var aim: Vector3 = u.aim_point()
	var front := Vector3(0,0.6,1.6)
	var speed: float = u.def.speed
	u.speed_now = speed
	for i in 9:
		u._animate_chassis(DT)
	check((h.transform*front).y>front.y+0.026,id+" Bug hebt sich beim Anfahren")
	for i in 90:
		h.step(speed,0,DT,false)
	check(absf(h.motion.x)<0.002,id+" ruhige Geradeausfahrt")
	u.speed_now = 0.0
	for i in 9:
		u._animate_chassis(DT)
	check((h.transform*front).y<front.y-0.027,id+" Bug taucht beim Bremsen ein")
	check(t.global_transform.is_equal_approx(fixed) and u.aim_point()==aim,id+" Laufwerk und Zielpunkt")
	check(h.is_ancestor_of(u.model.barrel) and u.muzzle_pos().is_equal_approx(u.model.barrel.global_position),id+" Mündung beim Bremsen")
	for direction in [-1,1]:
		h.restore({},speed,0.0)
		for i in range(1,21):
			h.step(speed,direction*i*DT,DT,false)
		check(h.motion.z*direction>0.015,id+" Kurvenaußenseite")
	h.restore({},0,PI-0.01)
	h.step(0,-PI+0.01,DT,false)
	check(h.motion==Vector3.ZERO,id+" Drehen im Stand")
	# Die vordere rechte Laufrolle fährt auf eine Kuppe.
	var r = t.springs[1]
	var ridge := preload("res://tools/suspension_check.gd").Ridge.new()
	ridge.at = Vector3(r.x,0,r.stations[-1])
	for i in 14:
		for spring in t.springs:
			spring.step(Transform3D.IDENTITY,ridge,DT)
		h.step(0,0,DT,true)
	check(h.motion.x<0 and h.motion.z>0 and h.motion.y>0,id+" Bodenwelle rechts vorne")
	# Vollbremsung in der Kurve mit gleichzeitigem Schuss am Hang.
	h.restore({},speed,0.0)
	for i in range(1,13):
		h.step(speed,i*0.03,DT,true)
	h.kick(PI*0.75,0.17)
	for i in 30:
		h.step(0.0,0.36,DT,true)
		var corner: Vector3 = h.transform*Vector3(1.4,0.5,-2.0)
		check(absf(corner.y-0.5)<0.207,id+" begrenzter Federweg")
	h.restore({},0,0)
	h.step(0,0,DT,false)
	check(h.motion==Vector3.ZERO,id+" keine veralteten Bodenwerte in der Ferne")

func _damping(id: String,h) -> void:
	var poses := []
	for hz in [30,60,120]:
		h.restore({},0,0)
		h.kick(0.61,0.08)
		for i in int(hz*0.2):
			h.step(0,0,1.0/hz,false)
		poses.append(h.motion)
	check(poses[0].distance_to(poses[1])<0.0001 and poses[0].distance_to(poses[2])<0.0001,id+" Schrittweite")
	var state: Dictionary = h.snapshot()
	h.step(0,0,DT,false)
	var next: Transform3D = h.transform
	h.restore(state,0,0)
	h.step(0,0,DT,false)
	check(h.transform.is_equal_approx(next),id+" Fortsetzung nach Wiederherstellung")
	for tick in 180:
		h.step(0,0,DT,false)
	check(h.transform.is_equal_approx(Transform3D.IDENTITY),id+" Schwingung abgeklungen")

func _shots(id: String,u,h) -> float:
	var peak := 0.0
	for yaw in [0.0,PI,PI/2,-PI/2]:
		h.restore({},0,0)
		u.turret.rotation.y = yaw
		var neutral: Vector3 = u.turret.global_transform*u.model.get("range_origin",u.muzzle_local)
		u._recoil()
		for i in 7:
			h.step(0,0,DT,false)
		var torque := Vector2(-h.motion.x,h.motion.z)
		check(torque.normalized().dot(Vector2(cos(yaw),sin(yaw)))>0.999,id+" Rückstoßrichtung")
		check(h.range_origin(u).is_equal_approx(neutral),id+" fester Bezugspunkt")
		peak = maxf(peak,torque.length())
	if u.weapon.type=="shell":
		var target: Vector3 = u.position+u.turret.global_basis.z.normalized()*16.0
		var shell = load("res://scripts/projectile.gd")
		var anchor: Vector3 = h.range_origin(u)
		u._fire_at(target)
		for k in u.weapon.burst:
			var before: int = game.fx_root.get_child_count()
			var muzzle: Vector3 = u.muzzle_pos(k==1)
			u._do_burst(0.16)
			var found := false
			for i in range(before,game.fx_root.get_child_count()):
				var child = game.fx_root.get_child(i)
				if child.get_script()==shell:
					check(child.start.is_equal_approx(muzzle),id+" Granate an der sichtbaren Mündung")
					check(is_equal_approx(child.dur,anchor.distance_to(child.tpos)/70.0),id+" Flugzeit")
					found = true
					child.queue_free()
			check(found,id+" Granate")
			h.step(0,0,0.16,false)
	return peak
