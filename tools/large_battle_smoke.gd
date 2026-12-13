extends "res://tools/graphics_smoke.gd"
## Gleiche Formation, gleiche Last je Bild. Simulation getrennt mit 60 festen Schritten pro Sekunde.
var troops := []
var origin: Vector3
var fx
var rng := RandomNumberGenerator.new()

func _run() -> void:
	seed(41)
	rng.seed = 455
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	game.cam.set_process(false)
	game.daynight.configure(15.0,0.0)
	prefix = current_scene.args.get("prefix","gross_")
	fx = load("res://scripts/fx.gd")
	var start: Vector2 = current_scene.starts_all.front()
	origin = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	origin.y = game.terrain.height_at(origin.x,origin.z)
	for faction in ["west","red","shadow"]:
		game.add_player(faction,false,origin)
	game.rng.seed = 41
	if current_scene.args.has("live"):
		await _contact()
		print("KONTAKT Fehler ",errors)
		quit(1 if errors else 0)
		return
	var cpu := DisplayServer.get_name() == "headless"
	for n in [200,400]:
		_spawn(n)
		if cpu:
			_simulate()
		else:
			await _render()
		for u in troops:
			game.remove_object(u)
			u.queue_free()
		troops.clear()
		await process_frame
	print("GROSS Fehler ",errors)
	quit(1 if errors else 0)

func _contact() -> void:
	# Ein zweiter Durchlauf mit normaler Physik, automatischer Zielwahl,
	# Treffern und Verlusten. Westbund und Schattenfront bilden eine Seite.
	game.players[0].team = 1
	game.players[2].team = 1
	game.spectator = true
	view(origin+Vector3.UP,82.0,0.15,-49)
	_spawn(400)
	for i in troops.size():
		var u = troops[i]
		u.cmd_move(u.position+Vector3(0,0,-10.0 if i%2 else 10.0),true)
	game.running = true
	var fired := false
	var damaged := false
	for tick in 151:
		await physics_frame
		if tick%10 == 0:
			fired = fired or game.units.any(func(u): return u._last_fire_t >= 0.0)
			damaged = damaged or game.units.any(func(u): return u.last_hit_t >= 0.0)
	game.running = false
	print("KONTAKT Zeit ",game.time," Einheiten ",game.units.size()," Feuer ",fired," Treffer ",damaged)
	check(fired and damaged and game.time > 2.0,"Gefecht läuft")
	await shot("kontakt")

func _spawn(count: int) -> void:
	var before := Time.get_ticks_usec()
	for i in count:
		var team := 1 if i%2 else (2 if i%4 == 0 else 0)
		var offset := Vector3((i/2%20-9.5)*1.95,0,(3.0+(i/40)*1.85)*(1 if i%2 else -1))
		var id: String = game.players[team].faction + ("_at" if i%5 == 0 else "_inf")
		var u = game.spawn_unit(id,team,origin+offset)
		u.body.rotation.y = PI if i%2 else 0.0
		u.model.anim.play("Walk" if i%3 == 0 else "Idle")
		u.model.anim.seek(rng.randf()*0.5,true)
		troops.append(u)
	print("START ",count," ms ",(Time.get_ticks_usec()-before)/1000.0)
	check(game.units.size() == count,"Anzahl")

func _render() -> void:
	view(origin + Vector3.UP, 82.0, 0.15, -49)
	var times := []
	for tick in 106:
		var before := Time.get_ticks_usec()
		game.time += 1.0/30
		if tick%3 == 0:
			for j in 8:
				var index := (tick*13 + j*29)%troops.size()
				var u = troops[index]
				var other = troops[index^1]
				game.on_damaged(other,u.owner_id)
				fx.tracer(u.position+Vector3.UP*1.2,other.position+Vector3.UP)
				fx.impact(other.position+Vector3.UP)
		if tick%12 == 0:
			fx.explosion(origin+Vector3(sin(tick*2.4)*15.0,0.3,cos(tick*0.63)*4.0),1.5)
		await process_frame
		if tick >= 26:
			times.append((Time.get_ticks_usec()-before)/1000.0)
	times.sort()
	print("BILD ",troops.size()," Median ms ",times[40]," p95 ",times[75]," FPS ",1000.0/times[40]," Aufrufe ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," Primitive ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	await shot(str(troops.size()))
	for u in troops:
		var detail = u.body.find_child("Formation",true,false)
		check(detail != null and detail.visible,"Fernmodell")
		if detail != null:
			check(detail.mesh.get_aabb().size.y > 1.6,"Geometrie vollständig")
	if troops.size() == 400:
		var ap: AnimationPlayer = troops[1].model.anim
		check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"Ferne Ruhepose")
		ap.play("Walk")
		for tick in 4:
			await process_frame
		check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE and ap.current_animation_position > 0.0,"Gang läuft normal")
		view(troops[2].position+Vector3.UP, 8.0, 0.3,-15)
		for tick in 12:
			await process_frame
		check(not troops[2].body.find_child("Formation",true,false).visible,"Nahmodell zurück")
		check(troops[2].model.anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE,"Nahe Ruhepose")
		await shot("nah")

func _simulate() -> void:
	# Keine anderen Szeneprozesse zwischen den Schritten. Echte Marschbefehle,
	# Umgebungsabfrage und Zielsuche, ohne einseitige Verluste im Messzeitraum.
	game.running = true
	for i in troops.size():
		var u = troops[i]
		u.cmd_move(u.position + Vector3(6,0,-7 if i%2 else 7))
	var total := 0
	var queries := 0
	var hits := 0
	var checksum := 0
	for tick in 90:
		game.time += 1.0/60
		var start := Time.get_ticks_usec()
		game.refresh_unit_index()
		for u in troops:
			u._physics_process(1.0/60)
		total += Time.get_ticks_usec()-start
		start = Time.get_ticks_usec()
		for i in range(tick%15,troops.size(),15):
			var u = troops[i]
			var t = game.find_target(u.owner_id,u.position,20.0,true,true)
			if t != null:
				hits += 1
				checksum = hash([checksum,t.position,t.owner_id])
		queries += Time.get_ticks_usec()-start
	for u in troops:
		checksum = hash([checksum,u.position,u.order])
	game.running = false
	check(hits > 0, "Zielsuche")
	print("TAKT ",troops.size()," Marsch ms ",total/90000.0," Suche ms ",queries/90000.0," Treffer ",hits," Kontrolle ",checksum)
