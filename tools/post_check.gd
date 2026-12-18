extends "res://tools/graphics_smoke.gd"
## Wachen mit und ohne Postenbonus in der Spielszene.
func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	for f in ["west","red","shadow"]:
		game.add_player(f,false,at)
	game.running = true
	game.time = 10.0
	var west = game.spawn_unit("west_tank",0,at)
	var red = game.spawn_unit("red_inf",1,at+Vector3.RIGHT*6)
	var shadow = game.spawn_unit("shadow_inf",2,at+Vector3.FORWARD*10)
	game.refresh_unit_index(0.03)
	for u in [west,red,shadow]:
		u.cmd_guard(u.position)
		check(u._holding_post(),u.def.id+" am Posten")
		u.speed_now = 2.0
		check(not u._holding_post(),"In Bewegung")
		u.speed_now = 0.0
		u.guard_pos += Vector3.RIGHT*5
		check(not u._holding_post(),"Außerhalb des Postens")
		u.guard_pos = u.position
	west.shield = 0
	west.last_hit_t = game.time-3.5
	west._regen(0.1)
	check(west.shield>0,"Schildwache")
	west.cmd_stop()
	west.shield = 0
	west._regen(0.1)
	check(west.shield==0,"Schild nach Stopp")
	red.suppress = 1.0
	red.last_hit_t = game.time-2.0
	red._physics_process(0.1)
	check(is_equal_approx(red.suppress,0.951),"Frontwache")
	red.cmd_stop()
	red._physics_process(0.1)
	check(is_equal_approx(red.suppress,0.916),"Normaler Druckabbau nach Stopp")
	shadow._last_fire_t = game.time-2.5
	shadow._regen(1.1)
	check(not shadow.stealthed,"Schuss verrät Hinterhalt")
	shadow._last_fire_t = game.time-4.0
	shadow._regen(1.1)
	check(shadow.stealthed,"Hinterhalt")
	west.cmd_guard(west.position)
	west.scan_t = 0.4
	west.take_damage(1.0,1,red)
	check(west.scan_t==0,"Treffer löst Suche aus")
	west._do_guard(0.016)
	check(west.target==red,"Sichtbares Ziel erfassen")
	red.position += Vector3.RIGHT*80
	west._do_guard(0.016)
	check(west.target==null,"Getarnter Gegner bleibt verborgen")
	shadow._set_stealth(false)
	red.position -= Vector3.RIGHT*80
	west.target = shadow
	shadow.position += Vector3.FORWARD*80
	west.scan_t = 0.4
	game.refresh_unit_index(0.03)
	west._do_guard(0.016)
	check(west.target==red,"Zielwechsel ohne Suchpause")
	west.cmd_move(at+Vector3.RIGHT*10)
	west.take_damage(1.0,1,red)
	check(west.order=="move" and west.target==null,"Marsch behält Vorrang")
	game.running = false
	print("WACHEN Fehler ",errors)
	quit(errors)
