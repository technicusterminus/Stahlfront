extends SceneTree
# Bake the Effekseer simulation into a stock Godot texture for all platforms.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.transparent_bg = true
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	camera.position = Vector3(0,0.6,10)
	root.add_child(camera)
	var effect := EffekseerEffect.new()
	effect.import("res://grit.efkefc",true)
	effect.scale = 1.0
	# Effekseer postpones GPU setup for unbound editor imports.
	effect.take_over_path("res://grit.res")
	var emitter := EffekseerEmitter3D.new()
	emitter.autoplay = false
	emitter.effect = effect
	root.add_child(emitter)
	await process_frame
	emitter.play()
	var atlas := Image.create_empty(1024,1024,false,Image.FORMAT_RGBA8)
	var active := 0
	for frame in 48:
		await process_frame
		await RenderingServer.frame_post_draw
		if frame%3==1:
			var tile := root.get_texture().get_image()
			var used := tile.get_used_rect()
			if used.has_area() and used.size.x<256:
				active += 1
			tile.convert(Image.FORMAT_RGBA8)
			atlas.blit_rect(tile,Rect2i(0,0,256,256),Vector2i((frame/3)%4,frame/12)*256)
	print("Effekseer frames with particles ",active)
	if active<9:
		quit(1)
		return
	quit(0 if atlas.save_png("res://grit.png")==OK else 1)
