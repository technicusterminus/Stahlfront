extends "res://tools/graphics_smoke.gd"
## Echte Treffer auf beide Flanken. Mit Grafik zusätzlich die tatsächliche
## Auslenkung der Kettenglieder und die Materialparameter prüfen.
const VEHICLES := ["west_tank","west_laser","red_tank","red_heavy","red_flame","shadow_tank"]

func _links(u, side: int) -> Array[Transform3D]:
	var falke: bool = u.model.has("track_visual")
	var mm: MultiMesh = u.model.track_visual._tracks if falke else u.model.track_belt._sides[side].mm
	var count := mm.instance_count >> 1 if falke else mm.instance_count
	var first := side*count if falke else 0
	var result: Array[Transform3D] = []
	for i in count:
		result.append(mm.get_instance_transform(first+i))
	return result

func _check_stage(u, side: int, expected: int, rest: Array) -> void:
	var track = u.model.get("track_visual",u.model.get("track_belt"))
	var label := "%s Seite %d Stufe %d" % [u.def.id,side,expected]
	check(track.damage_stage == expected and u._damage_stage == expected,label+" Schaden")
	check(expected == 0 or track.damage_side == side,label+" Trefferseite")
	check(u._damage_fx.size() == expected,label+" Rauch und Feuer")
	if DisplayServer.get_name() == "headless":
		return
	for i in 2:
		var active := i == side and expected > 0
		var links := _links(u,i)
		var offset := 0.0
		for k in links.size():
			var base: Transform3D = rest[i][k]
			if not active:
				check(links[k].is_equal_approx(base),label+" intakte Kette")
			offset = maxf(offset,(links[k].origin.x-base.origin.x)*(-1 if i==0 else 1))
		if active:
			check(offset > (0.50 if expected == 2 else 0.12),label+" Auslenkung")
		if preload("res://scripts/art_surfaces.gd").active():
			var scar = u.model.panels[i].get_instance_shader_parameter("battle_scars")
			check(scar == (expected*0.5 if active else 0.0),label+" Schürze")

func _check_motion(u,side: int) -> void:
	var broken := _links(u,side)
	var other := _links(u,1-side)
	var travel := 0.057
	for distance in [travel,-travel]:
		if u.model.has("track_visual"):
			u.model.track_visual.advance(0.06,distance,true)
		else:
			u.model.track_belt.advance(distance,u.heading,0.06,true)
		if distance > 0.0:
			var moving := _links(u,1-side)
			var stopped := _links(u,side)
			check(not moving[0].is_equal_approx(other[0]),u.def.id+" intakte Kette läuft")
			for i in broken.size():
				check(stopped[i].is_equal_approx(broken[i]),u.def.id+" gerissene Kette ruht")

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
		var faction: String = id.get_slice("_",0)
		var enemy := "red" if faction=="west" else "west"
		var u = game.spawn_unit(id,owners[faction],at)
		var shooter = game.spawn_unit(enemy+"_inf",owners[enemy],at+Vector3.RIGHT*5)
		u.heading = 1.87
		u._animate(0.03)
		u.shield = 0.0
		check(u.body.find_children("Welds","MeshInstance3D",true,false).size()==3,id+" Nähte")
		check(u.model.has("track_visual") or u.model.has("track_belt"),id+" Laufwerk")
		check(u.body.find_children("Pennant","MeshInstance3D",true,false).size()==1,id+" Wimpel")
		if u.def.model in ["laser_tank","flame_tank","scorpion"]:
			check(u.body.find_child("TurretFittings",true,false)!=null,id+" Turm")
		var rest := [_links(u,0),_links(u,1)]
		for side in 2:
			shooter.position = u.position+u.basis.x*(-5 if side==0 else 5)
			u.take_damage(u.max_hp*0.56,owners[enemy],shooter)
			_check_stage(u,side,1,rest)
			shooter.position = u.position*2.0-shooter.position
			u.take_damage(u.max_hp*0.23,owners[enemy],shooter)
			_check_stage(u,side,2,rest)
			if DisplayServer.get_name() != "headless":
				_check_motion(u,side)
			u.hp = u.max_hp*0.25
			u._animate_chassis(0.05)
			_check_stage(u,side,1,rest)
			u.hp = u.max_hp*0.5
			u._animate_chassis(0.05)
			_check_stage(u,side,0,rest)
			u.hp = u.max_hp
		print("PANZER ",id," beide Seiten, Fehler bisher ",errors)
		for unit in [shooter,u]:
			game.remove_object(unit)
			unit.queue_free()
		await process_frame
	print("PANZER ",VEHICLES.size()," Typen, Gesamtfehler ",errors)
	quit(1 if errors else 0)
