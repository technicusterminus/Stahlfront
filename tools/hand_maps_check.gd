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
		var bad := _symmetry(terrain, sp)
		failures += 1 if bad > 0 else 0
		print("HANDKARTE %d %s: %s, %d Startplätze, %d Vorkommen %s" % [id, sp.name, "erzeugbar" if ok else "FEHLER", lay.starts.size(), lay.depots.size(), terrain._why])
		failures += 0 if ok else 1
		terrain.free()
	print("HANDKARTEN Fehler ", failures)
	quit(1 if failures else 0)

## Zählt Geländezellen, die nach der Drehung der Karte (180 Grad, bei Vierer-Karten auch 90 Grad) nicht passen.
func _symmetry(terrain, sp: Dictionary) -> int:
	var G: int = root.get_node("Game").GRID
	var blocked: PackedByteArray = terrain.blocked
	var turns := [2] if int(sp.hand.get("turns", 2)) == 2 else [1, 2]
	var bad := 0
	for cz in G:
		for cx in G:
			var v: int = blocked[cz * G + cx]
			for t in turns:
				var x := cx
				var z := cz
				for i in t:
					var nx := G - 1 - z
					z = x
					x = nx
				if blocked[z * G + x] != v:
					bad += 1
					if bad <= 5:
						print("  Abweichung bei Zelle ", Vector2i(cx, cz), " -> ", Vector2i(x, z))
	print("  Symmetrie: ", bad, " abweichende Zellen von ", G * G)
	return bad
