extends SceneTree
## Beweist, dass der Einheitentakt in C++ (native/tick.h) dasselbe rechnet wie GDScript.
## Zweimal starten, einmal mit --script-tick, dann die Ausgaben vergleichen:
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/tick_compare.gd -- --seed=41 --takte=1500
## Geprüft wird jede Skriptvariable jeder Einheit, nicht nur Ort und Lebenspunkte.
## --autostart --map=41 --aiseed=41 (oder --mission=c3 --missionauto): ganze Partie gegen die KI statt gemischtem Gefecht.
## Mit --truppen=180 kommen dort Zusatztruppen dazu, denn C++ rechnet erst ab 80 Einheiten.
## --raster: stellt zusätzlich in jedem dritten Takt das Raster und die Umgebungssuchen aus C++ (native/grid.h)
## denen aus GDScript gegenüber, am selben Zustand und im selben Lauf.
## --script-crowd statt --script-tick prüft genauso die Fernmodelle (native/crowd.h).
## --marsch: dazu kurze Wege aus eng gesetzten Wegpunkten, auch quer durch Hindernisse, und seltene Zustände wie Deckung
## oder Betäubung. Ohne das kommt beides kaum vor.
## --krater: dazu Einschläge unter Soldaten, die leicht unter Beschuss stehen. Sie ducken sich dann, ohne niedergehalten zu sein.
## --zeige=312: gibt in diesem Takt alle Werte aus, um die erste Abweichung zu finden.

# Reine Darstellung oder Zwischenspeicher des jeweiligen Rechenwegs.
const SKIP := ["_anim_frame","_anim_rest","_foot_state","_foot_speed","_foot_stride","_pose_heading",
	"_infantry_detail","_last_animated_shot","_previous_visual_speed","_previous_visual_heading","_suspension_pitch",
	"_suspension_velocity","_lean","_steer_heading","_wheel_angle","_idle_turret_t","_fly_cur","_bank","_flash_t",
	"_dust_t","_wash_t","_exhaust_t","_parked_t","_spark_t","_shield_fx_t","_weld_t","close_candidates","_damage_stage",
	"_ground_sample","_surface_normal","tilt_n","group_speed","group_goal","tick_odd"]
var game
var defs
var names: Array = []
var distant := 0
var shared := 0
var riding := 0
var grid_checks := 0
var grid_errors := 0
var orders := RandomNumberGenerator.new()
var sites: Array = []       # im Bau: Werden mitten im Lauf fertig und heilen dann
var ranks := {}
var promoted := 0
var built := 0
var fallen := 0
var finished := 0

func _initialize() -> void:
	_run()

func _run() -> void:
	seed(41)   # Missionen würfeln ihre Aufstellung beim Laden
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	defs = root.get_node_or_null("Defs")
	if defs == null:
		defs = load("res://scripts/defs.gd")
	var args: Dictionary = current_scene.args
	var ticks := int(args.get("takte","1500"))
	var show := int(args.get("zeige","-1"))
	var battle := not args.has("autostart") and not args.has("mission")
	if battle:
		_battle(int(args.get("seed","41")))
	else:
		while not game.running:
			await process_frame
		seed(41)
		orders.seed = 41
		_troops(int(args.get("truppen","0")),game.units[0].position if not game.units.is_empty() else Vector3.ZERO)
	var mixed := battle or args.has("truppen")
	# Von weit oben, damit die Fernmodelle laufen: Nur dort kürzt C++ die Figur ab. --nah lässt die Kamera stehen.
	if not args.has("nah"):
		game.cam.set_process(false)
		game.cam.position = game.units[0].position
		game.cam.pitch = deg_to_rad(-49)
		game.cam.dist = 82.0
		game.cam._apply()
	var total := 0
	for tick in ticks:
		await physics_frame
		if args.has("raster") and tick%3 == 0:
			_compare_grid()
		# physics_frame kommt vor dem Takt: Hier steht der Stand nach dem vorigen.
		var state := _state(tick == show)
		total = hash([total,state])
		_watch(tick)
		if tick%25 == 0 or tick == show or args.has("jeder"):
			riding = maxi(riding,game.units_root.get_children().filter(func(o): return o.get("carrier") != null).size())
			print("TAKT ",tick," ",state," Einheiten ",game.units.size())
		if mixed and tick%45 == 20:
			_shuffle_orders()
		if args.has("marsch") and tick%15 == 7:
			_short_paths()
		if args.has("krater") and tick%12 == 3:
			game.field_cover.enabled = tick%48 != 39
			_craters()
		if args.has("marsch") and tick%5 == 1:
			_rare_states()
		if mixed and tick%45 == 5:
			# Nur umsortieren, ohne neue Einheit: Die Zahl der Kinder bleibt gleich.
			for i in 40:
				game.units_root.reorder(game.units[orders.randi()%game.units.size()])
	print("ENDE ",total," C++ ",game.unit_ticks," Schüsse ",game.shot_ticks," Suchen ",game.scan_ticks," Salven ",game.fire_ticks," im Durchbruch ",game.rush_ticks," zurück auf den Weg ",game.rejoin_ticks," Wegpunkte ",game.point_ticks,
		" abgewiesene Aufrufe ",game.failed_calls," danach abgegeben ",game.rest_ticks,
		" befördert ",promoted," Gebäude gefallen ",fallen," fertig geworden ",finished," Mission ",game.mission != null," Fernmodelle ",distant," gemeinsam ",shared," mitgefahren ",riding," im Krater geduckt ",ducked)
	if args.has("raster"):
		print("RASTER Vergleiche ",grid_checks," Abweichungen ",grid_errors)
	quit(0 if grid_errors == 0 and game.failed_calls == 0 else 1)

