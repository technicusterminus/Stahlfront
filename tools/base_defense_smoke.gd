extends SceneTree
## godot --headless --fixed-fps 60 --script res://tools/base_defense_smoke.gd -- --seed=41
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("ABWEHR FEHLER ", label)

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	game.difficulty = 1
	game.faction_openings = true
	game.time = 360.0
	var start: Vector2 = current_scene.starts_all.front()
	var center: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
	var sides := ["west","red","shadow"]
	for i in 3:
		var cell: Vector2i = game.nearest_free(center + Vector2i(12*i,0))
		game.add_player(sides[i],true,game.cell_center(cell))
		game.spawn_building(sides[i]+"_hq",i,cell,true)
	for pid in 3:
		var home: Vector3 = game.players[pid].start
		var cell: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(0, -8))
		var barracks = game.spawn_building(sides[pid]+"_barracks",pid,cell,true)
		var reserve = load("res://scripts/ai.gd").new()
		reserve.setup(pid,41)
		game.players[pid].attacked_at = game.time
		game.players[pid].attacked_pos = home
		reserve._production()
		check(barracks.queue == [sides[pid]+"_inf"],"Verstärkung bei ungeschützter Basis")
		reserve._production()
		check(barracks.queue.size() == 1,"Laufenden Auftrag nicht doppelt bestellen")
		game.time += 9.0
		check(not reserve._reinforce_base(),"Werftpause endet nach dem Alarm")
		reserve.free()
		var squad := []
		for i in 10:
			squad.append(game.spawn_unit(sides[pid]+"_inf",pid,home + Vector3(i*2,0,10)))
		for step in [1,2]:
			var opponent: int = (pid+step)%3
			for p in game.players:
				p.alive = p.id == pid or p.id == opponent
			for u in squad:
				u.cmd_stop()
			var brain = load("res://scripts/ai.gd").new()
			brain.setup(pid,41)
			brain.next_attack = 0.0
			game.players[pid].attacked_at = game.time
			game.players[pid].attacked_pos = home + Vector3(0,0,12)
			check(not brain._reinforce_base(),"Genug Verteidiger für reguläre Produktion")
			brain._military()
			check(brain.base_guards.size() == 3,"drei Verteidiger")
			check(brain.attackers.size() == 7 and brain.target_pid == opponent,"Gegenangriff auf den aktiven Gegner")
			for u in squad.slice(0,3):
				check(brain.base_guards.has(u) and not brain.attackers.has(u) and u.dest == game.players[pid].attacked_pos,"kurze Anfahrt und unveränderter Auftrag")
			brain._military()
			check(brain.base_guards.size() == 3,"Alarm bleibt im nächsten Denkzyklus aktiv")
			game.time += 9.0
			brain._military()
			check(brain.base_guards.is_empty(),"Freigabe nach dem Alarm")
			print("ABWEHR ",sides[pid]," gegen ",sides[opponent]," Welle ",brain.attackers.size())
			brain.free()
		if sides[pid] == "shadow":
			_check_shadow(game,pid,home,squad)
		else:
			_check_reserve(game,pid,home,squad)
	print("ABWEHR Fehler ",failures)
	quit(1 if failures else 0)

func _check_reserve(game,pid: int,home: Vector3,squad: Array) -> void:
	for player in game.players:
		player.alive = true
	for u in squad:
		u.cmd_stop()
	var brain = load("res://scripts/ai.gd").new()
	brain.setup(pid,41)
	brain.next_attack = 0.0
	for i in 10:
		squad.append(game.spawn_unit(game.players[pid].faction+"_inf",pid,home+Vector3(i,0,25)))
	brain._military()
	check(brain.attackers.size() == 10 and not brain.attackers.has(squad[0]),"Nahe Hälfte bleibt bei zwei Gegnern zurück")
	var credits: float = game.players[pid].credits
	game.players[pid].credits = 0.0
	var assets: float = brain._force_value(pid)
	game.players[pid].credits = 1000000.0
	check(is_equal_approx(brain._force_value(pid),assets*1.35),"Produktionswert begrenzt den Einfluss der Rücklagen")
	game.players[pid].credits = credits
	brain.free()

