extends "res://tools/graphics_smoke.gd"
## Richtungsabhängigkeit, Befehlsvorrang und Lebensdauer von Deckung.
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	var start: Vector2 = current_scene.starts_all[0]
	var cell: Vector2i = game.world_to_cell(Vector3(start.x,0,start.y))
	var at: Vector3 = game.cell_center(cell)
	var source := at+Vector3.FORWARD*12
	var enemy: int = game.add_player("red",false,source).id
	var shooter = game.spawn_unit("red_inf",enemy,source)
	var cover = game.field_cover
	for f in ["west","red","shadow"]:
		var pid: int = game.add_player(f,false,at).id
		for role in ["_inf","_at"]:
			var id: String = f+role
			var tank = game.spawn_unit("west_tank",pid,at+Vector3(-2,0,-2))
			tank.die(-1,null)
			var u = game.spawn_unit(id,pid,at)
			game.refresh_unit_index(0.03)
			game.apply_damage(u,u.max_hp*0.32,"bullet",enemy,shooter)
			var point: Vector3 = u.cover_goal
			check(point.is_finite(),id+" Wrack nicht gefunden")
			if point.is_finite():
				u.cmd_stop()
				check(not u.cover_goal.is_finite(),id+" Stopp")
				u.position = point
				var hp: float = u.hp
				game.apply_damage(u,10,"bullet",enemy,shooter)
				check(absf(hp-u.hp-7.2)<0.01,id+" Schutz")
				shooter.position = point+Vector3.BACK*10
				hp = u.hp
				game.apply_damage(u,10,"bullet",enemy,shooter)
				check(absf(hp-u.hp-10)<0.01,id+" Rücken")
				shooter.position = source
			game.time += 10.1
			cover.expire(game.time)
			check(cover.wrecks.is_empty() and not cover.protected_from(u.position,source),id+" Ablauf")
			u.position = at
			u.cmd_move(at+Vector3.RIGHT*4)
			cover.register_wreck(at+Vector3(-2,0,-2))
			game.apply_damage(u,5,"bullet",enemy,shooter)
			check(u.order=="move" and not u.cover_goal.is_finite(),id+" Befehl")
			game.remove_object(u)
			u.queue_free()
			await process_frame
	print("DECKUNG 6 Varianten, Fehler ",errors)
	quit(errors)
