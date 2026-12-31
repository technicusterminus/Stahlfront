extends "res://tools/graphics_smoke.gd"
## Gleiche Formation, gleiche Last je Bild. Simulation getrennt mit 60 festen Schritten pro Sekunde.
var troops := []
var origin: Vector3
var fx
var rng := RandomNumberGenerator.new()
var _last := 0
var _tick_started := 0
var _physics_us := 0
var _frames: Array[float] = []

func _sample() -> void:
	var now := Time.get_ticks_usec()
	if _tick_started != 0:
		_physics_us += now-_tick_started
		_tick_started = 0
	if _last > 0:
		_frames.append((now-_last)/1000.0)
	_last = now

func _run() -> void:
	seed(41)
	rng.seed = 455
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.hud.hide()
	print("C++ Suche ",game.native_search.is_valid())
	if current_scene.args.has("require-native"):
		check(game.native_search.is_valid(),"Native Suche geladen")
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
		_check_motion()
		print("KONTAKT Fehler ",errors)
		quit(1 if errors else 0)
		return
	_check_target_teams()
	var cpu := DisplayServer.get_name() == "headless"
	for n in ([400] if current_scene.args.has("only400") else [200,400]):
		_spawn(n)
		if cpu:
			_simulate()
			_check_foot_animation()
		else:
			await _render()
		for u in troops:
			game.remove_object(u)
			u.queue_free()
		troops.clear()
		await process_frame
	_check_motion()
	print("GROSS Fehler ",errors)
	quit(1 if errors else 0)

func _check_foot_animation() -> void:
	# Erst nach der Messung und vor dem Entfernen der Testeinheiten.
	var tested := {}
	for u in troops:
		if u.is_vehicle or tested.has(u.owner_id):
			continue
		tested[u.owner_id] = true
		var ap: AnimationPlayer = u.model.anim
		var height: float = u.body.scale.y
		u.pinned = true
		u.speed_now = 3.0
		u._animate(1.0/60)
		check(ap.current_animation == "LowWalk" and ap.speed_scale > 0.0,"Geduckter Gang")
		var fast: float = ap.speed_scale
		u.speed_now = 0.6
		u._animate(1.0/60)
		check(ap.speed_scale > 0.0 and ap.speed_scale < fast,"Lauftempo der Infanterie")
		u.speed_now = 0.0
		u._animate(1.0/60)
		check(ap.current_animation == "Crouch" and u.body.scale.y == height,"Ducken ohne Stauchung")
		u._last_fire_t = game.time
		u._animate(1.0/60)
		check(ap.current_animation == "CoverShot","Schuss aus der Deckung")
		u.pinned = false
		u._last_fire_t = game.time
		u._animate(1.0/60)
		check(ap.current_animation == "Shoot" and ap.speed_scale == 1.0,"Schuss nach Bewegung")
		u._last_fire_t -= 1.0
		u._animate(1.0/60)
		check(ap.current_animation == "Idle","Rückkehr in den Stand")
	check(tested.size() == 3,"Infanterieanimation aller drei Parteien")

func _check_motion() -> void:
	print("GRUPPE Takte in C++ ",game.unit_ticks," Aufrufe ",game.group_calls," Schritte ",game.group_steps," Fahrzeuge ",game.vehicle_steps," Nachbarlisten ",game.dense_steps," Kontakte ",game.contact_steps)
	if current_scene.args.has("require-contacts"):
		check(game.contact_steps > 0 and game.motion_errors == 0,"Kontakte in der Gruppe berechnet")
	if current_scene.args.has("mixed") and current_scene.args.has("require-group"):
		check(game.vehicle_steps > 0 and game.dense_steps > 0,"Fahrzeuge und dichte Gruppen verwendet")
	if current_scene.args.has("require-group"):
		check(game.group_steps>0 and game.motion_errors==0,"Gruppenschritte verwendet")
	print("MOTION Schritte ",game.motion_steps," Abweichungen ",game.motion_errors)
	if game.verify_motion or current_scene.args.has("require-motion"):
		check(game.motion_steps > 0 and game.motion_errors == 0,"Native Bewegung und Skript stimmen überein")

