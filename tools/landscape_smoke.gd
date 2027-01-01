extends "res://tools/graphics_smoke.gd"
## Alle Landschaften samt Vegetation, Nebel und Kartenwechsel ohne Neustart prüfen.
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var maps = load("res://scripts/maps.gd")
	var biomes = load("res://scripts/biome.gd").TABLE
	var previous
	for biome in biomes:
		if biome != "":
			var spec = maps.preset(42 if biome == "tropical" else (43 if biome == "volcanic" else 41))
			spec.biome = biome
			current_scene._build_world(spec)
		await process_frame
		await process_frame
		var t = game.terrain
		check(not is_instance_valid(previous), "Alte Karte vorhanden")
		check(t.battle != null and t.mat.get_shader_parameter("disturbance") == t.battle.texture, "Bodenmaske " + biome)
		check(t.mat.get_shader_parameter("ground_scars")==t.battle.scars.texture, "Dauerspuren "+biome)
		check(t.battle.fences.broken.is_empty() and t.battle.scars.image.is_invisible(), "Neue Karte ohne Schäden "+biome)
		check(t.spec.biome == biome, "Falsches Biom " + biome)
		var batches := 0
		for node in t.get_children():
			if node is MultiMeshInstance3D and node.material_override is ShaderMaterial and node.material_override.get_shader_parameter("use_occ") == true:
				check(node.material_override.get_shader_parameter("disturbance") == t.battle.texture, "Bewuchs " + biome)
				check(node.material_override.get_shader_parameter("ground_scars")==t.battle.scars.texture,"Verbrannter Bewuchs "+biome)
				check(node.multimesh.mesh.get_aabb().has_volume(), "Leeres Mesh " + biome)
				batches += 1
		check(batches > 0, "Kein Bewuchs " + biome)
		print("LAND ",biome," Bewuchs ",batches," Bäume ",t.tree_cells.size())
		previous = t.battle
	print("BIOME ",biomes.size()," Fehler ",errors)
	quit(1 if errors else 0)
