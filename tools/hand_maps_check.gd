extends SceneTree
## Handkarten prüfen: erzeugbar, Basen erreichbar, Vorschaubilder unter .godot/hand_<Nr>.png.
## godot --headless --audio-driver Dummy --script res://tools/hand_maps_check.gd

const Maps = preload("res://scripts/maps.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var Terrain = load("res://scripts/terrain.gd")
	var game = root.get_node("Game")
	var failures := 0
	var all := Maps.presets()
	for id in range(1, all.size() + 1):
		var sp := Maps.preset(id)
		if not sp.has("hand"):
			continue
		var terrain = Terrain.new()
		var lay := Maps.layout(sp)
		game.setup_world(sp.size)
		var pts: Array = lay.depots.map(func(d): return d[0])
		terrain.preview_image(sp, 320).save_png("res://.godot/hand_%d.png" % id)
		terrain.N = sp.size + 1
		var ok: bool = terrain._try_generate(sp.seed, lay.starts, pts)
		print("HANDKARTE %d %s: %s, %d Startplätze, %d Vorkommen %s" % [id, sp.name, "erzeugbar" if ok else "FEHLER", lay.starts.size(), lay.depots.size(), terrain._why])
		failures += 0 if ok else 1
		terrain.free()
	print("HANDKARTEN Fehler ", failures)
	quit(1 if failures else 0)
