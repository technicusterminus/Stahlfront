extends "res://tools/fieldwork_motion.gd"
## Zwei Fahrten in derselben Spur auf Kreuzsee. Das Füllen im Regen läuft im Zeitraffer.
const STEP := DT/3.0
const LENGTH := 72
var still := false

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
	prefix = String(current_scene.args.get("prefix","furchen_"))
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
	var stop: Vector3 = lead.position
	var file := _open_clip(prefix+"rain") if not still else null
	for i in range(-4,LENGTH):
		if i>=0:
			game.time += 0.40
			game.refresh_unit_index(0.40)
		view(stop+Vector3(0,0.15,-4.55),8.9,2.54+0.29*maxf(0.0,i)/LENGTH,-27)
		await process_frame
		if i>=0:
			await _shoot(file,"rain",i)
	_close(file)
	game.remove_object(lead)
	lead.queue_free()
	await process_frame
	var rear = _tank(pid,pos)
	var low := 0.0
	var slow := 4.2
	file = _open_clip(prefix+"follow") if not still else null
	for i in range(-10,LENGTH):
		_advance(rear,4.2 if i>=0 else 0.0)
		if i>=0:
			low = minf(low,rear.body.position.y)
			slow = minf(slow,rear.speed_now)
		view(rear.position+Vector3(0,0.63,1.15),10.75,0.95,-18)
		await process_frame
		if i>=0:
			await _shoot(file,"follow",i)
	_close(file)
	print("FURCHE Vorfahrt ",stop-pos," Nachfahrt ",rear.position-pos," Absenkung ",low," Tempo ",slow," Fehler ",errors)
	quit(1 if errors else 0)

func _tank(pid: int,pos: Vector3):
	seed(134)
	var u = game.spawn_unit("west_tank",pid,pos)
	u.heading = 0.0
	u.rotation.y = 0.0
	u.visible = true
	return u

func _advance(u,speed: float) -> void:
	for tick in 3:
		game.time += STEP
		game.refresh_unit_index(STEP)
		u.want = Vector3.BACK*speed
		u._integrate(STEP)
		u._animate(STEP)

func _shoot(file: FileAccess,id: String,i: int) -> void:
	var save := i in [0,22,44,71]
	if file==null and not save:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if save:
		var frame := img.duplicate() as Image
		frame.resize(1100,647,Image.INTERPOLATE_LANCZOS)
		check(frame.save_png("res://.godot/%s%s_%d.png" % [prefix,id,i])==OK,id)
	if file!=null:
		img.resize(WIDTH,HEIGHT,Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		_write_frame(file,img)

func _close(file: FileAccess) -> void:
	if file!=null:
		var bytes := file.get_position()
		file.seek(4)
		file.store_32(bytes-8)
		file.close()
