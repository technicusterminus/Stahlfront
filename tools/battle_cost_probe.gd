extends "res://tools/large_battle_smoke.gd"
## Zerlegt die Bildzeit mit 400 Einheiten: schaltet im selben Lauf reihum einzelne Anteile ab.
## tools/godot_still.ps1 -Skript res://tools/battle_cost_probe.gd -Argumente "--seed=41"
## Reihum statt nacheinander, damit fremde Rechnerlast alle Varianten gleich trifft.

const ROUNDS := 5
const FRAMES := 7

func _run() -> void:
	seed(41)
	rng.seed = 455
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	fx = load("res://scripts/fx.gd")
	var start: Vector2 = current_scene.starts_all.front()
	origin = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	origin.y = game.terrain.height_at(origin.x,origin.z)
	for faction in ["west","red","shadow"]:
		game.add_player(faction,false,origin)
	view(origin+Vector3.UP,82.0,0.15,-49)
	await _frames_passed(10)
	_spawn(400)
	await _frames_passed(40)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	var sun: DirectionalLight3D = current_scene.find_children("*","DirectionalLight3D",true,false).filter(func(l): return l.shadow_enabled).front()
	var details := troops.map(func(u): return u._infantry_detail)
	var scale := root.scaling_3d_scale
	var variants := {
		"normal": [func(): pass, func(): pass],
		"Fernmodell ohne Stufen": [func(): details.map(func(d): d.lod_bias = 1000.0), func(): details.map(func(d): d.lod_bias = 1.0)],
		"ohne Schatten": [func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		"Einheiten unsichtbar": [func(): troops.map(func(u): u.hide()), func(): troops.map(func(u): u.show())],
		"Einheiten werfen keinen Schatten": [func(): details.map(func(d): d.cast_shadow = 0), func(): details.map(func(d): d.cast_shadow = 1)],
		"Detailskripte aus": [func(): details.map(func(d): d.set_process(false)), func(): details.map(func(d): d.set_process(true))],
		"halbe Aufloesung": [func(): root.scaling_3d_scale = scale*0.5, func(): root.scaling_3d_scale = scale],
		"Einheiten ohne Verarbeitung": [func(): troops.map(func(u): u.process_mode = Node.PROCESS_MODE_DISABLED), func(): troops.map(func(u): u.process_mode = Node.PROCESS_MODE_INHERIT)],
	}
	print("KOSTEN Fernmodell ",details[0].mesh.get_aabb().size," Dreiecke ",_triangles(details[0].mesh)," sichtbar ",details.filter(func(d): return d.visible).size())
	var samples := {}
	for id in variants:
		samples[id] = []
	for turn in (1 if current_scene.args.has("kampf") else ROUNDS):
		for id in variants:
			variants[id][0].call()
			await _frames_passed(3)
			for i in FRAMES:
				var before := Time.get_ticks_usec()
				await process_frame
				samples[id].append([(Time.get_ticks_usec()-before)/1000.0,RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu(),
					RenderingServer.viewport_get_measured_render_time_gpu(vp),Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)/1000000.0])
			variants[id][1].call()
	for id in variants:
		var row: Array = range(7).map(func(k):
			var values: Array = samples[id].map(func(s): return s[k])
			values.sort()
			return snappedf(values[values.size()/2],0.1))
		print("KOSTEN %-34s Bild %6.1f | CPU Zeichnen %6.1f | GPU %6.1f | Skripte %6.1f | Physik %6.1f | Aufrufe %5d | Mio. Dreiecke %4.1f" % ([id]+row))
	if current_scene.args.has("kampf"):
		await _fight(vp)
	quit()

## Laufendes Gefecht: Anteile je Bild und was die Effekte an Knoten hinterlassen.
func _fight(vp: RID) -> void:
	game.players[0].team = 1
	game.players[2].team = 1
	game.spectator = true
	for i in troops.size():
		troops[i].cmd_move(troops[i].position+Vector3(0,0,-10.0 if i%2 else 10.0),true)
	Engine.max_physics_steps_per_frame = 2
	game.profile_steps = true
	game.running = true
	var last := 0
	while game.time < 3.0:
		var physics := 0
		for k in [0,1,2,3,4,5,7]:
			physics += game.step_us[k]
		var before := Time.get_ticks_usec()
		await process_frame
		var now := 0
		for k in [0,1,2,3,4,5,7]:
			now += game.step_us[k]
		var classes := {}
		for n in current_scene.find_children("*","",true,false):
			if n is GPUParticles3D or n is CPUParticles3D or n is OmniLight3D or n is Decal or n is AudioStreamPlayer3D:
				classes[n.get_class()] = classes.get(n.get_class(),0)+1
		print("KAMPF t %.2f Bild %.0f | Takte %.0f | Skripte %.0f | Physik %.0f | CPU Zeichnen %.0f | GPU %.0f | Aufrufe %d | Knoten %d %s" % [game.time,(Time.get_ticks_usec()-before)/1000.0,(now-physics)/1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(vp)+RenderingServer.get_frame_setup_time_cpu(),RenderingServer.viewport_get_measured_render_time_gpu(vp),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),get_node_count(),classes])
	game.running = false

func _frames_passed(n: int) -> void:
	for i in n:
		await process_frame

func _triangles(mesh: Mesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(i)
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size())/3
	return n