func _check_shadow(game, pid: int, home: Vector3, squad: Array) -> void:
	var brain = load("res://scripts/ai.gd").new()
	brain.setup(pid,41)
	brain.opening_training["shadow_factory"] = brain.OPENING_TRAINING["shadow_factory"].size()
	brain.first_bike_raid = false
	brain.shadow_midgame = true
	var p: Dictionary = game.players[pid]
	p.credits = 9300.0
	p.res.merge({"wood":825.0,"iron":519.0,"oil":479.5,"gold":0.0},true)
	var jobs := []
	for i in 4:
		jobs.append(brain._harvest_kind(i))
	check(jobs == ["supply","supply","supply","gold"],"Goldsuche erhält laufende Einnahmen")
	p.res.oil = 420.0
	check(brain._harvest_kind(2) == "oil" and brain._harvest_kind(1) == "supply","Nur ein Fahrer wechselt auf Öl")
	p.credits = 300.0
	check(brain._harvest_kind(3) == "supply","Kein Goldauftrag bei Geldmangel")
	check(brain._shadow_reserve(7,7) == 0 and brain._shadow_reserve(80,7) == 12,"Mindestwelle und Reservegrenze")
	var cell: Vector2i = game.nearest_free(game.world_to_cell(home) + Vector2i(0,8))
	game.spawn_building("shadow_supply",pid,cell,true)
	for i in 15:
		squad.append(game.spawn_unit("shadow_inf",pid,home+Vector3(i,0,6)))
	for u in squad:
		u.cmd_stop()
	brain.next_attack = 0.0
	brain._military()
	check(brain.attackers.size() == 20,"20 von 25 Einheiten rücken aus")
	check(squad.filter(func(u): return u.order == "guard" and not brain.attackers.has(u)).size() == 5,"Fünf Wachposten bleiben beim Lager")
	for player in game.players:
		player.alive = true
	_check_scouting(game,brain)
	for u in squad:
		u.cmd_stop()
	brain.attackers.clear()
	var academy = brain._first_building("barracks")
	academy.queue.clear()
	p.credits = 9300.0
	brain._production()
	check(brain._rebuild_fund and not academy.queue.is_empty(),"Überschuss erlaubt Ausbildung und Rücklage")
	academy.queue.clear()
	p.credits = 1750.0
	brain._production()
	check(academy.queue.is_empty() and p.credits == 1750.0,"Normale Produktion schont die Rücklage")
	check(brain._economic_floor() == 1750.0,"Preis für neues Lager und Arbeiter bleibt verfügbar")
	p.res.iron = 100.0
	p.res.oil = 100.0
	p.res.wood = 100.0
	check(brain._harvest_kind(0) == "supply" and brain._harvest_kind(1) == "supply","Zwei Fahrer finanzieren die Erholung")
	check(brain._harvest_kind(2) == "iron" and brain._harvest_kind(3) == "oil" and brain._harvest_kind(4) == "wood","Rohstoffe bei knappen Vorräten nachfüllen")
	p.res.merge({"wood":825.0,"iron":519.0,"oil":479.5},true)
	check(brain._harvest_kind(2) == "supply" and brain._harvest_kind(3) == "supply","Keine Rohstofffahrten bei gefülltem Lager und knapper Kasse")
	p.attacked_at = -99.0
	brain.wave = 0
	brain.next_attack = game.time + 60.0
	brain.shadow_midgame = false
	brain._military()
	check(brain.attackers.is_empty() and squad.any(func(u): return u.order == "guard" and u.dest != u.position),"Vor der ersten Welle verteilen sich freie Truppen")
	brain.shadow_midgame = true
	brain.next_attack = game.time
	brain._military()
	check(brain.attackers.size() == 12,"Bei zwei Gegnern bleiben 13 von 25 Einheiten zurück")
	var posts := {}
	for u in squad:
		if u.order == "guard":
			posts[u.dest] = true
	check(posts.size() > 1,"Mehrere Wachposten beim Ausrücken")
	var wave_before: int = brain.wave
	brain.next_attack = game.time
	p.attacked_at = game.time
	p.attacked_pos = home
	var intruders := []
	for i in 5:
		intruders.append(game.spawn_unit("red_inf",1,home + Vector3(i,0,4)))
	brain._military()
	check(brain.base_guards.size() > 3 and brain.wave == wave_before,"Sichtbarer Großangriff bindet Reserve und verschiebt Welle")
	check(brain.base_guards.all(func(u): return not brain.attackers.has(u)),"Keine Doppelbelegung der Verteidiger")
	for u in intruders:
		u.alive = false
	game.time += 9.0
	brain._military()
	check(brain.base_guards.is_empty() and brain.wave == wave_before,"Bei knapper Kasse bleibt die kleine Reserve zu Hause")
	p.credits = 3500.0
	p.logistics_hit_at = game.time
	p.logistics_hit_pos = home
	brain._military()
	check(brain.wave == wave_before,"Frischer Logistiktreffer verschiebt die zweite Welle")
	game.time += 15.0
	brain._military()
	check(brain.wave > wave_before,"Gegenangriff nach Entwarnung und Erholung")
	var smelt_start: float = p.res.steel
	p.smelt_t = 0.0
	game._smelt(1.0)
	check(p.res.steel == smelt_start + 1.0,"Ein fertiges Lager erzeugt einen Stahl")
	# Rot hat mehr Objekte, Westbund den höheren Wiederbeschaffungswert.
	for i in 4:
		game.spawn_unit("west_tank",0,game.players[0].start + Vector3(0,0,10+i*3))
	for i in 5:
		game.spawn_unit("red_inf",1,game.players[1].start + Vector3(0,0,10+i*3))
	check(game.player_strength(0) < game.player_strength(1),"Testaufstellung hat unterschiedliche Kopfzahlen")
	brain._repick_target()
	check(brain.target_pid == 0,"Höherer Bestandswert trotz geringerer Kopfzahl")
	game.players[0].team = 2
	p.team = 2
	brain._repick_target()
	check(brain.target_pid == 1,"Verbündeter bleibt von der Gegnerwahl ausgeschlossen")
	brain.shadow_midgame = false
	var worker = game.spawn_unit("shadow_dozer",pid,home+Vector3(0,0,10))
	p.credits = 5000.0
	check(not brain._try_shadow_outpost(worker),"Im Duell gilt der bisherige Ausbauplan")
	p.team = 0
	p.credits = 2000.0
	check(not brain._try_shadow_outpost(worker),"Keine Außenstelle ohne finanziellen Spielraum")
	p.credits = 5000.0
	var first = brain._first_building("supply")
	var built: bool = brain._try_shadow_outpost(worker)
	check(built and brain._count_role("supply") == 2,"Bauauftrag für eine zweite Einnahmequelle")
	if built:
		check(p.credits == 3500.0 and worker.order == "build","Baupreis abgebucht und Arbeiter unterwegs")
		check(game.flat_dist(first.position,worker.build_target.position) > 30.0,"Räumlich getrennte Lager")
		game.time += 15.0
		worker.build_target.alive = false
		check(not brain._try_shadow_outpost(worker) and p.credits == 3500.0,"Kein sofortiger Neubau nach Verlust")
		brain.shadow_midgame = true
		first.alive = false
		p.logistics_hit_at = game.time
		p.logistics_hit_pos = first.position
		worker.cmd_build(academy)
		p.credits = 1499.0
		brain._recover_supply([worker])
		check(p.credits == 1499.0 and brain._count_role("supply") == 0,"Kein kostenloser Wiederaufbau")
		p.credits = 1500.0
		brain._recover_supply([worker])
		var replacement = worker.build_target
		check(replacement != academy and brain._count_role("supply") == 1 and p.credits == 0.0,"Letztes Lager geht vor Reparatur")
		if replacement != academy:
			check(brain._economic_floor() == 250.0,"Bezahlte Baustelle gibt das Lagerbudget frei")
			check(game.flat_dist(replacement.position,p.logistics_hit_pos) >= 32.0,"Wiederaufbau abseits des Beschusses")
			p.credits = 1500.0
			brain._recover_supply([worker])
			check(p.credits == 1500.0,"Keine doppelte Baustelle")
			replacement.construct(30.0)
			var drivers: Array = brain._mine_units().filter(func(u): return u.def.role == "harvester")
			check(replacement.complete and drivers.size() == 1,"Fertiges Ersatzlager startet wieder mit Fahrer")
			for driver in drivers:
				driver.alive = false
			p.logistics_hit_pos = replacement.position
			brain._economy()
			check(replacement.queue == ["shadow_harv"] and p.credits == 1000.0,"Ersatzfahrer nach Entwarnung sofort bestellt")
			_check_remote_base(game,brain,worker,replacement)
	brain.free()