## Immer gleiche Rechnung. Der Prozessor taktet je nach Wärme und Nebenlast bis zum Faktor 2,5 verschieden,
## erst das Verhältnis zu dieser Last macht zwei Läufe vergleichbar.
func _yardstick() -> int:
	var begin := Time.get_ticks_usec()
	var sum := 0.0
	for i in 8000:
		sum += sqrt(float(i))*0.5
	_ballast += sum
	return Time.get_ticks_usec()-begin

var _ballast := 0.0

func _contact() -> void:
	# Ein zweiter Durchlauf mit normaler Physik, automatischer Zielwahl,
	# Treffern und Verlusten. Westbund und Schattenfront bilden eine Seite.
	game.players[0].team = 1
	game.players[2].team = 1
	game.spectator = true
	view(origin+Vector3.UP,82.0,0.15,-49)
	_spawn(400)
	for warmup in 20:
		await process_frame
	for i in troops.size():
		var u = troops[i]
		u.cmd_move(u.position+Vector3(0,0,-10.0 if i%2 else 10.0),true)
	game.profile_steps = current_scene.args.has("profile-steps")
	if current_scene.args.has("steps"):
		Engine.max_physics_steps_per_frame = int(current_scene.args.steps)
	var started := Time.get_ticks_usec()
	_sample()
	process_frame.connect(_sample)
	game.running = true
	var fired := false
	var damaged := false
	var yardstick := 0
	var steps := []
	var loads := []
	var left := Time.get_ticks_usec()
	for tick in 151:
		await physics_frame
		if tick > 0:
			steps.append(Time.get_ticks_usec()-left)
		loads.append(_yardstick())
		yardstick += loads.back()
		left = Time.get_ticks_usec()
		if tick < 150 and _tick_started == 0:
			_tick_started = Time.get_ticks_usec()
		if tick%10 == 0:
			fired = fired or game.units.any(func(u): return u._last_fire_t >= 0.0)
			damaged = damaged or game.units.any(func(u): return u.last_hit_t >= 0.0)
	game.running = false
	process_frame.disconnect(_sample)
	var elapsed := (Time.get_ticks_usec()-_last)/1000.0
	for ms in _frames:
		elapsed += ms
	var duration := Time.get_ticks_usec()-started-yardstick
	if game.profile_steps:
		game.profile_steps = false
		var labels := ["Raster + Gruppe","Welt","Status","Befehle","Bewegung","Animation","davon Einzelbewegung","Flugobjekte","davon Zielsuche (_scan)","davon Zielprüfung","Takt in C++"]
		if _tick_started != 0:
			_physics_us += Time.get_ticks_usec()-_tick_started
		var rest := _physics_us
		for i in labels.size():
			print("PROFIL ",labels[i]," ms ",game.step_us[i]/1000.0)
			if i < 6 or i == 7 or i == 10:
				rest -= game.step_us[i]
		print("PROFIL Rest Physik ms ",rest/1000.0," außerhalb Physik ms ",(duration-_physics_us)/1000.0)
	var state := hash([game.rng.state,game.units.size()])
	for u in game.units:
		state = hash([state,u.position,u.heading,u.hp,u.order,game.nid(u.target) if is_instance_valid(u.target) else -1])
	print("SIM 150 Schritte ms ",duration/1000.0," Kontrolle ",state)
	if current_scene.args.has("schritte"):
		# Bei gleicher Saat rechnet Schritt n immer dasselbe. Langsam in jedem Lauf heißt: Es liegt am Spiel.
		print("EINZELN ",steps)
	steps.sort()
	loads.sort()
	print("SCHRITT Median ms ",steps[75]/1000.0," p95 ",steps[142]/1000.0," Vergleichslast ms ",loads[75]/1000.0,
		" Verhältnis ",snappedf(float(steps[75])/loads[75],0.01))
	_frames.sort()
	if not _frames.is_empty() and DisplayServer.get_name() != "headless":
		print("LIVE Bilder ",_frames.size()," Dauer ms ",elapsed," Median ms ",_frames[_frames.size()/2]," p95 ",_frames[ceili(_frames.size()*0.95)-1]," FPS gesamt ",1000.0*_frames.size()/elapsed)
	print("KONTAKT Zeit ",game.time," Einheiten ",game.units.size()," Feuer ",fired," Treffer ",damaged)
	check(fired and damaged and game.time > 2.0,"Gefecht läuft")
	if DisplayServer.get_name() != "headless":
		var batch = fx._volley
		check(is_instance_valid(batch) and batch.multimesh.visible_instance_count > 0,"Entfernte Effekte gebündelt")
		print("LIVE Skalierung ",root.scaling_3d_scale," MSAA ",root.msaa_3d)
	print("Vorauswahl ",game.shortlist_hits)
	await shot("kontakt")

