extends "res://tools/graphics_smoke.gd"
## --bild
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	prefix = current_scene.args.get("prefix",prefix)
	var hud = game.hud
	var summary := Label.new()
	hud._open_map_dialog(summary)
	var next: Button
	for btn in hud._map_layer.find_children("*","Button",true,false):
		if btn.text.begins_with("Neue Karten"):
			next = btn
			break
	for i in 13:
		next.pressed.emit()
		var id := 44 + i%12
		check(hud._cfg.map.name == load("res://scripts/maps.gd").preset(id).name,"Kartenauswahl %d" % id)
		if i==0 or i==8:
			for f in 6:
				await process_frame
			await shot("karte%d"%id)
	for btn in hud._map_layer.find_children("*","Button",true,false):
		if btn.text=="Fertig":
			btn.pressed.emit()
			break
	summary.free()
	print("KARTENAUSWAHL Fehler ",errors)
	quit(errors)
