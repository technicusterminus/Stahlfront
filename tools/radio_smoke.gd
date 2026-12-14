extends SceneTree

var errors := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		errors += 1
		push_error(msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var face := preload("res://scripts/radio_expression.gd").new()
	var pic := TextureRect.new()
	root.add_child(pic)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(400,400)
	for id in face.FEATURES:
		pic.texture = load("res://models/story/%s.jpg" % id)
		face.begin(pic,id,"Achtung!")
		check(face.active and face.mood == face.URGENT,id)
		face.advance(0.2,0.9)
		check(face.jaw > 0.8,id)
		face.advance(0.4,0.0)
		check(face.jaw < 0.001,id)
	face.begin(pic,"p_orakel","Hallo?")
	check(pic.material == null,"ORAKEL")
	check(face.emotion("Geschafft!") == face.RELIEVED,"Freude")
	check(face.emotion("Wir haben sie verloren.") == face.WORRIED,"Sorge")
	check(face.emotion("Wo?") == face.QUESTION,"Frage")
	var radio = root.get_node("Audio")
	var line := "Guten Morgen, Kommandant, Vogt hier. Ich sage dir bei jedem Schritt, was als Nächstes dran ist. Vor deinem Hauptquartier steht ein Bautrupp, mit dem fangen wir an."
	pic.texture = load("res://models/story/p_vogt.jpg")
	face.begin(pic,"p_vogt",line)
	var duration: float = radio.line(line)
	check(duration > 0.0,"Aufnahme fehlt")
	var high := 0.0
	var quiet := 0
	var loud := 0
	var start := Time.get_ticks_msec()
	while radio.radio_playing() and Time.get_ticks_msec()-start < 15000:
		await process_frame
		var level: float = radio.radio_level()
		face.advance(root.get_process_delta_time(),level)
		high = maxf(high,face.jaw)
		if face.jaw < 0.1:
			quiet += 1
		if face.jaw > 0.4:
			loud += 1
	radio.stop_line()
	face.advance(0.5,radio.radio_level())
	check(loud > 0 and quiet > 0 and face.jaw < 0.001,"Sprachpegel")
	if "--bild" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		for j in 3:
			var id: String = ["p_mira","p_funke","p_asha"][j]
			pic.texture = load("res://models/story/%s.jpg" % id)
			face.begin(pic,id,["Achtung!","Geschafft!","Wo?"][j])
			pic.material = null
			await RenderingServer.frame_post_draw
			var still := root.get_texture().get_image().get_region(Rect2i(0,0,400,400))
			pic.material = face.material
			var levels := [0.0,0.45,0.95,0.4,0.12,0.7,0.3,0.9,0.75,0.32,0.0,0.0]
			for i in levels.size():
				face.advance(1.0/12.0,levels[i])
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image().get_region(Rect2i(0,0,400,400))
				var file := "%s_step%d.png" % [id,i]
				check(still.save_png("res://.godot/pose0_"+file)==OK,file)
				check(shot.save_png("res://.godot/pose2_"+file)==OK,file)
				if i == 2:
					check(shot.get_data() != still.get_data(),id+" Mimik")

	print("FUNK ",face.FEATURES.size()," Spitzenwert ",high," leise ",quiet," laut ",loud," Fehler ",errors)
	quit(1 if errors else 0)