func _spawn(count: int) -> void:
	var before := Time.get_ticks_usec()
	for i in count:
		var team := 1 if i%2 else (2 if i%4 == 0 else 0)
		var offset := Vector3((i/2%20-9.5)*1.95,0,(3.0+(i/40)*1.85)*(1 if i%2 else -1))
		var id: String = game.players[team].faction + ("_at" if i%5 == 0 else "_inf")
		var vehicle: bool = current_scene.args.has("mixed") and i%4 == (i/40)%4
		if current_scene.args.has("mixed") and not current_scene.args.has("packed"):
			offset *= 1.85
		if vehicle:
			id = game.players[team].faction+"_tank"
		var u = game.spawn_unit(id,team,origin+offset)
		u.body.rotation.y = PI if i%2 else 0.0
		if not vehicle:
			u.model.anim.play("Walk" if i%3 == 0 else "Idle")
			u.model.anim.seek(rng.randf()*0.5,true)
		troops.append(u)
	print("START ",count," ms ",(Time.get_ticks_usec()-before)/1000.0)
	check(game.units.size() == count,"Anzahl")

func _render() -> void:
	view(origin + Vector3.UP, 82.0, 0.15, -49)
	var original := root.scaling_3d_scale
	var msaa := root.msaa_3d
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
	print("ANSICHT Skalierung ",root.scaling_3d_scale," MSAA ",root.msaa_3d," Auflösung ",root.size)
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
		var detail = troops[1].body.find_child("Formation",true,false)
		check(detail._clip == 1 and detail._elapsed > 0.0 and not detail._original.visible,"Gang läuft auf der Grafikkarte")
		view(troops[2].position+Vector3.UP, 8.0, 0.3,-15)
		for tick in 12:
			await process_frame
		check(not troops[2].body.find_child("Formation",true,false).visible,"Nahmodell zurück")
		check(root.scaling_3d_scale == original and root.msaa_3d == msaa, "Qualität nach Zoom")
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
		game.refresh_unit_index(1.0/60)
		for u in troops:
			u._physics_process(1.0/60)
		total += Time.get_ticks_usec()-start
		if tick == 4 and (current_scene.args.has("compare-group") or current_scene.args.has("compare-contacts")):
			_bench_motion("Anmarsch")
			game.refresh_unit_index()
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
	if current_scene.args.has("compare-motion") or current_scene.args.has("compare-group") or current_scene.args.has("compare-contacts"):
		_bench_motion()
	_compare_grid()
	_compare_support()
	_compare_targets()
	_compare_sight()
	_compare_fog()

func _compare_fog() -> void:
	var saved_vis: PackedByteArray = game.fog_vis.duplicate()
	var saved_exp: PackedByteArray = game.fog_exp.duplicate()
	var grid: int = game.GRID
	var points := [Vector2i.ZERO,Vector2i(grid-1,grid-1),Vector2i(grid/2,grid/2)]
	var timings := [[],[]]
	for trial in 6:
		var expected := PackedByteArray()
		for mode in 2:
			game.fog_vis.fill(0)
			game.fog_exp.fill(0)
			var start := Time.get_ticks_usec()
			for u in troops:
				if mode == 0:
					_mark_reference(u.position,u.def.sight*game.sight_mult)
				else:
					game._mark(u.position,u.def.sight*game.sight_mult)
			timings[mode].append((Time.get_ticks_usec()-start)/1000.0)
			if mode == 0:
				expected = game.fog_vis.duplicate()
			else:
				check(game.fog_vis == expected and game.fog_exp == expected,"Sicht und Erkundung im Verband")
	for cell in points:
		for radius in [0.0,1.99,2.0,9.999999,10.0,16.75,27.0]:
			game.fog_vis.fill(0)
			var p: Vector3 = game.cell_center(cell)
			_mark_reference(p,radius)
			var reference: PackedByteArray = game.fog_vis.duplicate()
			game.fog_vis.fill(0)
			game.fog_exp.fill(0)
			game._mark(p,radius)
			check(game.fog_vis == reference and game.fog_exp == reference,"Sichtkreis am Rand und an Zellgrenzen")
	game.fog_vis = saved_vis
	game.fog_exp = saved_exp
	print("NEBEL ",troops.size()," Referenz ms ",timings[0]," Zeilen ms ",timings[1])

