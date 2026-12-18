extends "res://tools/graphics_smoke.gd"
## Alle Baumarten und Sträucher nebeneinander, nah und aus Spielhöhe.
##   tools/godot_still.ps1 -Skript res://tools/tree_gallery.gd -Argumente "--bild --seed=41 --prefix=baum_"
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	prefix = String(current_scene.args.get("prefix","baum_"))
	game.daynight.configure(float(current_scene.args.get("uhr","15")),0.0)
	var start: Vector2 = current_scene.starts_all.front()
	var origin: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	game.add_player("west",false,origin)
	var builder = load("res://scripts/tree_builder.gd")
	var leaf = builder.leaf_material()
	var families: Array = builder.BARK.keys()
	var triangles := {}
	for i in families.size():
		for variant in 2:
			var began := Time.get_ticks_usec()
			var pair: Array = builder.tree(families[i],variant)
			var took := (Time.get_ticks_usec()-began)/1000.0
			var at := origin+Vector3((i-3.5)*5.4,0,-5.5*variant)
			at.y = game.terrain.height_at(at.x,at.z)
			for part in 2:
				if pair[part] == null:
					continue
				var node := MeshInstance3D.new()
				node.mesh = pair[part]
				node.material_override = leaf if part else builder.bark_material(families[i])
				game.terrain.add_child(node)
				node.position = at
				var count: int = pair[part].surface_get_array_index_len(0)/3
				check(count > 20, families[i]+" Dreiecke")
				triangles[families[i]+(" Laub" if part else " Holz")] = count
			print("BAUM ",families[i]," ",variant," ms ",snappedf(took,0.1)," Höhe ",snappedf(pair[0].get_aabb().end.y,0.1))
	print("DREIECKE ",triangles)
	for i in 5:
		var bush := MeshInstance3D.new()
		bush.mesh = builder.shrub(i)
		bush.material_override = leaf
		game.terrain.add_child(bush)
		bush.position = origin+Vector3((i-2)*3.0,0,5.0)
		bush.position.y = game.terrain.height_at(bush.position.x,bush.position.z)
	for spot in [["links",-10.5,15.0,-16.0],["rechts",10.0,15.0,-16.0],["alle",0.0,42.0,-48.0]]:
		view(origin+Vector3(spot[1],2.6,0),spot[2],0.0,spot[3])
		for frame in 10:
			await process_frame
		await shot(spot[0])
	quit(1 if errors else 0)
