extends SceneTree
## Check every preset, including rotated starts, without a renderer.
const Maps = preload("res://scripts/maps.gd")
const Paths = preload("res://scripts/field_paths.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var first := 1
	var last := Maps.presets().size()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):
			first = int(arg.get_slice("=",1))
		elif arg.begins_with("--to="):
			last = int(arg.get_slice("=",1))
	var tested := 0
	var errors := 0
	var links := 0
	var game = root.get_node("Game")
	for id in range(first,last+1):
		var sp := Maps.preset(id)
		game.setup_world(sp.size)
		var t = load("res://scripts/terrain.gd").new()
		var layout := Maps.layout(sp)
		var targets: Array = layout.depots.map(func(d): return d[0])
		if not t.prepare_land(sp,layout.starts,targets):
			push_error("Kein erreichbarer Ausgangsstand "+str(id))
			errors += 1
		else:
			var sig := _signature(t,game)
			var a := Paths.new(t,layout.starts,targets)
			var b := Paths.new(t,layout.starts,targets)
			if sig!=_signature(t,game) or a.links==0 or a.length<=0.0 or a.pixels!=b.pixels \
					or a.pixels.size()!=4*a.side*a.side or a.links!=b.links or a.length!=b.length:
				push_error("Wege auf Karte %d mit %d Verbindungen" % [id,a.links])
				errors += 1
			tested += 1
			links += a.links
		t.free()
		await process_frame
	print("FELDWEGE Karten ",tested," Verbindungen ",links," Fehler ",errors)
	quit(1 if errors or tested==0 else 0)

func _signature(t,game) -> int:
	return hash([t.heights,t.blocked,t.sea,t.tree_cells,t.road_cells,game.rng.state])