func _mark_reference(pos: Vector3, sight: float) -> void:
	var c: Vector2i = game.world_to_cell(pos)
	var r := ceili(sight/game.CELL)
	var r2: float = (sight/game.CELL)*(sight/game.CELL)
	var grid: int = game.GRID
	var vis: PackedByteArray = game.fog_vis
	var explored: PackedByteArray = game.fog_exp
	for dz in range(-r,r+1):
		var z := c.y+dz
		if z < 0 or z >= grid:
			continue
		for dx in range(-r,r+1):
			var x := c.x+dx
			if x >= 0 and x < grid and dx*dx+dz*dz <= r2:
				vis[z*grid+x] = 1
				explored[z*grid+x] = 1

func _compare_sight() -> void:
	var brain = load("res://scripts/ai.gd").new()
	brain.setup(2,41)
	var timings := [[],[]]
	for trial in 8:
		var expected := []
		var actual := []
		for mode in ([0,1] if trial%2 == 0 else [1,0]):
			var start := Time.get_ticks_usec()
			if mode == 0:
				var observers: Array = brain._mine_units() + brain._mine_buildings()
				for enemy in game.units:
					if not enemy.alive or not game.enemies(2,enemy.owner_id) or enemy.has_meta("truce"):
						continue
					for observer in observers:
						if (game.flat_dist(observer.position,enemy.position) <= observer.def.sight * game.sight_mult
								and enemy.detectable_from(observer.position)):
							expected.append(enemy)
							break
			else:
				actual = brain._spotted_units()
			if trial >= 2:
				timings[mode].append((Time.get_ticks_usec()-start)/1000.0)
		check(actual == expected,"Sichtkontakte und Reihenfolge wie bei vollständiger Sichtprüfung")
	brain.free()
	print("SICHT ",troops.size()," Referenz ms ",timings[0]," Vorauswahl ms ",timings[1])

func _restore_march(states: Array) -> void:
	for i in troops.size():
		var u = troops[i]
		var s = states[i]
		u.transform = s[0]
		u.heading = s[1]
		u.want = s[2]
		u.speed_now = s[3]
		u._ground_sample = s[4]
		u.group_speed = s[5]
	game.close_valid = false

func _bench_motion(phase := "Kontakt") -> void:
	# Auf denselben Marschzustand zurücksetzen, ohne weitere Szenenprozesse.
	var module: Callable = game.native_motion
	var group: Callable = game.native_group
	var compare_contacts: bool = current_scene.args.has("compare-contacts")
	var previous_contacts: bool = game.group_contacts
	var compare_group: bool = current_scene.args.has("compare-group") or compare_contacts
	if compare_group:
		check(group.is_valid(),"Gruppenmodul verfügbar")
	check(module.is_valid() and not game.verify_motion,"Beide Bewegungsvarianten verfügbar")
	if not module.is_valid() or game.verify_motion:
		return
	var states := []
	for u in troops:
		states.append([u.transform,u.heading,u.want,u.speed_now,u._ground_sample,u.group_speed])
	var timings := [[],[]]
	var reference := 0
	for trial in 8:
		var mode := (trial+trial/2)%2
		game.native_motion = module if mode or compare_group else Callable()
		game.native_group = group if compare_group and (mode or compare_contacts) else Callable()
		if compare_contacts:
			game.group_contacts = bool(mode)
		_restore_march(states)
		# Der isolierte Test wiederholt den Bewegungswunsch ohne neue Wegbefehle.
		for u in troops:
			u.group_speed = -1.0
		var elapsed := 0
		var trace := 0
		for tick in 12:
			var start := Time.get_ticks_usec()
			game.refresh_unit_index(1.0/60)
			if not compare_group:
				start = Time.get_ticks_usec()
			for u in troops:
				u._integrate(1.0/60)
			elapsed += Time.get_ticks_usec()-start
			for u in troops:
				trace = hash([trace,u.position,u.heading,u.want,u.speed_now])
		if trial == 0:
			reference = trace
		check(trace == reference,"Bewegung in allen zwölf Schritten gleich")
		if trial >= 2:
			timings[mode].append(elapsed/12000.0)
	_restore_march(states)
	game.native_motion = module
	game.native_group = group
	game.group_contacts = previous_contacts
	if compare_contacts:
		print("KONTAKTE ",phase," ",troops.size()," einzeln ms ",timings[0]," Gruppe ms ",timings[1])
	elif compare_group:
		print("VERBAND ",phase," ",troops.size()," Einzeln ms ",timings[0]," Gruppe ms ",timings[1])
	else:
		print("MARSCH ",troops.size()," Skript ms ",timings[0]," C++ ms ",timings[1])

