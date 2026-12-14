extends "res://tools/graphics_smoke.gd"
## --map=48 --bild --fullfx --prefix=stil_
func observe(id: String, p: Vector3, dist: float, yaw: float, pitch: float, hour: float) -> void:
	game.daynight.configure(hour,0)
	view(p,dist,yaw,pitch)
	for i in 24:
		await process_frame
	await shot(id)
	var samples := PackedFloat64Array()
	var time := Time.get_ticks_usec()
	for i in 120:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now-time)*0.001)
		time = now
	samples.sort()
	print("BILD ",id," Median ",samples[60]," p95 ",samples[114]," ms")

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.rng.seed = 41
	prefix = current_scene.args.get("prefix",prefix)
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
		var at: Vector3 = game.cell_center(cell)
		var pid: int = game.add_player(f,false,at).id
		game.spawn_building(f+"_hq",pid,cell,true)
		game.spawn_building(f+"_barracks",pid,cell+Vector2i(8,-3),true)
		game.spawn_building(f+"_supply",pid,cell+Vector2i(-8,-4),true)
		game.spawn_unit(f+"_harv",pid,at+Vector3(6,0,9))
		for x in 5:
			game.spawn_unit(f+"_inf",pid,at+Vector3(-5+x*1.45,0,8))
		await observe(f+"_camp",at,48,0.21,-38,10.5)
		if i==0:
			await observe("detail",at+Vector3(3,1.5,8),16,0.52,-20,15)
	var shore := Vector3(-current_scene.starts_all[0].x*0.5,0,-current_scene.starts_all[0].y*0.5)
	await observe("fjord",shore,87,0.61,-46,12)
	await observe("dusk",shore,65,0.38,-25,17.4)
	quit(errors)
