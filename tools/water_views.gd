extends "res://tools/furrow_views.gd"
## Zwei verbundene Mulden am Testhang und eine zweite Fahrt durch echte Kettenspuren.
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
	game.daynight.configure(15.5,0.0)
	game.rng.seed = 41
	game.spectator = true
	game.time = 10.0
	game.rain = 0.94
	game.set_rain(game.rain)
	current_scene.get_node("Weather").hide()
	prefix = String(current_scene.args.get("prefix","wasser_"))
	still = current_scene.args.has("still")
	var p: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	var pid: int = game.add_player("west",false,at).id
	var pos := at+Vector3(0,0,-9)
	var lead = _tank(pid,pos)
	view(at,12.0,2.55,-24)
	for i in 92:
		_advance(lead,4.2)
		if i%6==0:
			await process_frame
	game.remove_object(lead)
	lead.queue_free()
	await process_frame
	var t = game.terrain
	var start := Vector2(at.x+12,at.z-3)
	_incline(t,start)
	var end := start+Vector2(0.35,6.0)
	t.furrows.cut(t,start-Vector2(0.8,0.2),start+Vector2(0.6,0.22),2.65,0.26,true)
	for i in 288:
		game.time += 0.1
		game.refresh_unit_index(0.1)
	game.rain = 0.0
	game.set_rain(0.0)
	t.furrows.cut(t,end-Vector2(0.4,0.18),end+Vector2(0.74,0.07),1.85,0.15,true)
	var joint := start+Vector2(0.65,3.55)
	t.furrows.cut(t,start,joint,0.67,0.14,true)
	t.furrows.cut(t,joint,end,0.65,0.15,true)
	var file := _open_clip(prefix+"flow") if not still else null
	for i in range(-5,LENGTH):
		if i>=0:
			game.time += 0.15
			game.refresh_unit_index(0.15)
		t.battle.advance(game.time+1.0)
		view(at+Vector3(12.1,0.03,0),10.4,1.31+maxf(i,0.0)*0.003,-34)
		await process_frame
		if i>=0:
			await _shoot(file,"flow",i)
		if i in [0,22,44,71]:
			print("HANG ",i," ",t.furrows.sample(start.x,start.y)," ",t.furrows.sample(joint.x,joint.y)," ",t.furrows.sample(end.x,end.y))
	_close(file)
	game.rain = 0.94
	game.set_rain(game.rain)
	var rear = _tank(pid,pos)
	file = _open_clip(prefix+"splash") if not still else null
	for i in range(-10,LENGTH):
		_advance(rear,4.2 if i>=0 else 0.0)
		view(rear.position+Vector3(0,0.63,1.15),9.35,0.83,-14)
		await process_frame
		if i>=0:
			await _shoot(file,"splash",i)
	_close(file)
	print("WASSER Fahrt ",rear.position-pos," Fehler ",errors)
	quit(1 if errors else 0)

func _incline(t,start: Vector2) -> void:
	# Dasselbe Gefälle für Fahrphysik und Gelände, mit flachem Übergang am Rand.
	var tex: ImageTexture = t.furrows.surface._base
	var img := tex.get_image()
	var center := Vector2i(start+Vector2.ONE*game.HALF)+Vector2i(0,3)
	for z in range(-7,8):
		for x in range(-5,6):
			var p := center+Vector2i(x,z)
			var j: int = p.y*t.N+p.x
			var w := (1.0-smoothstep(3,5,absf(x)))*(1.0-smoothstep(5,7,absf(z)))
			t.heights[j] -= 0.058*z*w
			var c := img.get_pixelv(p)
			c.r = t.heights[j]
			img.set_pixelv(p,c)
			t.furrows.surface.mark(p.x*4,p.y*4)
	tex.update(img)
