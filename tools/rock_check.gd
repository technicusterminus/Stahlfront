extends "res://tools/graphics_smoke.gd"
## Kontrollierte Wurfprobe über dem trockenen Startplateau. Auch ohne Renderer.
func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.spectator = true
	var t = game.terrain
	var start: Vector2 = current_scene.starts_all[0]
	var pos := Vector3(start.x,t.height_at(start.x,start.y),start.y)
	var field = load("res://scripts/rock_field.gd").new()
	t.add_child(field)
	var burst = load("res://scripts/rock_fall.gd").new()
	field.add_child(burst)
	var engine := str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	check(engine=="Jolt Physics","Jolt aktiv")
	var before: int = game.rng.state
	var ground: int = hash(t.heights)
	burst.launch(field,t,pos,Vector3(0.6,0.8,0),1.25,0)
	var first: Vector3 = burst.bodies[0].position
	var top := 0.0
	for i in 150:
		await physics_frame
		top = maxf(top,burst.bodies[0].position.y-first.y)
		if i==10:
			check(burst.spray.visible and burst.spray.frame>=2,"Effekseer-Bildfolge läuft")
	var rest: float = burst.bodies[0].position.y
	print(engine," Kontakte ",burst.contacts," Höhe ",top," Anfang/Ende ",first.y," ",rest)
	check(top>0.1 and burst.contacts>0,"Flug und Bodenberührung")
	check(rest>=pos.y-0.1 and rest<pos.y+0.65,"Landung auf dem Startplateau")
	check(not burst.spray.visible,"Effekt abgeklungen")
	check(ground==hash(t.heights) and before==game.rng.state,"Keine Änderung der Spielwelt durch Trümmer")
	for i in 130:
		await physics_frame
	check(not is_instance_valid(burst),"Nach 4,5 Sekunden freigegeben")
	print("FELS Fehler ",errors)
	quit(1 if errors else 0)
