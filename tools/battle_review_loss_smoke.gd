extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/battle_review_loss_smoke.gd -- --autostart --faction=west

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	if not game.running or game.human != 0:
		push_error("Mit --autostart als Westbund starten.")
		quit(2)
		return
	var base: Vector3 = game.players[0].start
	var enemy = game.spawn_unit("red_at", 1, base + Vector3(20, 0, 0))
	game.time = 60.0
	# Ältere Spielstände enthalten Ereignisse ohne Angaben zum Angreifer.
	game.battle_review.events.append({"time": 60, "kind": "Gebäudeverlust", "player": 0, "object": "Nachschubzentrum"})
	game.sample_battle_review(true)
	var early_index: int = game.battle_review.snapshots.size() - 1
	game.time = 61.0
	game.apply_damage(game.spawn_unit("west_harv", 0, base), 10000.0, "rocket", 1, enemy)
	game.time = 62.0
	var truck = game.spawn_unit("west_harv", 0, base + Vector3(14, 0, 0))
	game.refresh_unit_index()
	game.damage_area(truck.position, 4.0, 10000.0, "artillery", 1)
	game.sample_battle_review(true)
	var parent := VBoxContainer.new()
	game.hud.add_child(parent)
	var review: VBoxContainer = game.hud._build_battle_review(parent)
	var labels := review.find_children("*", "Label", true, false)
	var lines = labels.filter(func(label): return label.text.contains("Nachschubzentrum"))
	var events: Array = game.battle_review.events
	var recorded: bool = events.size() == 3 and events[1].get("source") == enemy.def.name and events[2].get("attacker") == 1 and not events[2].has("source")
	var shown: bool = lines.size() == 1 and lines[0].text.contains("%s (P2) zerstörte Logistik-Lkw (P1)" % enemy.def.name) and lines[0].text.contains("P2 zerstörte Logistik-Lkw (P1)")
	review.find_children("*", "HSlider", true, false)[0].value = early_index
	var historical: bool = lines.size() == 1 and lines[0].text.contains("P1 verlor Nachschubzentrum") and not lines[0].text.contains("Logistik-Lkw")
	print("ABSCHUSSBERICHT ", JSON.stringify({"quelle": recorded, "anzeige": shown, "frueherer_stand": historical}))
	quit(0 if recorded and shown and historical else 1)