## Stand von Raster und Suchen, wie ihn die Einheiten sehen.
func _grid_state() -> Array:
	var rows: PackedFloat64Array = game.group_result.duplicate()
	if not rows.is_empty():
		# Angaben von _native_index, für die Bewegung ohne Bedeutung.
		rows[3] = 0.0
		rows[4] = 0.0
	var state := [["Gruppe",var_to_bytes(rows)],["Reserve",game.close_valid,game._largest_radius,game._renew_close],
		["Einheiten",game.nids(game._indexed_units)]]
	for u in game.units:
		state.append(["Platz",u.index_order,u.index_position,u.group_slot])
	for i in game.units.size():
		var u = game.units[i]
		if i%5 == grid_checks%5:
			var r := 1.0+float(i%9)*4.0
			state.append(["Umgebung",r,game.nids(game.units_near(u.position,r))])
			state.append(["Abstand",r,game.nids(game.units_near(u.position,r,u.radius))])
			state.append(["Kameraden",r,game.nids(game.comrades_near(u.position,r,u.owner_id))])
			state.append(["Horde",game.has_horde_support(u)])
			state.append(["Trennung",game.nids(game.separation_neighbours(u.position,u.radius))])
			state.append(["Berührung",game.nids(game.contacts(u))])
	game._ensure_buckets()
	var cells: Array = game.buckets.keys()
	cells.sort()
	for cell in cells:
		state.append(["Zelle",cell,game.nids(game.buckets[cell]),game._bucket_owners.get(cell,0)])
	game._ensure_close_cells()
	cells = game._close_cells.keys()
	cells.sort()
	for cell in cells:
		state.append(["Feinzelle",cell,game.nids(game._close_cells[cell])])
	return state

func _compare_grid() -> void:
	if game.units.size() < 80 or not game.native_index.is_valid():
		return
	var native: Callable = game.native_index
	game.refresh_unit_index(1.0/60)
	if not game.grid_ready:
		return
	var fast := _grid_state()
	game.native_index = Callable()
	game.refresh_unit_index(1.0/60)
	var slow := _grid_state()
	game.native_index = native
	grid_checks += 1
	if fast.size() != slow.size() or var_to_bytes(fast) != var_to_bytes(slow):
		grid_errors += 1
		for i in mini(fast.size(),slow.size()):
			if grid_errors <= 3 and var_to_bytes(fast[i]) != var_to_bytes(slow[i]):
				print("RASTER Abweichung ",str(fast[i]).left(300)," <> ",str(slow[i]).left(300))
				break