func _compare_support() -> void:
	var queries := troops.filter(func(u): return u.def.horde)
	var expected := []
	var timings := [[],[]]
	for trial in 8:
		var fast := (trial+trial/2)%2
		var results := []
		var start := Time.get_ticks_usec()
		for u in queries:
			if fast:
				results.append(game.has_horde_support(u))
			else:
				var count := 0
				for other in game.units_near(u.position,7.0):
					if other != u and other.owner_id == u.owner_id and other.def.horde:
						count += 1
				results.append(count >= 4)
		var elapsed := Time.get_ticks_usec()-start
		if trial == 0:
			expected = results
		check(results == expected,"Gruppenbonus wie bei vollständiger Umgebungssuche")
		if trial >= 2:
			timings[fast].append(elapsed/1000.0)
	print("BONUS ",queries.size()," Referenz ms ",timings[0]," Raster ms ",timings[1])

func _compare_grid() -> void:
	game.close_valid = false
	game.refresh_unit_index()
	for u in troops:
		game.contacts(u)
	var cached := []
	for u in troops:
		cached.append(u.close_candidates)
	var snapshot = game._indexed_units
	game.refresh_unit_index()
	check(is_same(snapshot,game._indexed_units),"Stand übernimmt Raster")
	for i in troops.size():
		var u = troops[i]
		var factor := 1.0 if u.is_vehicle else 0.85
		var bound: float = (u.radius+game._largest_radius)*factor+0.001+2.0*game.CLOSE_PAD
		if bound < u.radius+3.5:
			check(cached[i] != null and is_same(cached[i],u.close_candidates),"Stand übernimmt Kandidaten")
		else:
			check(game.contacts(u) == game.units_near(u.position,u.radius+3.5,u.radius),"Große Radien nutzen Umgebungssuche")
	check(game.close_valid,"Feinraster aktiv")
	for i in troops.size():
		var u = troops[i]
		u.position += Vector3(0.35 if i%2 else -0.35,0,0.27)
	check(game.close_valid,"Reserve für normale Bewegung")
	for u in troops:
		var expected = game.units_near(u.position,u.radius+3.5,u.radius)
		check(game.separation_neighbours(u.position,u.radius) == expected,"Abstände und Reihenfolge")
		var contacts := func(other):
			return other != u and game.flat_dist(u.position,other.position) < (u.radius+other.radius)*(1.0 if u.is_vehicle and other.is_vehicle else 0.85)
		check(game.contacts(u).filter(contacts) == expected.filter(contacts),"Zwischenspeicher erhält Berührungen und Reihenfolge")
	troops[0].position += Vector3(1.1,0,0)
	check(not game.close_valid,"Großer Positionswechsel verwirft Feinraster")
	game.refresh_unit_index()
	check(game.close_valid,"Raster nach Positionswechsel erneuert")
	check(troops[0].close_candidates == null,"Alte Kandidaten verworfen")

