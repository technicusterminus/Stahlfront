extends SceneTree
## Entfernte Explosionen teilen sich Partikelsysteme, nahe und gedrehte Effekte behalten eigene.
## godot --headless --audio-driver Dummy --fixed-fps 60 --script res://tools/burst_pool_smoke.gd -- --seed=41
var errors := 0
var game
var fx

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("%s %s" % ["OK" if ok else "FEHLER",message])
	if not ok:
		errors += 1

func own() -> int:
	return game.fx_root.get_children().filter(func(n): return n is GPUParticles3D).size()

func camera(at: Vector3, distance: float) -> void:
	game.cam.position = at
	game.cam.pitch = deg_to_rad(-49)
	game.cam.dist = distance
	game.cam._apply()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.spectator = true
	game.cam.set_process(false)
	fx = load("res://scripts/fx.gd")
	var start: Vector2 = current_scene.starts_all.front()
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	at.y = game.terrain.height_at(at.x,at.z)+0.3
	for i in 5:
		await process_frame
	check(fx._seen(at),"Ort ist sichtbar")
	camera(at,80.0)
	var before := own()
	for i in 60:
		fx.explosion(at+Vector3(i%10-5,0,i/10-3),0.6)
	var pool = fx._pool
	check(own() == before,"60 ferne Explosionen ohne eigene Systeme")
	check(is_instance_valid(pool) and pool.get_child_count() in range(5,10),"Ein System je Teilchenart: %d" % pool.get_child_count())
	check(pool.bursts > 60,"Laufende Stöße gezählt: %d" % pool.bursts)
	check(fx._crowded(at),"Gedränge wird weiter erkannt")
	fx.flame_jet(at,at+Vector3(6,0,2))
	check(own() == before+1,"Flammenstrahl behält sein eigenes, gedrehtes System")
	fx.explosion(at,1.5)
	check(pool.get_child_count() > 9,"Andere Größe, eigene Systeme")
	var systems: int = pool.get_child_count()
	for i in 60*14:
		await process_frame
	check(pool.bursts == 0 and pool._due.is_empty(),"Nach dem Verwehen läuft kein Stoß mehr")
	check(pool.get_children().all(func(p): return not p.visible),"Ruhende Systeme sind ausgeblendet")
	check(not fx._crowded(at),"Kein Gedränge mehr")
	fx.explosion(at,0.6)
	check(pool.get_child_count() <= systems+3 and pool.get_children().any(func(p): return p.visible),"Systeme werden wiederverwendet")
	camera(at,25.0)
	before = own()
	fx.explosion(at,0.6)
	check(own() >= before+5,"Nahe Explosion mit eigenen Systemen: %d" % (own()-before))
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5:
		await process_frame
	game.cam.set_process(false)
	game.spectator = true
	camera(at,80.0)
	fx.explosion(at,0.6)
	check(is_instance_valid(fx._pool) and fx._pool != pool and fx._pool.get_parent() == game.fx_root,"Neue Partie, neue Systeme")
	print("STOESSE Fehler ",errors)
	quit(1 if errors else 0)