func _battle(number: int) -> void:
	seed(number)
	orders.seed = number
	var start: Vector2 = current_scene.starts_all.front()
	var origin: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	for faction in ["west","red","shadow"]:
		game.add_player(faction,false,origin)
	game.rng.seed = number
	game.faction_openings = number%2 == 1
	if number%3 == 0:
		game.players[0].team = 1
		game.players[2].team = 1
	game.hud.hide()
	game.spectator = true
	_troops(240,origin)
	_bases(origin)
	game.running = true

## Was ein Schuss nebenbei auslösen kann: Beförderung, freie Zellen nach einem Einsturz, eigenes Ziel gefallen.
## Dazu Kraftwerk, Propagandazentrum und Lazarett der Allianz für die Heilung.
func _bases(origin: Vector3) -> void:
	for site in [["red_power",1,true],["red_tech",1,false],["red_aid",1,false],["west_barracks",0,true],
			["red_barracks",1,true],["shadow_barracks",2,true]]:
		var angle: float = TAU*site[1]/3.0
		var middle: Vector3 = origin+Vector3(cos(angle),0,sin(angle))*20.0
		var place = null
		for k in 160:
			var at := middle+Vector3(cos(k*0.7),0,sin(k*0.7))*k*0.25
			var cell: Vector2i = game.world_to_cell(at)
			if game.can_place(site[0],cell,site[1]).is_empty():
				place = cell
				break
		if place == null:
			print("Kein Platz für ",site[0])
			continue
		var b = game.spawn_building(site[0],site[1],place,site[2])
		built += 1
		if not site[2]:
			b.max_hp = 9000.0   # Soll den Beschuss bis zur Fertigstellung überstehen.
			b.hp = 9000.0
			sites.append(b)
		elif site[0] != "red_power":
			b.hp = 90.0
	for i in game.units.size():
		var u = game.units[i]
		if u.rank < 3:
			u.xp = maxf(u.def.cost,100)*[1.0,3.0,6.0][u.rank]-1.0   # Der nächste Abschuss befördert.
		if i%4 == 1:
			u.hp = u.max_hp*0.08
		if i%6 == 5:
			var near = null
			for b in game.buildings:
				if game.enemies(u.owner_id,b.owner_id) and b.hp < 100.0 and (near == null or
						game.flat_dist(u.position,b.position) < game.flat_dist(u.position,near.position)):
					near = b
			if near != null and u.weapon != null:
				u.cmd_attack(near)

func _watch(tick: int) -> void:
	if tick in [30,60] and not sites.is_empty():
		var site = sites.pop_front()
		if is_instance_valid(site) and site.alive:
			site.finish(true)
			finished += 1
	for u in game.units:
		var id: int = game.nid(u)
		if u.rank > ranks.get(id,u.rank):
			promoted += 1
		ranks[id] = u.rank
	fallen = maxi(fallen,built-game.buildings.size())

func _troops(count: int, origin: Vector3) -> void:
	var kinds := {}
	for id in defs.units:
		var d: Dictionary = defs.units[id]
		if not d.get("naval",false):
			kinds.get_or_add(d.faction,[]).append(id)
	var sides: int = mini(game.players.size(),3)
	for i in count:
		var pid := i%sides
		var list: Array = kinds[game.players[pid].faction]
		var foot: Array = list.filter(func(id): return not defs.units[id].get("vehicle",false) and defs.units[id].armor == "inf")
		var id: String = list[(i/3)%list.size()] if i%4 == 0 else foot[(i/3)%foot.size()]
		var angle := TAU*pid/sides
		var at := origin+Vector3(cos(angle),0,sin(angle))*(9.0+(i/3%8)*1.7)+Vector3((i/24-5)*1.6,0,(i%5)*1.3)
		var u = game.spawn_unit(id,pid,at)
		u.rank = orders.randi()%4
		if i%5 == 0:
			u.hp = u.max_hp*0.6
		if i%7 == 0:
			u.regen = 0.015
		if i%6 == 0:
			u.suppress = 0.9
			u.pinned = true
		if i%8 == 0 and not u.is_vehicle:
			u.max_shield = 60.0
			u.shield = 10.0

