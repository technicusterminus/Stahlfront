extends SceneTree
## --script res://tools/regions_smoke.gd -- [--eight] [--even|--odd]
const Maps = preload("res://scripts/maps.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var Terrain = load("res://scripts/terrain.gd")
	var game = root.get_node("Game")
	var args := OS.get_cmdline_user_args()
	var seats := 8 if args.has("--eight") else 4
	var failures := 0
	for id in range(44, 56):
		if args.has("--delta") and id != 52:
			continue
		if (args.has("--even") and id % 2 != 0) or (args.has("--odd") and id % 2 == 0):
			continue
		var sp := Maps.for_players(Maps.preset(id), seats)
		var terrain = Terrain.new()
		var lay := Maps.layout(sp)
		game.setup_world(sp.size)
		var pts: Array = lay.depots.map(func(d): return d[0])
		terrain.preview_image(sp, 240).save_png("res://.godot/region%d_%d.png" % [seats,id])
		terrain.N = sp.size + 1
		var passed := false
		for attempt in 3:
			if terrain._try_generate(sp.seed + 101 * attempt, lay.starts, pts):
				print("OK ", id, " ", sp.name, " Plätze ", seats, " Versuch ", attempt+1)
				passed = true
				break
			print("VERSUCH ", id, " ", terrain._why)
		if not passed or lay.starts.size() != seats or terrain._layout != 4 + (id-44)/2:
			failures += 1
			print("FEHLER ",id)
		terrain.free()
	print("REGIONEN Fehler ",failures)
	quit(failures)
