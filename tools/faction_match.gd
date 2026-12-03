extends SceneTree
## godot --headless --fixed-fps 30 --script res://tools/faction_match.gd -- --arena=bridge --faction=red --opponent=west --aiseed=41 --speed=8
## Spielt 15 Minuten oder bis zum Sieg. --swap-starts tauscht ausschließlich die Startpositionen.
## --verlauf gibt Armee, Einkommen, Produktion und die protokollierten Verluste beider Seiten aus.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var args: Dictionary = current_scene.args
	var arena := String(args.get("arena", "land"))
	var first := String(args.get("faction", "west"))
	var second := String(args.get("opponent", "red"))
	var game = root.get_node("Game")
	var factions := ["west", "red", "shadow"]
	if not (first in factions and second in factions) or first == second or game.running:
		push_error("Zwei verschiedene Fraktionen im freien Gefecht auswählen.")
		quit(2)
		return
	var map: Dictionary
	match arena:
		"land": map = load("res://scripts/maps.gd").preset(30)
		"bridge": map = load("res://scripts/missions.gd").by_id("c4").map
		"coast": map = load("res://scripts/maps.gd").preset(41)
		_:
			push_error("--arena=land|bridge|coast angeben.")
			quit(2)
			return
	var swapped := args.has("swap-starts")
	var ai_seed := int(args.get("aiseed", 41))
	current_scene.start_match({"map": map, "faction": first, "enemy_factions": [second],
		"enemies": 1, "difficulty": 1, "spectate": true, "ai_seed": ai_seed, "swap_starts": swapped})
	while game.time < 900.0 and not game.game_over:
		await physics_frame
	var winner := "offen"
	if game.game_over:
		for p in game.players:
			if p.alive:
				winner = p.faction
	print("DUELL ", JSON.stringify({"arena": arena, "first": first, "second": second, "swapped": swapped,
		"seed": ai_seed, "seconds": roundi(game.time), "winner": winner}))
	if args.has("verlauf"):
		game.sample_battle_review(true)
		print("VERLAUF ", JSON.stringify({"samples": game.battle_review.snapshots, "events": game.battle_review.events}))
	quit()
