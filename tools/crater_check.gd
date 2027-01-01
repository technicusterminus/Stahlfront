extends "res://tools/graphics_smoke.gd"
## --seed=41 --verify-motion. Kein Teleportieren während der Überfahrten.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const DT := 1.0/60.0
var owners := {}
var at: Vector3
var t

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.rng.seed = 41
	game.time = 10.0
	t = game.terrain
	var start: Vector2 = current_scene.starts_all[0]
	at = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	view(at,15.0,1.3,-22)
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	var fx = load("res://scripts/fx.gd")
	game.spectator = false
	game.fog_vis.fill(0)
	var before: int = game.rng.state
	var closed: PackedByteArray = t.blocked.duplicate()
	fx.explosion(at+Vector3.UP*9,4.2)
	fx.explosion(at,2.4,true)
	fx.explosion(at,4.2,false,"",false)
	t.craters.flush(t)
	check(t.craters.version==0,"Luft, Gift und rein optische Explosionen verformen nichts")
	game.powers._boom(at,4.2,false,8.0,1.0,"artillery",0)
	check(t.height_at(at.x,at.z)==at.y,"Keine Änderung im laufenden Takt")
	game.refresh_unit_index(DT)
	check(t.craters.version==1 and t.craters.depth(t,at)>0.54,"Verdeckter Einschlag verändert das Höhenraster")
	check(t.battle.scars.sample(at).r==0.0,"Keine Meldung durch den Kriegsnebel")
	game.spectator = true
	t.craters.reveal(t)
	check(t.battle.scars.sample(at).r>0.92,"Erkundung deckt den Krater auf")
	check(game.rng.state==before and t.blocked==closed,"Zufall und Wegenetz unverändert")
	var low: float = t.ground_y(at.x,at.z)
	check(is_equal_approx(low-at.y,t.battle.scars.vertex_offset(int(at.x+game.HALF),int(at.z+game.HALF))),"Grafik und Physik stimmen am Tiefpunkt überein")
	game.powers._boom(at,4.2,false,8.0,1.0,"artillery",0)
	game.refresh_unit_index(DT)
	check(is_equal_approx(low,t.ground_y(at.x,at.z)),"Kein unbegrenztes Absenken")
	var core := Vector3(at.x,low,at.z)
	check(game.field_cover.protected_from(core,at+Vector3.FORWARD*13),"Schutz hinter der Kante")
	check(not game.field_cover.protected_from(core,at+Vector3.FORWARD*13+Vector3.UP*4.5),"Überhöhter Schütze sieht in die Mulde")
	check(not game.field_cover.protected_from(core,core+Vector3.FORWARD*2),"Kein Schutz im selben Trichter")
	check(not game.field_cover.protected_from(at+Vector3.RIGHT*3.6,at+Vector3.FORWARD*13),"Kein Schutz oben am Rand")
	for id in VEHICLES:
		_cross(id,0.0,0.0)
		_cross(id,0.61,0.76)
		await process_frame
	for f in owners:
		for role in ["_inf","_at"]:
			await _foot(f,role)
	check(game.motion_errors==0,"C++ und Skript berechnen verschiedene Wege")
	if current_scene.args.has("verify-motion"):
		check(game.motion_steps>3000,"C++-Vergleich aktiv")
	_stationary(fx)
	print("KRATER 12 Fahrten, 6 Deckungsläufe, Bewegung ",game.motion_steps," Differenzen ",game.motion_errors," Fehler ",errors)
	quit(1 if errors else 0)

