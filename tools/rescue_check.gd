extends "res://tools/graphics_smoke.gd"
## Echte Treffer und Takte, auch ohne Grafik. Beide Einheiten bleiben verwundbar.
var at: Vector3
var shooter
var enemy: int
var patient
var helper
var tank

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.spectator = true
	var home: Vector2 = current_scene.starts_all[0]
	at = game.cell_center(game.world_to_cell(Vector3(home.x,0,home.y)))
	enemy = game.add_player("west",false,at).id
	shooter = game.spawn_unit("west_inf",enemy,at+Vector3(4,0,-16))
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,at).id
		game.lockstep.me = pid
		patient = game.spawn_unit(f+"_inf",pid,at)
		helper = game.spawn_unit(f+"_medic",pid,at+Vector3.RIGHT*1.6)
		tank = game.spawn_unit(f+"_tank",pid,at+Vector3(4,0,-4))
		_prepare()
		_hit()
		check(patient.rescue!=null and helper.rescue==patient.rescue,f+" Retter zugeordnet")
		var elapsed := 0
		while patient.rescue!=null and elapsed<275:
			_tick()
			elapsed += 1
			if elapsed==80:
				check(patient.model.anim.current_animation=="field/Dragged" and helper.model.anim.current_animation=="field/Pull",f+" Haltungen")
			if elapsed%60==0:
				await process_frame
		check(elapsed>80 and elapsed<275 and helper.rescue==null,f+" Abschluss")
		check(game.Squad.screened(patient,shooter.position) and game.flat_dist(at,patient.position)>1.4,f+" Schusslinie verlassen")
		check(helper._infantry_detail._stowed.is_empty(),f+" Ausrüstung zurück")
		for i in 45:
			_tick()
		check(game.Squad.screened(patient,shooter.position),f+" blieb in Deckung")
		var hp: float = patient.hp
		game.apply_damage(patient,10.0,"bullet",enemy,shooter)
		check(is_equal_approx(hp-patient.hp,7.2),f+" wirksamer Panzerschutz")
		_prepare()
		_hit()
		helper.cmd_move(at+Vector3.BACK*7)
		check(patient.rescue==null and helper.rescue==null and helper.order=="move",f+" Marsch hat Vorrang")
		_prepare()
		_hit()
		patient.cmd_attack(shooter)
		check(helper.rescue==null and patient.order=="attack",f+" Angriff hat Vorrang")
		_prepare()
		_hit()
		helper.cmd_stop()
		check(patient.rescue==null and helper.rescue==null,f+" Stopp")
		_prepare()
		_hit()
		tank.place_at(at+Vector3.RIGHT*12)
		_tick()
		check(patient.rescue==null and helper.rescue==null,f+" Panzer weg")
		_prepare()
		var wall: Vector2i = game.world_to_cell(at)+Vector2i.RIGHT
		game.set_land_solid(wall,true)
		_hit()
		check(patient.rescue==null,f+" durch Wand ausgeschlossen")
		game.set_land_solid(wall,false)
		_prepare()
		helper.cmd_attack(shooter)
		_hit()
		check(patient.rescue==null and helper.order=="attack",f+" bestehender Angriff bleibt")
		_prepare()
		_hit()
		# Aus der bisherigen Richtung würde der breitere Panzer des
		# Westbunds oder der Allianz bereits den Helfer abschirmen.
		shooter.place_at(at+Vector3.RIGHT*10)
		game.apply_damage(helper,helper.max_hp*0.45,"bullet",enemy,shooter)
		_tick()
		check(patient.rescue==null and helper.pinned,f+" Helfer unter Feuer")
		shooter.place_at(at+Vector3(4,0,-16))
		_prepare()
		var fx = load("res://scripts/fx.gd")
		var state = game.rng.state
		hp = patient.hp
		fx.blast_response(at+Vector3.LEFT*4.5,1.6)
		var when: float = patient._dive_at
		check(when>=game.time and helper._brace_at>game.time,f+" gestaffelte Nähe")
		game.time += 0.6
		fx.blast_response(at,1.6)
		patient._animate(0.1)
		helper._animate(0.1)
		check(patient.model.anim.current_animation=="field/Dive" and helper.model.anim.current_animation=="field/Brace",f+" Schutzhaltungen")
		check(patient._dive_at==when and hp==patient.hp and state==game.rng.state,f+" kein Zusatzschaden oder Neustart")
		game.time += 3.0
		helper.speed_now = 3.0
		fx.blast_response(at+Vector3.RIGHT*2,1.6)
		game.time += 0.25
		helper._animate(0.1)
		check(helper.model.anim.current_animation=="LowWalk" and helper.speed_now==3.0,f+" geduckter Lauf")
		_prepare()
		_hit()
		helper.die(enemy,shooter)
		check(patient.rescue==null,f+" Helfer ausgefallen")
		var count: int = game.units.size()
		tank.die(enemy,shooter)
		check(game.units.size()==count-1 and game.field_cover.wrecks.has(game.world_to_cell(tank.position)),f+" keine Gratis-Einheit")
		game.remove_object(patient)
		patient.queue_free()
		await process_frame
		print("RETTUNG ",f," Takte ",elapsed," Fehler ",errors)
	print("RETTUNG Gesamtfehler ",errors)
	quit(errors)

func _prepare() -> void:
	game.time += 12.0
	game.field_cover.expire(game.time)
	for u in [patient,helper]:
		u.cmd_stop()
		u.pinned = false
		u.suppress = 0.0
		u.hp = u.max_hp
		u.speed_now = 0.0
		u._last_fire_t = -99.0
		u.burst_left = 0
		u._dive_at = -99.0
		u._brace_at = -99.0
	patient.place_at(at)
	helper.place_at(at+Vector3.RIGHT*1.6)
	tank.place_at(at+Vector3(4,0,-4))
	game.refresh_unit_index()

func _hit() -> void:
	game.apply_damage(patient,patient.max_hp*0.71,"bullet",enemy,shooter)

func _tick() -> void:
	game.running = true
	game.time += 1.0/60
	game.refresh_unit_index(1.0/60)
	for u in [patient,helper]:
		u._physics_process(1.0/60)
	game.running = false