func _shuffle_orders() -> void:
	for u in game.units:
		if orders.randf() > 0.3:
			continue
		var p: Vector3 = u.position+Vector3(orders.randf_range(-16,16),0,orders.randf_range(-16,16))
		# Haltungen, die außerhalb des Takts ausgelöst werden: Hinwerfen, Ducken, Verarzten, schwere Wunde.
		if u._infantry_detail != null:
			match orders.randi()%9:
				0: u._dive_at = game.time+0.1
				1: u._brace_at = game.time+0.1
				2: u.treating_until = game.time+0.55
				3: u.hp = minf(u.hp,u.max_hp*0.3)
		match orders.randi()%9:
			0:
				u.cmd_move(p)
				u.march_speed = u.def.speed*0.6
				u._close_pass_until = game.time+1.0
				if not u.path.is_empty():
					# Gilt fast schon als festgefahren.
					u._progress_point = u.path[0]
					u._best_distance = 0.0
					u.stuck_t = 1.2
			1, 2: u.cmd_move(p,true)
			3: u.cmd_guard(p)
			4:
				# Knapp um die Entfernung, ab der eine stehende Einheit umkehrt.
				u.cmd_stop()
				u.guard_pos = u.position+Vector3(u.def.sight*orders.randf_range(1.4,1.8),0,0)
				if u.def.stealth:
					u._last_fire_t = game.time-2.6   # kurz bevor die Tarnung wieder anläuft
			5:
				var t = game.units[orders.randi()%game.units.size()]
				if game.enemies(u.owner_id,t.owner_id):
					u.cmd_attack(t)
			6:
				# Knapp um die Grenze, ab der die Einheit auf ihren Platz zurückkehrt.
				u._formation_slot = u.position+Vector3(orders.randf_range(1.2,3.6),0,0)
				u.target = null
				u.path.clear()
				u.slot_tries = orders.randi_range(-1,2)
			_:
				# Angriffsmarsch mit schon erfasstem Gegner, mal auf ihn zu, mal von ihm weg.
				if u.weapon != null:
					var t = null
					for other in game.units:
						if u.can_target(other) and game.flat_dist(u.position,other.position) < u.weapon.range+4.0:
							t = other
							break
					if t != null:
						var away: Vector3 = (u.position-t.position)*orders.randf_range(-2.0,2.0)
						u.cmd_move(u.position+Vector3(away.x,0,away.z),true)
						u.target = t
	_shuffle_tree()

func _short_paths() -> void:
	for u in game.units:
		if u.is_vehicle or u.flying or u.carrier != null or u.garrison >= 0 or orders.randf() > 0.4:
			continue
		var points: Array = []
		var at: Vector3 = u.position
		for i in orders.randi_range(1,5):
			at += Vector3(orders.randf_range(-2.6,2.6),0,orders.randf_range(-2.6,2.6))
			points.append(at)
		u.cmd_move(at,orders.randf() < 0.6)
		u.path = points
		if u.order == "attackmove" and orders.randf() < 0.3:
			# Gerade kein Ziel mehr, zurück auf den Marschweg.
			u.target = null
			u._resume = true
			u.scan_t = 0.2

var ducked := 0

func _craters() -> void:
	for i in 10:
		var u = game.units[orders.randi()%game.units.size()]
		if u.is_vehicle or u.flying or u.naval or u.carrier != null or u.garrison >= 0:
			continue
		game.terrain.craters.strike(game.terrain,u.position,4.2)
		for near in game.units_near(u.position,5.0):
			if not near.is_vehicle and not near.flying:
				near.pinned = false
				near.suppress = orders.randf_range(0.05,0.4)

## Der Schutz nach einer Bergung wirkt nur bei wartenden Einheiten, deren Ziel außer Reichweite steht.
func _shelter() -> void:
	for u in game.units:
		if u.order not in ["idle","guard"] or u.weapon == null or u.is_vehicle or u.flying or game.time < u.shelter_until:
			continue
		for other in game.units:
			var beyond: float = game.flat_dist(u.position,other.position)-u.weapon.range
			if beyond > 1.0 and beyond < 8.0 and u.can_target(other):
				u.target = other
				u.shelter_until = game.time+0.2
				return

