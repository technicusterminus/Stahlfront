extends "res://tools/graphics_smoke.gd"
## --autostart --seed=41 --noevents. Testdatei im Projektcache, keine Benutzerspielstände.
func _ground(x: float,z: float) -> Vector3:
	return Vector3(x,game.terrain.height_at(x,z),z)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	for i in 300:
		if game.running:
			break
		await process_frame
	var saves = load("res://scripts/save_games.gd")
	var state = load("res://scripts/match_state.gd")
	var veg = load("res://scripts/vegetation.gd")
	var fx = load("res://scripts/fx.gd")
	var t = game.terrain
	var air = t.battle
	var scars = air.scars
	var fences = air.fences
	if not game.running or t.seed_used!=41 or fences.slots.size()<3 or veg.tree_slots.is_empty():
		push_error("Test erwartet --autostart --seed=41 --noevents auf Kreuzsee")
		quit(2)
		return
	var at := _ground(-78,80)
	var fire := _ground(-87,95)
	var shore := Vector3.INF
	for z in range(-100,101,4):
		var p := _ground(10,z)
		if p.y<t.WATER_Y:
			shore = p
			break
	check(shore.is_finite(),"Wasserprobe")
	var idx: int = game.world_to_cell(at).y*game.GRID+game.world_to_cell(at).x
	var seen: int = game.fog_vis[idx]
	game.fog_vis[idx] = 0
	air.blast(at,2.0)
	air.burn(at,4.0)
	check(not game.is_visible_cell(at) and scars.sample(at)==Color(0,0,0,0),"Keine Spuren aus dem Nebel")
	game.fog_vis[idx] = seen
	game.spectator = true
	air.blast(at+Vector3.UP*10.0,6.0)
	air.burn(at+Vector3.UP*5.0,2.0)
	if shore.is_finite():
		air.blast(shore,3.0)
		air.burn(shore,4.0)
	check(not scars.dirty,"Keine Luft- oder Wasserkrater")
	var original: float = t.height_at(at.x,at.z)
	var first: Vector2i = fences.slots.keys()[0]
	var last: Vector2i = fences.slots.keys().back()
	var tank = game.spawn_unit("west_tank",0,fences.slots[last][2].origin-Vector3.RIGHT)
	var random_before: int = game.rng.state
	fx.explosion(at,2.6)
	var center: Color = scars.sample(at)
	check(center.r>0.86 and center.b>0.86 and center.a>0.8,"Trichter und Ruß")
	check(scars.offset(at)<-0.21 and scars.offset(at+Vector3.RIGHT*2.15)>0.05,"Tiefer Kern und aufgeworfener Rand")
	check(t.height_at(at.x,at.z)==original,"Laufender Takt behält seine Höhen")
	game.refresh_unit_index()
	check(t.height_at(at.x,at.z)<original-0.4,"Krater im nächsten Bewegungstakt")
	fx.fire_patch(fire,2.4,1.0)
	var stain: Color = scars.sample(fire)
	check(stain.b>0.9 and stain.r==0.0 and stain.g==0.0 and stain.a==0.0,"Feuer hinterlässt nur Asche")
	air.blast(at,1.4)
	check(scars.sample(at).r>=center.r,"Kleiner Treffer füllt keinen Trichter auf")
	var edge := _ground(game.HALF-0.1,game.HALF-0.1)
	air.blast(edge,2.0)
	check(scars.sample(edge).b>0.7,"Am Kartenrand beschnitten")
	var pos: Vector3 = fences.slots[first][2].origin
	air.blast(pos,1.6)
	check(fences.broken.has(first) and not fences.broken.has(last),"Nur nahe Zaunfelder brechen")
	var nodes: int = t.get_child_count()
	air.blast(pos,1.6)
	check(t.get_child_count()==nodes,"Kein doppeltes Bruchholz")
	tank._apply_position(fences.slots[last][2].origin)
	check(fences.broken.has(last),"Panzer überrollt Zaun")
	var forest: Vector2i = game.world_to_cell(_ground(-39,-89))
	var tree: Vector3 = game.cell_center(forest)
	var trunk: Array = veg.tree_slots[forest][0]
	veg.char_tree(forest)
	game.powers._boom(tree-Vector3(1,0,0),1.6,false,4.5,1.0,"artillery",0)
	check(veg.charred.has(forest) and veg.fall_dirs.has(forest) and not veg.tree_slots.has(forest),"Verkohlter Baum fällt beim Luftschlag")
	check(not game.astar.is_point_solid(forest) and t.blocked[forest.y*game.GRID+forest.x]==0,"Weg nach Baumsturz frei")
	var shell := _ground(-96,85)
	var shot = load("res://scripts/projectile.gd").new()
	game.fx_root.add_child(shot)
	shot.w = {"type":"shell","splash":1.5}
	shot.tpos = shell
	shot._impact()
	check(scars.sample(shell).r>0.22,"Panzergranate reißt Erde auf")
	check(random_before==game.rng.state,"Kein Simulationszufall für Spuren")
	var burst := _ground(-82,91)
	for i in 64:
		air.blast(burst+Vector3(i%8,0,i/8)*0.45,1.25)
	check(air._marks.size()==air.MAX_MARKS,"Begrenzte Druckwellen")
	air.advance(game.time+100.0)
	check(air._marks.is_empty() and not air.is_processing() and not scars.dirty,"Abgeklungene Effekte ruhen")
	check(scars.sample(at).r==center.r and scars.sample(fire)==stain,"Älteste Spuren bleiben")
	if DisplayServer.get_name()!="headless":
		for i in 96:
			await process_frame
		var pose: Transform3D = trunk[0].get_instance_transform(trunk[1])
		check(pose.basis.y.normalized().x>0.72,"Baum liegt tatsächlich in Stoßrichtung")
		var panel: Array = fences.slots[first]
		check(panel[0].get_instance_transform(panel[1]).basis.x.length()<0.01,"Zaun aus der Kachel entfernt")
	# Über einen Kachelrand schreiben und im laufenden Spielstand mitführen.
	air.ruts.stroke(Vector2(-80.45,90.0),Vector2(-79.55,90.0),0.64,0.18,0.32)
	t.furrows.cut(t,Vector2(-80.45,90.0),Vector2(-79.55,90.0),0.64,0.18,true)
	game.time += 23.0
	t.furrows.advance(game.time,0.94)
	var puddle: Vector2 = t.furrows.sample(-80,90)
	check(puddle.x>0.10 and puddle.y>0.01,"Gefüllte Furche vor dem Sichern")
	game.spectator = false
	var rut: Color = air.ruts.sample(Vector2(-80,90))
	check(rut.r>0.6,"Kettenabdruck vor dem Sichern")
	saves.directory = "res://.godot/spuren-test"
	var path: String = saves.save(current_scene)
	var saved: Dictionary = saves.read_state(path)
	if saved.is_empty():
		push_error("Spielstand konnte nicht geladen werden: "+path)
		quit(2)
		return
	var legacy := saved.duplicate()
	for k in ["scars","craters","fall_dirs","charred","fences","ruts","furrows"]:
		legacy.erase(k)
	check(state.valid(legacy),"Alte Spielstände bleiben gültig")
	var bad := saved.duplicate()
	bad.scars = PackedByteArray([0])
	check(not state.valid(bad),"Ungültige Bildgröße abgelehnt")
	bad = saved.duplicate()
	bad.ruts = {0:PackedByteArray([1])}
	check(not state.valid(bad),"Ungültige Spurkachel abgelehnt")
	bad = saved.duplicate()
	bad.furrows = saved.furrows.duplicate()
	bad.furrows.wet = NAN
	check(not state.valid(bad),"Ungültiger Wasserstand abgelehnt")
	var bytes := FileAccess.get_file_as_bytes(path).size()
	game.pending_save = saved
	game.reset_match()
	reload_current_scene()
	await scene_changed
	for i in 300:
		if game.running and game.pending_save.is_empty():
			break
		await process_frame
	var loaded = game.terrain.battle
	check(game.running and loaded.scars.image.get_data()==saved.scars,"Bodenkarte bytegenau geladen")
	check(loaded.ruts.sample(Vector2(-80,90))==rut and loaded.ruts.capture()==saved.ruts,"Kettenspuren über Kachelgrenzen bytegenau geladen")
	var soil = game.terrain.furrows
	check(soil.field.capture()==saved.furrows.bed and soil.shown.capture()==saved.furrows.seen,"Tiefenprofil und sichtbare Furchen geladen")
	check(soil.sample(-80,90).distance_to(puddle)<0.002,"Füllstand bleibt beim Laden erhalten")
	check(game.terrain.craters.mask.image.get_data()==saved.craters.mask and game.terrain.height_at(at.x,at.z)<original-0.4,"Kraterhöhe wiederhergestellt")
	check(loaded.fences.broken==saved.fences and not loaded.fences.broken.is_empty(),"Zaunbruch wiederhergestellt")
	check(veg.fall_dirs.get(forest,Vector3.ZERO).is_equal_approx(Vector3.RIGHT) and veg.charred.has(forest),"Fallrichtung und Brandschaden wiederhergestellt")
	check(not game.astar.is_point_solid(forest),"Weg nach dem Laden frei")
	print("SPUREN Zaunfelder ",saved.fences.size()," Bäume ",saved.trees_down.size()," Spielstand ",bytes," Bytes Fehler ",errors)
	quit(1 if errors else 0)
