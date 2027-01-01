extends SceneTree
## --headless --fixed-fps 30 --script res://tools/model_catalog_smoke.gd
var game
var errors := 0
var panels := 0
var belts := 0
var breaks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var defs = root.get_node("Defs")
	game.hud.hide()
	game.cam.set_process(false)
	var start: Vector2 = current_scene.starts_all.front()
	var base := Vector3(start.x, 0, start.y)
	var center: Vector2i = game.world_to_cell(base)
	game.cam.position = base
	var ids := {}
	for faction in ["west", "red", "shadow"]:
		ids[faction] = game.add_player(faction, false, base).id
	for d in defs.units.values():
		var unit = game.spawn_unit(d.id, ids[d.faction], base)
		check(is_instance_valid(unit.body) and unit.model.height > 0, d.id)
		var counts := {"technical":4,"technical_aa":4,"buggy":4,"rocketlauncher":6,"scud":8,"toxin_truck":6,"bombtruck":6,"truck":4 if d.faction=="shadow" else 6}
		if d.model in counts:
			var wheels: Array = unit.model.get("wheels",[])
			check(wheels.size()==counts[d.model],d.id+" Radzahl")
			check(unit.model.get("steer",[]).size()==2,d.id+" Lenkachse")
			unit.speed_now = 1.0
			unit.heading = 0.0
			unit._animate_chassis(0.05)
			var front_z := -INF
			for wheel in wheels:
				var pivot: Node3D = wheel[0]
				front_z = maxf(front_z,pivot.position.z)
				check(absf(pivot.position.y-wheel[1])<0.015,d.id+" Bodenkontakt")
				check(pivot.basis.x.dot(Vector3.RIGHT)>0.99 and pivot.basis.y.z>0.0,d.id+" Drehrichtung")
			unit.heading = 0.08
			unit._animate_chassis(0.05)
			for wheel in wheels:
				var yaw: float = wheel[0].rotation.y
				check(yaw>0.01 if is_equal_approx(wheel[0].position.z,front_z) else absf(yaw)<0.001,d.id+" Lenkeinschlag")
		if d.model in ["technical","technical_aa","rocketlauncher","scud","toxin_truck","bombtruck","dozer"]:
			check_mesh(unit.body.find_child("Cabin",true,false),d.id+" Fahrerhaus",true)
		if d.model in ["inf","inf_at"] and unit.model.has("anim"):
			var size: Vector3 = unit.body.scale
			var ap: AnimationPlayer = unit.model.anim
			var head := unit.body.find_child("Equipment_head",true,false) as MeshInstance3D
			var detail = ap.get_meta("formation")
			check(unit._infantry_detail==detail,d.id+" Nahansicht")
			var style := ap.get_animation_library(&"")
			for clip in ["Idle","Walk","Crouch","LowWalk"]:
				var motion := style.get_animation(clip)
				for t in motion.get_track_count():
					if motion.track_get_type(t)!=Animation.TYPE_ROTATION_3D:
						continue
					var initial := motion.rotation_track_interpolate(t,0)
					var end := motion.rotation_track_interpolate(t,motion.length)
					check(absf(initial.dot(end))>0.99998,d.id+" Schleife "+clip)
			unit.show()
			unit.last_hit_t = game.time
			unit._animate_foot(0.1)
			var mood: Vector4 = head.get_instance_shader_parameter("expression")
			check(mood.z>0.9,d.id+" Trefferreaktion")
			unit.last_hit_t = -99.0
			unit._animate_foot(0.4)
			mood = head.get_instance_shader_parameter("expression")
			check(mood.z<0.1,d.id+" Entspannung")
			unit.pinned = true
			unit._animate_foot(0.04)
			check(unit.model.anim.current_animation=="Crouch",d.id+" Ducken")
			unit._last_fire_t = game.time
			unit._animate_foot(0.04)
			check(ap.current_animation=="CoverShot",d.id+" Feuer in Deckung")
			unit._last_fire_t = game.time-0.55
			unit._animate_foot(0.04)
			check(ap.current_animation=="Crouch",d.id+" Zurück in Deckung")
			unit.speed_now = 1.0
			unit._animate_foot(0.04)
			check(unit.model.anim.current_animation=="LowWalk",d.id+" Geduckter Gang")
			unit.pinned = false
			unit._animate_foot(0.04)
			check(unit.model.anim.current_animation=="Walk" and size==unit.body.scale,d.id+" Aufrichten")
			unit.speed_now = 0.0
			unit._last_fire_t = game.time-0.04
			unit._animate_foot(0.04)
			check(ap.current_animation=="Shoot",d.id+" Feuer im Stand")
			var chest = unit.body.find_child("Equipment_chest",true,false)
			check(chest != null,d.id + " Brustgelenk")
			if chest != null:
				check_mesh(chest.get_node_or_null("Tailoring"),d.id + " Kragen")
		if d.model in ["tank","truck","scorpion","laser_tank","flame_tank","heavy_tank"]:
			check_mesh(unit.body.find_child("Bodywork",true,false), d.id,d.model=="truck")
		if unit.model.has("panels"):
			panels += 1
			check(unit.model.has("pennant") and unit.model.pennant.get_parent() == unit.model.panels[1], d.id + " Wimpel")
			for panel in unit.model.panels:
				var pos: Vector3 = unit.body.to_local(panel.global_position)
				check(panel.mesh != null and pos.y > 0.3 and pos.y < unit.model.height, d.id + " Lage")
			unit.die(-1, null)
			check(get_node_count_in_group("loose_panel") == 1, d.id + " Seitenteil")
		else:
			game.remove_object(unit)
			unit.queue_free()
		if unit.model.has("track_belt"):
			belts += 1
			var belt = unit.model.track_belt
			check(belt._hubs.size() == 2, d.id + " Rollen")
			belt.advance(1.5, 0.23, 0.2)
		await _clear_effects()
	check(game.units.is_empty(), "Einheiten verblieben")
	var wreck = load("res://scripts/bld_wreck.gd")
	for d in defs.buildings.values():
		var b = game.spawn_building(d.id, ids[d.faction], center, true)
		check(b.body.has_node("Entrance"), d.id + " Eingang")
		check_mesh(b.body.get_node_or_null("Plinth"), d.id)
		if d.role in ["hq","factory"]:
			check_mesh(b.body.get_node_or_null("Crown"), d.id)
		wreck.damage_look(b.body, 0.2)
		wreck.update_stage(b, 3)
		var fires: Array = b.get_meta("dmg_fires").duplicate()
		check(fires.size() == 5, d.id + " Brandstufe")
		wreck.damage_look(b.body, 1.0)
		wreck.update_stage(b, 0)
		check(b.body.get_meta("soot") == 0.0 and b.get_meta("dmg_fires").is_empty(), d.id + " Reparatur")
		for source in fires:
			for effect in source.get_children():
				if effect is GPUParticles3D:
					check(not effect.emitting, d.id + " Rauch trotz Reparatur")
				elif effect is Light3D:
					check(not effect.visible, d.id + " Feuerschein trotz Reparatur")
		b._remove(true)
		var sections := get_first_node_in_group("fracture")
		check(sections != null, d.id + " Bruch")
		if sections != null:
			for section in sections.get_children():
				check(section.get_child_count() > 0, d.id + " leeres Teil")
			breaks += 1
		check(game.is_free(center), d.id + " Bauplatz")
		await _clear_effects()
	var hidden = game.spawn_building("red_hq", 1, center, true)
	hidden.hide()
	hidden._remove(true)
	check(game.fx_root.get_child_count() == 0, "Verdeckter Einsturz sichtbar")
	var unfinished = game.spawn_building("west_factory", 0, center, false)
	unfinished._remove(true)
	check(get_node_count_in_group("fracture") == 0, "Unfertiger Bau zerlegt")
	await _clear_effects()
	game.cam.position = base + Vector3.RIGHT * 200
	game.spawn_building("shadow_hq", 2, center, true)._remove(true)
	check(get_node_count_in_group("fracture") == 0 and get_node_count_in_group("ember_arcs") == 0, "Fernansicht zu detailliert")
	await _clear_effects()
	game.cam.position = base
	for i in 14:
		var faction: String = ["west","red","shadow"][i%3]
		game.spawn_building(faction + "_hq", i%3, center, true)._remove(true)
	check(get_node_count_in_group("fracture") == 4 and get_node_count_in_group("ember_arcs") == 12, "Effektgrenze")
	check(game.buildings.is_empty() and game.is_free(center), "Bauplatz nach mehrfachem Neubau")
	await create_timer(3.0).timeout
	check(get_node_count_in_group("fracture") == 0 and get_node_count_in_group("ember_arcs") == 0, "Effekte noch aktiv")
	Engine.time_scale = 6.0
	await create_timer(83.0).timeout
	# Die gemeinsame Partikelverwaltung der Fernansicht bleibt bis zum
	# Kartenwechsel erhalten. Weder Ruinen noch aktive Partikel dürfen bleiben.
	var fx = load("res://scripts/fx.gd")
	for node in game.fx_root.get_children():
		if node==fx._pool:
			check(node.bursts==0 and node._due.is_empty() and node.get_children().all(
				func(p): return p is GPUParticles3D and not p.visible),"Fernpartikel nach Aufräumen")
			print("KATALOG Fernpartikel in Ruhe ",node.get_child_count())
		else:
			check(false,"Reste nach Aufräumen "+str(node.get_path()))
	print("KATALOG ", defs.units.size(), " Einheiten, ", panels, " mit Verkleidung, ", belts, " mit Laufrollen, ", defs.buildings.size(), " Gebäude, ", breaks, " segmentiert, Fehler ", errors)
	quit(1 if errors else 0)

func check_mesh(part: MeshInstance3D, id: String, glazed := false) -> void:
	check(part != null and part.mesh != null, id + " Modellteil")
	if part == null or part.mesh == null:
		return
	check(part.mesh.get_surface_count()==1, id + " Materialgruppen")
	var a := part.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if glazed:
		var corners := {}
		for uv: Vector2 in a[Mesh.ARRAY_TEX_UV]:
			if uv.x>0.99:
				corners[Vector2i(roundi(uv.x),roundi(uv.y))] = true
		check(corners.size()==4,id+" Scheibenkoordinaten")
	check(indices.size()>0 and indices.size()<=6000, id + " Geometriebudget (%d Indizes)" % indices.size())
	for i in range(0,indices.size(),3):
		var p := v[indices[i]]
		var n := (v[indices[i+2]]-p).cross(v[indices[i+1]]-p)
		if not n.is_finite() or n.dot(a[Mesh.ARRAY_NORMAL][indices[i]])<=0:
			check(false,id + " ungültige Fläche")
			return

func _clear_effects() -> void:
	for child in game.fx_root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
