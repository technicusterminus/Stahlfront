extends SceneTree
## Prüft Eroberung und Versorgung mit zwei Verbündeten und einem Gegner auf derselben Karte.

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	current_scene.start_match({"map": load("res://scripts/maps.gd").preset(30), "faction": "west",
		"enemies": 2, "difficulty": 1, "spectate": false, "ai_seed": 41})
	game.players[0].team = 1
	game.players[1].team = 1
	var posts = game.outposts
	if posts == null or game.strongholds.is_empty():
		push_error("Testkarte ohne Anlagen oder besetzbare Häuser.")
		quit(1)
		return
	var hospitals: Array = posts.sites.filter(func(s): return s.kind == "hospital")
	if hospitals.is_empty():
		push_error("Lazarett auf Weites Land fehlt.")
		quit(1)
		return
	posts.set_physics_process(false)
	var site: Dictionary = hospitals.front()
	var a = game.spawn_unit("west_inf", 0, site.pos)
	var b = game.spawn_unit("red_inf", 1, site.pos)
	var enemy = game.spawn_unit("shadow_inf", 2, site.pos)
	await physics_frame
	await physics_frame
	posts._capture(site, 8.0)
	_check(site.owner == -1 and site.t == 0.0, "Umkämpftes Lazarett eingenommen.")
	enemy.place_at(game.players[2].start)
	posts._capture(site, 4.0)
	_check(site.by in [0, 1] and site.t >= 4.0, "Verbündete blockieren die Eroberung.")
	var first = a if site.by == 0 else b
	var partner = b if site.by == 0 else a
	first.place_at(game.players[first.owner_id].start)
	posts._capture(site, 4.0)
	_check(site.owner == partner.owner_id, "Der Partner hat den Eroberungsfortschritt verloren.")
	for u in [first, partner, enemy]:
		u.hp = 10.0
		u.last_hit_t = game.time - 6.0
	posts._benefit(1.0)
	_check(first.hp > 10.0 and partner.hp > 10.0 and enemy.hp == 10.0, "Das Lazarett versorgt die falschen Einheiten.")
	first.place_at(site.pos)
	partner.place_at(game.players[partner.owner_id].start)
	await physics_frame
	await physics_frame
	posts._capture(site, 9.0)
	_check(site.owner == partner.owner_id, "Verbündete nehmen einander das Lazarett ab.")
	first.garrison = 0
	var houses = load("res://scripts/strongholds.gd")
	_check(houses.why_not(0, partner.owner_id) == "" and houses.why_not(0, enemy.owner_id) != "", "Einquartierung unterscheidet die Seiten falsch.")
	if failures == 0:
		print("TEAMANLAGEN OK – umkämpfter Ort, Ablösung, Versorgung, Besitz und Einquartierung")
	quit(0 if failures == 0 else 1)
