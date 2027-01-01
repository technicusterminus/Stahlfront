extends SceneTree
## Isolierter Schauplatz mit echten Spielmodellen. --bild speichert Vulkan-Aufnahmen in .godot.
var errors := 0
var game
var prefix := "grafik_"

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func shot(id: String) -> void:
	if current_scene.args.has("bild") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(1100, roundi(1100.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
		check(img.save_png("res://.godot/" + prefix + id + ".png") == OK, id)

func view(at: Vector3, distance: float, yaw: float, angle: float) -> void:
	var cam = game.cam
	cam.position = at
	cam.yaw = yaw
	cam.pitch = deg_to_rad(angle)
	cam.dist = distance
	cam._apply()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0, 0.0)
	var start: Vector2 = current_scene.starts_all.front()
	var center: Vector2i = game.world_to_cell(Vector3(start.x, 0, start.y))
	var base: Vector3 = game.cell_center(center)
	prefix = String(current_scene.args.get("prefix", prefix))
	for faction in ["west", "red", "shadow"]:
		var pid: int = game.add_player(faction, false, base).id
		var b = game.spawn_building(faction + "_hq", pid, center, true)
		var pos: Vector3 = b.position
		var u = game.spawn_unit(faction + "_tank", pid, pos + Vector3(4, 0, 8))
		u.body.rotation.y = -0.55
		check(b.body.has_node("Entrance"), "Eingang fehlt")
		check(u.model.get("panels", []).size() == 2, "Seitenteile fehlen")
		if u.model.has("track_belt"):
			var belt = u.model.track_belt
			check(belt._hubs.size() == 2, "Naben fehlen")
			belt.advance(0.28, 0.0, 0.1)
		view(pos + Vector3(0, 2.8, 2.4), 27.0, 0.57, -25)
		for frame in 6:
			await process_frame
		await shot(faction + "_base")
		view(u.position + Vector3.UP + Vector3(-0.4, 0, 0.4), 9.35, 0.49, -20)
		await process_frame
		await shot(faction + "_unit")
		check(u.model.has("pennant"), "Wimpel fehlt")
		if u.model.has("pennant"):
			check(u.model.pennant.mesh.material.get_shader_parameter("style") == ["west","red","shadow"].find(faction), "Falsches Wappen")
			for pace in [1.0, 0.0]:
				u.speed_now = u.def.speed * pace
				u._animate_chassis(1.0/60.0)
				check(u.model.wind_band == roundi(12*pace), "Fahrtwind")
		if current_scene.args.has("surface"):
			var ground: Vector3 = u.position + Vector3(0,0,5)
			ground.y = game.terrain.height_at(ground.x,ground.z)
			var trails = load("res://scripts/trail_marks.gd").get_or_make()
			for i in 12:
				for side in [-1,1]:
					trails.add(ground+Vector3(side*2.5,0,(i-5)*0.7),0,0.65,side>0)
			game.terrain.battle.blast(ground,1.6)
			game.terrain.battle.advance(game.time+0.8)
			view(ground,12,0.35,-48)
			await process_frame
			await shot(faction + "_surface")
		if current_scene.args.has("garage"):
			for id in [faction + "_harv", {"west":"west_laser", "red":"red_heavy", "shadow":"shadow_tech"}[faction]]:
				var other = game.spawn_unit(id, pid, u.position)
				u.visible = false
				other.body.rotation.y = -0.55
				view(other.position + Vector3.UP, 13.8, 0.49, -20)
				await process_frame
				await shot(id)
				game.remove_object(other)
				other.queue_free()
				u.visible = true
		view(pos + Vector3(0, 2.5, 0), 24.0, 0.64, -25)
		Engine.time_scale = 0.4
		b._remove(true)
		var pieces := get_first_node_in_group("fracture")
		check(pieces != null and pieces.get_child_count()==3 and pieces.get_children().all(
			func(pair): return pair.get_child_count()==2), "Sechs Bruchstücke fehlen")
		check(game.buildings.is_empty() and game.is_free(center), "Bauplatz blockiert")
		await create_timer(0.37).timeout
		var arcs := get_first_node_in_group("ember_arcs")
		check(arcs != null and arcs.material_override.get_shader_parameter("progress") > 0.0, "Glutspuren fehlen")
		await shot(faction + "_fire")
		await create_timer(0.86).timeout
		check(is_instance_valid(pieces),"Einsturz endet zu früh")
		if is_instance_valid(pieces):
			var flanks := pieces.get_node("Flanks")
			var roof := pieces.get_node("Roof")
			check(flanks.get_child(0).rotation.z < -0.04 and flanks.get_child(1).rotation.z > 0.04, "Seiten kippen nicht auseinander")
			check(roof.get_child(0).rotation.z > 0.04 and roof.get_child(1).rotation.z < -0.04, "Dach knickt nicht ein")
		await shot(faction + "_fall")
		Engine.time_scale = 1.5
		await create_timer(4.7).timeout
		await shot(faction + "_ruin")
		check(not is_instance_valid(pieces) and not is_instance_valid(arcs), "Bruch oder Glut nicht abgebaut")
		view(u.position + Vector3.UP * 1.55, 14.0, 0.6, -24)
		Engine.time_scale = 0.5
		u.die(-1, null)
		await create_timer(0.53).timeout
		await shot(faction + "_wreck")
		var panel := get_first_node_in_group("loose_panel")
		check(panel != null, "Seitenteil fehlt")
		await create_timer(1.3).timeout
		if is_instance_valid(panel):
			var p: Vector3 = panel.global_position
			check(absf(p.y - game.terrain.ground_y(p.x,p.z)) < 0.3, "Seitenteil schwebt")
		await shot(faction + "_cool")
		Engine.time_scale = 1.0
		for child in game.fx_root.get_children():
			child.queue_free()
		await process_frame
		if current_scene.args.has("garage"):
			var factory = game.spawn_building(faction + "_factory", pid, center, true)
			view(factory.position + Vector3.UP*2.5, 21.0, 0.57, -31)
			await process_frame
			await shot(faction + "_factory")
			factory._remove(false)
			await process_frame
		print("GRAFIK ", faction, " Fehler ", errors)
	quit(1 if errors else 0)
