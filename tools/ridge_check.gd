extends SceneTree
## Höhenfelder ohne Grafik vergleichen. Mit --from=56 --to=61 nur Handkarten prüfen.
const Maps = preload("res://scripts/maps.gd")
var errors := 0
var touched := 0
var protected_cells := 0
var tested := 0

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
	for id in range(first,last+1):
		var sp := Maps.preset(id)
		var game = root.get_node("Game")
		game.setup_world(sp.size)
		var t = load("res://scripts/terrain.gd").new()
		var layout := Maps.layout(sp)
		var targets: Array = layout.depots.map(func(d): return d[0])
		if not t.prepare_land(sp,layout.starts,targets):
			push_error("Kein erreichbarer Ausgangsstand "+str(id))
			errors += 1
		else:
			_test(t,game,id,targets+layout.starts)
		t.free()
		await process_frame
	print("RELIEF Karten ",tested," geschützte Zellen ",protected_cells," geänderte Punkte ",touched," Fehler ",errors)
	quit(1 if errors or tested==0 else 0)

func _test(t,game,id: int,targets: Array) -> void:
	var before: PackedFloat32Array = t.heights.duplicate()
	var sig := hash([t.blocked,t.sea,t.tree_cells,t.road_cells])
	var start := Time.get_ticks_usec()
	var relief = load("res://scripts/mountain_relief.gd").new(t.spec,t.seed_used)
	var after: PackedFloat32Array = relief.sculpt(t)
	var elapsed := Time.get_ticks_usec()-start
	var invalid := 0
	var changed := 0
	var g: int = game.GRID
	var n: int = t.N
	var fixed: PackedByteArray = t.blocked.duplicate()
	for c in t.tree_cells:
		fixed[c.y*g+c.x] = 0
	for cell in fixed.size():
		if fixed[cell] and not t.sea[cell]:
			continue
		protected_cells += 1
		var k := 2*(cell/g*n+cell%g)
		for row in 3:
			var j := k+row*n
			if before[j]!=after[j] or before[j+1]!=after[j+1] or before[j+2]!=after[j+2]:
				invalid += 1
	var symmetry_error := 0.0
	for i in before.size():
		if before[i]!=after[i]:
			changed += 1
			if not is_finite(after[i]) or minf(after[i],before[i])<2.25:
				invalid += 1
		if relief.turns>1:
			var j := before.size()-1-i if relief.turns==2 else (i%n)*n+n-1-i/n
			symmetry_error = maxf(symmetry_error,absf((after[j]-before[j])-(after[i]-before[i])))
	for target in targets:
		var c: Vector2i = t._cell_of(target)
		if t.blocked[c.y*g+c.x]!=0:
			invalid += 1
	if sig!=hash([t.blocked,t.sea,t.tree_cells,t.road_cells]) or before!=t.heights:
		invalid += 1
	if changed==0 or symmetry_error>0.001 or invalid:
		errors += 1
		push_error("Abweichung auf Karte "+str(id))
	print("GRAT ",id," Punkte ",changed," Abweichungen ",invalid," Symmetrie ",symmetry_error," ms ",elapsed/1000)
	touched += changed
	tested += 1