func _check_target_teams() -> void:
	# Vor dem ersten Spawn ein einzelnes Gebäude ohne konkurrierende Ziele prüfen.
	var building := {"alive":true, "owner_id":1, "position":origin, "radius":1.0, "def":{"weapon":null}}
	game.buildings.append(building)
	var pos := origin + Vector3.RIGHT*5.0
	check(game.find_target(0,pos,10.0,false,true) == building,"Gegnerisches Gebäude erkannt")
	game.players[0].team = 1
	game.players[1].team = 1
	check(game.find_target(0,pos,10.0,false,true) == null,"Teamwechsel sofort berücksichtigt")
	game.players[0].team = 0
	game.players[1].team = 0
	game.players[1].neutral = true
	check(game.find_target(0,pos,10.0,false,true) == null,"Neutrales Gebäude ignoriert")
	game.players[1].erase("neutral")
	check(game.find_target(0,pos,10.0,false,true) == building,"Ziel nach Ende der Neutralität erkannt")
	game.buildings.pop_back()

func _compare_targets() -> void:
	# Vorherige, vollständige Suche als Referenz, auch für Gleichstände.
	# Die Szene enthält Bodeneinheiten und keine Gebäude.
	var allies: int = game.players[0].team
	var partner: int = game.players[2].team
	game.players[0].team = 1
	game.players[2].team = 1
	troops[1].set_meta("truce",true)
	troops[3].target_marks[2] = game.time+1.0
	game.invalidate_search()
	var hits: int = game.shortlist_hits
	var expected := []
	var start := Time.get_ticks_usec()
	for u in troops:
		var best = null
		var lowest := INF
		for other in game.units_near(u.position,22.0):
			if not game.enemies(u.owner_id,other.owner_id) or other.has_meta("truce"):
				continue
			if other.stealthed and not other.detectable_from(u.position):
				continue
			var d: float = game.flat_dist(u.position,other.position)-other.radius
			if d < 1.0 or d > 20.0:
				continue
			var score := d-(4.0 if other.def.weapon != null else 0.0)
			if other.marked_for(u.owner_id):
				score -= 7.0
			if score < lowest:
				best = other
				lowest = score
		expected.append(best)
	var reference := Time.get_ticks_usec()-start
	start = Time.get_ticks_usec()
	for i in troops.size():
		var u = troops[i]
		check(game.find_target(u.owner_id,u.position,20.0,true,true,1.0) == expected[i],"Zielwahl mit Bündnis und Markierung")
	print("ZIELE ",troops.size()," Referenz ms ",reference/1000.0," Index ms ",(Time.get_ticks_usec()-start)/1000.0)
	if game.native_search.is_valid():
		print("Vorauswahl ",game.shortlist_hits-hits)
		check(game.shortlist_hits>hits,"Vorauswahl verwendet")
		# Derselbe Zustand und dieselben Abfragen, mit wechselnder Reihenfolge.
		var module: Callable = game.native_search
		var timings := [[],[]]
		for pass_id in 6:
			var mode := (pass_id+pass_id/2)%2
			game.native_search = module if mode else Callable()
			start = Time.get_ticks_usec()
			for i in troops.size():
				var u = troops[i]
				check(game.find_target(u.owner_id,u.position,20.0,true,true,1.0) == expected[i],"Gegenprobe")
			timings[mode].append((Time.get_ticks_usec()-start)/1000.0)
		game.native_search = module
		print("VERGLEICH ",troops.size()," Skript ms ",timings[0]," C++ ms ",timings[1])
		# Die ersten acht Kandidaten sind hier alle ungültig. Eine weitere
		# Einheit muss durch die vollständige Suche erreicht werden.
		var p: Vector3 = troops[0].position
		var saved := []
		for i in range(1,troops.size(),2):
			saved.append(troops[i].position)
			troops[i].position = p+Vector3(2.0 if i < 19 else 10.0,0,0)
		game.refresh_unit_index()
		var before: int = game.shortlist_hits
		var actual = game.find_target(0,p,20.0,true,true,5.0)
		game.native_search = Callable()
		var reference_target = game.find_target(0,p,20.0,true,true,5.0)
		game.native_search = module
		check(actual != null and actual == reference_target and before == game.shortlist_hits,"Rückfall bei ungültiger Vorauswahl")
		for i in range(1,troops.size(),2):
			troops[i].position = saved[i/2]
		game.refresh_unit_index()
	troops[1].remove_meta("truce")
	troops[3].target_marks.erase(2)
	game.invalidate_search()
	game.players[0].team = allies
	game.players[2].team = partner
