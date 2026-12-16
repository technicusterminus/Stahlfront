extends "res://tools/graphics_smoke.gd"
## --map=48 --bild --fullfx --prefix=model_
func capture(id: String, at: Vector3, distance: float, yaw: float, pitch: float) -> void:
	view(at,distance,yaw,pitch)
	for frame in 10:
		await process_frame
	await shot(id)
	print("MODELL ",id)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(14.0,0)
	game.rng.seed = 41
	prefix = current_scene.args.get("prefix",prefix)
	for i in 3:
		var f: String = ["west","red","shadow"][i]
		var start: Vector2 = current_scene.starts_all[i]
		var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
		var at: Vector3 = game.cell_center(cell)
		var pid: int = game.add_player(f,false,at).id
		var hq = game.spawn_building(f+"_hq",pid,cell,true)
		await capture(f+"_hq",hq.position+Vector3.UP*3,20,0.56,-22)
		for role in ["harv","tank","inf"]:
			var u = game.spawn_unit(f+"_"+role,pid,at+Vector3(0,0,10))
			u.body.rotation.y = -0.23
			var foot: bool = role=="inf"
			await capture(f+"_"+role,u.position+Vector3.UP*(1.04 if foot else 1.16),
				4.25 if foot else 11.5,0.29 if foot else 0.52,-8 if foot else -17)
			game.remove_object(u)
			u.queue_free()
			await process_frame
	quit(errors)