## Was C++ sich je Einheit merkt, wechselt hier einzeln und ohne Befehl im selben Takt. Ein Befehl ließe ohnehin alles
## neu lesen und verdeckte einen fehlenden Setter in scripts/unit.gd.
func _rare_states() -> void:
	for i in 24:
		var u = game.units[orders.randi()%game.units.size()]
		if u.is_vehicle or u.flying or u.carrier != null or u.garrison >= 0:
			continue
		match i%8:
			0: u.stun_until = game.time+0.2
			1: _shelter()
			2: u.path_wait = 4
			3:
				u.cover_until = game.time+0.6
				u.cover_goal = u.position+Vector3(orders.randf_range(-4,4),0,orders.randf_range(-4,4))
			4: u.max_shield = 40.0
			5: u.max_hp += 10.0
			6: u._dive_at = game.time
			7:
				if u.weapon != null:
					u.weapon = u.weapon.merged({"range":[6.0,24.0][orders.randi()%2]},true)

## Neue, gefallene, umsortierte, ein- und aussteigende Einheiten: Die Reihenfolge im Baum ist die Rechenreihenfolge.
func _shuffle_tree() -> void:
	var transport = load("res://scripts/transport.gd")
	for k in 3:
		var u = game.units[orders.randi()%game.units.size()]
		game.units_root.reorder(u)
		var twin = game.spawn_unit(u.def.id,u.owner_id,u.position+Vector3(orders.randf_range(-3,3),0,orders.randf_range(-3,3)))
		if k == 0:
			game.units_root.reorder(twin,orders.randi()%40)
	game.units[orders.randi()%game.units.size()].die(-1,null)
	for t in game.units.duplicate():
		if int(t.def.get("transport",0)) <= 0 or t.carrier != null:
			continue
		if t.passengers.is_empty():
			for u in game.comrades_near(t.position,14.0,t.owner_id):
				if transport.can_ride(u) and transport.free_seats(t) > 0:
					if orders.randf() < 0.5:
						transport.board(u,t)
					else:
						u.cmd_board(t)
		else:
			t.cmd_unload(t.position+Vector3(5,0,5))

func _plain(v):
	if typeof(v) == TYPE_OBJECT:
		return "#%d" % game.nid(v) if is_instance_valid(v) and v.has_meta("nid") else "-"
	if v is Array:
		return v.map(_plain)
	if v is Dictionary:
		return v.size()
	return v

func _state(show: bool) -> int:
	var all := []
	var lines := PackedStringArray()
	for u in game.units:
		if names.is_empty():
			for p in u.get_property_list():
				if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not SKIP.has(p.name):
					names.append(p.name)
		var values := [game.nid(u),u.transform]
		if u._foot_player != null:
			# Die gezeigte Haltung zählt mit, sonst fällt eine fehlende Bewegung nicht auf.
			var far: bool = u._infantry_detail != null and u._infantry_detail.visible
			values.append_array([u._foot_player.current_animation,u._foot_player.speed_scale,far,u._foot_state])
			distant += int(far)
			ducked += int(far and not u.pinned and u._foot_player.current_animation in ["Crouch","LowWalk","CoverShot"])
			shared += int(far and u._infantry_detail._shared)
			if far and u._infantry_detail.is_visible_in_tree():
				values.append(u._infantry_detail.get_instance_shader_parameter(&"row"))
		var u_values := []
		for n in names:
			u_values.append(_plain(u.get(n)))
		values.append(u_values)
		if u._foot_player != null and show:
			lines.append("WERT %d %s Haltung %s %s" % [values[0],u.def.id,u._foot_player.current_animation,u._foot_state])
		if show:
			for i in names.size():
				lines.append("WERT %d %s %s %s %x" % [values[0],u.def.id,names[i],str(u_values[i]),hash(var_to_bytes(u_values[i]))])
			lines.append("WERT %d %s transform %s" % [values[0],u.def.id,u.transform])
		# Bytes statt hash(): Auch der kleinste Unterschied in einer Kommazahl zählt.
		all.append(hash(var_to_bytes(values)))
	for b in game.buildings:
		all.append(hash([b.position,b.hp]))
	if show:
		lines.append("ZUFALL %d" % game.rng.state)
		for b in game.buildings:
			lines.append("HAUS %s %s %s" % [b.def.get("id"),b.position,b.hp])
		var file := FileAccess.open(current_scene.args.get("datei","user://takt.txt"),FileAccess.WRITE)
		file.store_string("\n".join(lines))
		file.close()
	return hash([game.rng.state,all])
