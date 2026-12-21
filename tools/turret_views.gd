extends "res://tools/graphics_smoke.gd"
## Zwei feste Perspektiven pro Modell. Der zweite Blick zeigt das Motordeck.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	game.spectator = true
	game.time = 10.0
	prefix = String(current_scene.args.get("prefix","turm_"))
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	for id in VEHICLES:
		seed(104)
		var u = game.spawn_unit(id,owners[id.get_slice("_",0)],at)
		u._animate(0.03)
		var span: float = u.body.scale.x * (1.21 if id=="red_heavy" else (0.85 if id=="shadow_tank" else 1.0))
		var y: float = u.body.scale.x*(1.71 if id=="red_heavy" else 1.36)
		view(at+Vector3(0,y,0.61*span),8.65*span,0.70,-17)
		for frame in 12:
			await process_frame
		await shot(id+"_front")
		view(at+Vector3(0,y,-1.03*span),6.75*span,2.52,-32)
		for frame in 8:
			await process_frame
		await shot(id+"_rear")
		game.remove_object(u)
		u.queue_free()
		await process_frame
	print("TURM Ansicht ",VEHICLES.size()," Fahrzeuge, Fehler ",errors)
	quit(1 if errors else 0)