func _check_remote_base(game,brain,worker,store) -> void:
	var p: Dictionary = game.players[brain.pid]
	var hq = brain._first_building("hq")
	check(game.flat_dist(store.position,hq.position) >= 70.0,"Rückzugsort außerhalb der Hauptbasis")
	worker.cmd_stop()
	worker.position = store._exit_point()
	p.credits = 0.0
	hq.hp = hq.max_hp*0.4
	brain._construction()
	check(worker.order == "idle","Ein Arbeiter bleibt bei der Außenstelle")
	hq.alive = false
	game.players[1].alive = false
	p.credits = 1999.0
	brain._construction()
	check(p.credits == 1999.0 and brain._count_role("hq") == 0,"Kein Gratis-Versteck nach Basisverlust")
	p.credits = 2000.0
	brain._construction()
	check(p.credits == 0.0 and brain._count_role("hq") == 1 and worker.order == "build","Ersatzversteck auch nach Ausscheiden eines Gegners")
	if worker.order == "build":
		check(game.flat_dist(worker.build_target.position,store.position) < 32.0,"Neue Zentrale am aktiven Lager")
		worker.build_target.construct(60.0)
		p.credits = 250.0
		brain._construction()
		var next = brain._first_building("hq")
		check(next != null and next.queue == ["shadow_dozer"],"Neue Zentrale bildet Arbeiter aus")

func _check_scouting(game,brain) -> void:
	var previous_units: Array = game.units
	var previous_buildings: Array = game.buildings
	var previous_reveals: Array = game.reveals
	game.units = []
	game.buildings = []
	game.reveals = []
	for i in 3:
		game.buildings.append({"alive":true,"owner_id":0,"position":Vector3(i*3,0,0)})
	check(brain._cluster_target() != null and brain._cluster_target(true) == null,"Unbeobachtete Basis nur für Erkundung")
	game.reveals.append({"pid":1,"until":game.time+1.0,"pos":Vector3.ZERO,"radius":10.0})
	check(brain._cluster_target(true) == null,"Gegnerische Aufklärung liefert keine Sicht")
	game.reveals[0].pid = brain.pid
	check(brain._cluster_target(true) != null,"Eigene Aufklärung gibt Ziel frei")
	game.reveals[0].until = game.time-1.0
	check(brain._cluster_target(true) == null,"Abgelaufene Aufklärung gibt keine Sicht")
	game.units = previous_units
	game.buildings = previous_buildings
	game.reveals = previous_reveals
