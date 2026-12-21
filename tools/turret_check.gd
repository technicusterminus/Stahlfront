extends "res://tools/graphics_smoke.gd"
## Echte Salven und Rücklauf. Die Tests erzwingen keine Eingabe am Arbeitsplatz.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const Finish = preload("res://scripts/art_surfaces.gd")

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		var pid: int = owners[id.get_slice("_",0)]
		var u = game.spawn_unit(id,pid,at)
		var other = game.spawn_unit(id,pid,at+Vector3.RIGHT*8)
		u.heading = 0.76
		u._animate(0.03)
		u.visible = true
		var engine := u.body.find_child("PowerPack",true,false) as MeshInstance3D
		var gear := u.turret.find_child("TurretGear",true,false) as MeshInstance3D
		var gun := u.model.get("barrel") as MeshInstance3D
		var twin: bool = id=="red_heavy"
		check(engine!=null and gear!=null and gun!=null,id+" Baugruppen")
		check(twin==u.model.has("second_barrel"),id+" Anzahl der Rohre")
		if not engine or not gear or not gun:
			quit(1)
			return
		var triangles := 0
		for part in [engine,gear,gun]:
			var copy := other.body.find_child(part.name,true,false) as MeshInstance3D
			check(copy!=null and copy.mesh==part.mesh,id+" gemeinsam genutztes Netz")
			check(part.get_aabb().has_volume(),id+" Volumen")
			if Finish.active():
				check(part.material_override!=null,id+" Material")
			triangles += int(part.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3)
		check(gun.visible and u.turret.is_ancestor_of(gun),id+" Rohr am Turm")
		check(absf(gun.get_aabb().end.z)<0.001,id+" Rohrende am Schusspunkt")
		var fixed: Transform3D = engine.global_transform
		var relative: Transform3D = gear.transform
		for yaw in [0.0,1.15,-2.62,PI]:
			u.turret.rotation.y = yaw
			check(engine.global_transform.is_equal_approx(fixed),id+" Motor sitzt auf Wanne")
			check(gear.global_transform.is_equal_approx(u.turret.global_transform*relative),id+" Aufbau folgt Turm")
			check(gun.global_position.is_equal_approx(u.muzzle_pos()),id+" Hauptmündung")
			if twin:
				check(u.model.second_barrel.global_position.is_equal_approx(u.muzzle_pos(true)),id+" zweite Mündung")
		u.turret.rotation.y = 0.82
		_salvo(u,twin)
		check(other.model.barrel.position.is_equal_approx(other.muzzle_local),id+" unabhängiger Rückstoß")
		print("TURMTEST ",id," Dreiecke ",triangles," Fehler bisher ",errors)
		for unit in [other,u]:
			game.remove_object(unit)
			unit.queue_free()
		await process_frame
	print("TURMTEST Gesamtfehler ",errors)
	quit(1 if errors else 0)

func _salvo(u,twin: bool) -> void:
	var projectile_script = load("res://scripts/projectile.gd")
	var id: String = u.def.id
	var goal: Vector3 = u.position+u.turret.global_basis.z.normalized()*16.0
	var rest: Vector3 = u.model.barrel.position
	var right: Vector3 = u.model.second_barrel.position if twin else Vector3.ZERO
	var shots := 2 if twin else 1
	var tweens := []
	u._fire_at(goal)
	for i in shots:
		var tube: MeshInstance3D = u.model.barrel if i==0 else u.model.second_barrel
		var origin := tube.global_position
		var target_pos: Vector3 = u.burst_pos
		var before: int = game.fx_root.get_child_count()
		u._do_burst(0.16)
		if u.weapon.type=="shell":
			var count := 0
			for j in range(before,game.fx_root.get_child_count()):
				var node: Node = game.fx_root.get_child(j)
				if node.get_script()==projectile_script:
					count += 1
					check(node.start.is_equal_approx(origin),id+" Geschossursprung")
					var anchor: Vector3 = u.turret.global_transform*Vector3(0,-1.6,0.3) if twin else origin
					check(is_equal_approx(node.dur,maxf(0.05,anchor.distance_to(target_pos)/70.0)),id+" Flugdauer")
					check(node.tpos.is_equal_approx(target_pos),id+" Zielpunkt")
					node.queue_free()
			check(count==1,id+" Geschosszahl")
		var tw: Tween = tube.get_meta("recoil")
		tw.pause()
		tw.custom_step(0.05)
		tweens.append(tw)
		check(tube.position.z<(right.z if i else rest.z)-0.02,id+" Rücklauf")
		if twin and not i:
			check(u.model.second_barrel.position==right,id+" zweites Rohr in Ruhe")
		if twin and i==1:
			check(u.model.barrel.position.z<rest.z,id+" unabhängige Rückläufe")
	check(u.burst_left==0,id+" Salve beendet")
	for tw in tweens:
		tw.custom_step(0.35)
	check(u.model.barrel.position.is_equal_approx(rest),id+" Rohr wieder vorn")
	if twin:
		check(u.model.second_barrel.position.is_equal_approx(right),id+" zweites Rohr wieder vorn")
