extends SceneTree
## Vulkan, --autostart --seed=41 --map=41 --faction=west --opponent=red --aiseed=41
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	while not game.running or game.time < 5.0:
		await process_frame
	var start := Time.get_ticks_usec()
	var last := start
	var frames := PackedFloat64Array()
	var window := PackedFloat64Array()
	var index := 1
	while last-start < 30000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var ms := (now-last)/1000.0
		last = now
		window.append(ms)
		if now-start>=10000000:
			frames.append(ms)
		if now-start >= index*5000000:
			window.sort()
			print("INTERVALL ",index," Median ms ",window[window.size()/2]," p95 ",window[int(window.size()*0.95)]," Größe ",root.size," Skalierung ",root.scaling_3d_scale," Einheiten ",game.units.size())
			window.clear()
			index += 1
	frames.sort()
	print("START Median ms ",frames[frames.size()/2]," p95 ",frames[int(frames.size()*0.95)]," FPS ",1000.0/frames[frames.size()/2]," Bilder ",frames.size())
	quit()
