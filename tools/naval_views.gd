extends "res://tools/furrow_views.gd"
## Binnensee (59) und Zwei Furten (57). Dieselben Befehle und Kamerabahnen
## für beide Spielversionen, eine Sekunde entspricht 20 Einzelbildern.
func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.daynight.configure(15.6,0.0)
	game.rng.seed = 41
	game.spectator = true
	game.time = 10.0
	game.rain = 0.0
	game.set_rain(0.0)
	prefix = String(current_scene.args.get("prefix","see_"))
	still = current_scene.args.has("still")
	var river: bool = current_scene.map_spec.name=="Zwei Furten"
	check(river or current_scene.map_spec.name=="Binnensee","--map=57 oder --map=59")
	var base := Vector3(0,game.terrain.WATER_Y,0)
	var pid: int = game.add_player("red" if river else "west",false,base).id
	var dir := Vector3(1,0,1).normalized() if river else Vector3.BACK
	var u = game.spawn_unit("red_gunboat" if river else "west_corvette",pid,base-19.0*dir)
	u.heading = atan2(dir.x,dir.z)
	u.rotation.y = u.heading
	u.visible = true
	var id := "river" if river else "wake"
	var file := _open_clip(prefix+id) if not still else null
	var initial: Vector3 = u.position
	for i in range(-23,LENGTH):
		var angle := 0.0 if river else 0.70*smoothstep(0,53,i)
		_move(u,dir.rotated(Vector3.UP,angle)*u.def.speed)
		if river:
			view(u.position-dir*2.7+Vector3.UP*0.42,24.5,2.01,-32)
		else:
			view(u.position-Vector3(sin(u.heading),0,cos(u.heading))*3.6+Vector3.UP*0.52,25.0,2.06+0.006*i,-29)
		await process_frame
		if i>=0:
			await _shoot(file,id,i)
	_close(file)
	print("FAHRT ",id," ",initial," -> ",u.position," Rumpf ",u.model.get("foot")," Fehler ",errors)
	check(u.position.distance_to(initial)>30.0,"Fahrt auf Wasser")
	if not river:
		game.remove_object(u)
		u.queue_free()
		await process_frame
		await _impact(base)
	quit(1 if errors else 0)

func _move(u,velocity: Vector3) -> void:
	for tick in 3:
		game.time += STEP
		game.refresh_unit_index(STEP)
		u.want = velocity
		u._integrate(STEP)
		u._animate(STEP)

func _impact(at: Vector3) -> void:
	var fx = load("res://scripts/fx.gd")
	var pid: int = game.add_player("shadow",false,at).id
	var u = game.spawn_unit("shadow_frigate",pid,at+Vector3(-7,0,-13))
	u.heading = 0
	u.visible = true
	var file := _open_clip(prefix+"impact") if not still else null
	for i in range(-10,LENGTH):
		_move(u,Vector3.BACK*5.2)
		if i==7:
			fx.explosion(at,1.7)
		view(at+Vector3(-2,2.06,0),23.6,1.27+0.002*i,-16.0)
		await process_frame
		if i>=0:
			await _shoot(file,"impact",i)
	_close(file)
	print("EINSCHLAG ",at," Fregatte ",u.position," Fehler ",errors)