func _cross(id: String,yaw: float,offset: float) -> void:
	var fwd := Basis(Vector3.UP,yaw).z
	var start := at-fwd*7.0+Basis(Vector3.UP,yaw).x*offset
	var u = game.spawn_unit(id,owners[id.get_slice("_",0)],start)
	u.heading = yaw
	u.visible = true
	var down := 0.0
	var up := 0.0
	var dip := 0.0
	var slow := 4.0
	var bank := 0.0
	var travel := 0.0
	var drive = u.model.hull_motion._track
	for tick in 286:
		game.time += DT
		game.refresh_unit_index(DT)
		u.want = fwd*3.75
		u._integrate(DT)
		u._animate(DT)
		check(is_equal_approx(u.position.y,t.ground_y(u.position.x,u.position.z)),id+" Bodenhöhe")
		dip = minf(dip,u.body.global_position.y-at.y)
		up = maxf(up,u.global_basis.z.y)
		down = minf(down,u.global_basis.z.y)
		bank = maxf(bank,absf(u.global_basis.x.y))
		slow = minf(slow,u.speed_now)
		if DisplayServer.get_name()!="headless":
			for spring in drive.springs:
				var bottom := INF
				var top := -INF
				for value in spring.travel:
					bottom = minf(bottom,value)
					top = maxf(top,value)
				travel = maxf(travel,top-bottom)
	print("FAHRT ",id," Versatz ",offset," Absenkung ",dip," Neigung ",down," / ",up," Seite ",bank," Minimum ",slow," Federweg ",travel)
	# Die breiten Ketten des Kolosses überspannen diesen Trichter fast vollständig.
	if id=="red_heavy":
		check(dip<0.0 and dip>-0.10,id+" überspannt die schmale Mulde")
		check(slow>2.45,id+" bremst nach Kettenauflage")
	else:
		check(dip<-0.18,id+" fährt tief in die Mulde")
	check(down<-0.01 and up>0.01,id+" Wanne reagiert auf beide Flanken")
	check(slow>0.4 and slow<3.75 and (u.position-start).dot(fwd)>14.0,id+" bremst und kommt wieder heraus")
	check(absf(u.body.global_position.y-at.y)<0.035,id+" zurück auf ebenem Boden")
	if DisplayServer.get_name()!="headless":
		check(travel>0.035,id+" Laufrollen federn einzeln")
	if offset>0:
		check(bank>0.01,id+" Seitenneigung")
	_remove(u)

func _foot(f: String,role: String) -> void:
	var id := f+role
	var u = game.spawn_unit(id,owners[f],at+Vector3(3.2,0,0.5))
	var foe: String = "red" if f!="red" else "west"
	var source = game.spawn_unit(foe+"_inf",owners[foe],at+Vector3(2,0,-13))
	u.cd = 40
	game.refresh_unit_index(DT)
	game.apply_damage(u,u.max_hp*0.32,"bullet",owners[foe],source)
	check(u.cover_goal.is_finite(),id+" findet einen Trichter")
	if u.cover_goal.is_finite():
		check(t.craters.depth(t,u.cover_goal)>0.2,id+" Ziel im Krater")
	for frame in 36:
		for tick in 3:
			game.running = true
			game.time += DT
			game.refresh_unit_index(DT)
			u._physics_process(DT)
			game.running = false
		await process_frame
	check(t.craters.depth(t,u.position)>0.20 and not u.cover_goal.is_finite(),id+" erreicht Deckung")
	check(u.model.anim.current_animation=="Crouch",id+" duckt sich")
	var factors: Dictionary = root.get_node("Defs").DMG_MOD
	var hp: float = u.hp
	game.apply_damage(u,10,"gatling",owners[foe],source)
	check(absf(hp-u.hp-10.0*factors.gatling.inf*0.72)<0.01,id+" 28 Prozent Schutz")
	hp = u.hp
	game.apply_damage(u,5,"artillery",owners[foe],source)
	check(absf(hp-u.hp-5.0*factors.artillery.inf)<0.01,id+" Artillerie wirkt voll")
	u.cmd_move(at+Vector3.RIGHT*7)
	game.apply_damage(u,5,"bullet",owners[foe],source)
	check(u.order=="move" and not u.cover_goal.is_finite() and u.shelter_until<game.time,id+" Marsch hat Vorrang")
	_remove(u)
	_remove(source)
	await process_frame

func _stationary(fx) -> void:
	var p := at+Vector3.LEFT*8.0
	var u = game.spawn_unit("west_inf",owners.west,p)
	game.refresh_unit_index(DT)
	u._integrate_script(DT)
	var old: float = u.position.y
	fx.explosion(p,2.4)
	game.refresh_unit_index(DT)
	u._integrate_script(DT)
	check(u.position.y<old-0.35,"Stehende Infanterie folgt einem neuen Krater")
	_remove(u)

func _remove(u) -> void:
	game.remove_object(u)
	u.queue_free()
