extends "res://tools/graphics_smoke.gd"
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0, 0.0)
	prefix = current_scene.args.get("prefix",prefix)
	var p: Vector2 = current_scene.starts_all.front()
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,at).id
		var truck = game.spawn_unit(f+"_harv",pid,at)
		view(truck.position + Vector3.UP*1.55, 11.5, 0.78, -23)
		for frame in 6:
			await process_frame
		await shot(f+"_lkw")
		truck.hide()
	var animals = load("res://scripts/animals.gd").new()
	for kind in ["eagle","gull","duck","crow"]:
		var bird: Dictionary = animals._make_bird(kind)
		game.world.add_child(bird.node)
		bird.node.position = at + Vector3.UP*8
		bird.wl.rotation.z = -0.24
		bird.wr.rotation.z = 0.24
		view(bird.node.position, bird.node.scale.x*1.75, 0.45, -28)
		for frame in 4:
			await process_frame
		await shot(kind)
		bird.node.queue_free()
	animals.free()
	quit(errors)
