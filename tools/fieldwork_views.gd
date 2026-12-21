extends "res://tools/graphics_smoke.gd"
## Derselbe Rundkurs, zwei Fahrten je Modell. Kein Eingriff in die Schmutzwerte.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const DT := 1.0/15.0

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.spectator = true
	game.time = 10.0
	prefix = String(current_scene.args.get("prefix","fahrt_"))
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		seed(104)
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at)
		u._animate(0.03)
		var span: float = u.body.scale.x * (1.21 if id=="red_heavy" else (0.85 if id=="shadow_tank" else 1.0))
		var y: float = u.body.scale.x*(1.46 if id=="red_heavy" else 1.04)
		view(at+Vector3(0,y,0.63*span),9.35*span,0.93,-13)
		for state in ["dry","mud"]:
			_drive(u,at,0.0 if state=="dry" else 0.94)
			for frame in 8:
				await process_frame
			await shot(id+"_"+state)
		if id in ["west_tank","red_heavy","shadow_tank"]:
			view(at+Vector3(0,y+0.24,-1.03*span),6.2*span,2.50,-32)
			for frame in 6:
				await process_frame
			await shot(id+"_engine")
		game.remove_object(u)
		u.queue_free()
		await process_frame
	print("FAHRT sechs Fahrzeuge, Fehler ",errors)
	quit(1 if errors else 0)

func _drive(u,at: Vector3,rain: float) -> void:
	# Beschleunigte Modellprobe ohne KI. Die Höhe und der Straßenbelag kommen
	# von der Spielkarte. Die Kamera sieht nach jeder Runde denselben Haltepunkt.
	game.rain = rain
	for step in 480:
		var a := TAU*2.0*(step+1)/480
		u.speed_now = 4.0
		u.heading = a
		var point := at+Vector3(1.0-cos(a),0,sin(a))*(4.0*DT*240.0/TAU)
		u.position = Vector3(point.x,game.terrain.ground_y(point.x,point.z),point.z)
		u._animate_chassis(DT)
	u.position = at
	u.heading = 0.0
	u.speed_now = 0.0
	for step in 30:
		u._animate_chassis(DT)
	game.rain = 0.0
	if u.model.has("field_drive"):
		print("FAHRT ",u.def.id," Regen ",rain," Belag ",u.model.field_drive.residue)
