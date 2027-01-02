extends Node3D
const Maps = preload("res://scripts/maps.gd")
const HandMaps = preload("res://scripts/handmaps.gd")
## Prozedurales Gelände: Höhenfeld, Mesh, Wasser, Bäume und Felsen, Begehbarkeitsraster.

var SIZE := 240
var N := 241
const WATER_Y := -0.6

var heights = PackedFloat32Array()
var blocked = PackedByteArray()   # Game.GRID * Game.GRID, 1 = unpassierbar
var road_cells = PackedByteArray()   # 1 = befestigte Strasse (kein Regen-Malus)
var paved_lines := []
var ground_materials: Array[ShaderMaterial] = []
var talus_sites := []
var sea = PackedByteArray()       # 1 = schiffbares Wasser des zusammenhängenden Meeres
var _starts: Array = []
var mat: ShaderMaterial
var battle
var craters = preload("res://scripts/crater_field.gd").new()
var furrows = preload("res://scripts/furrow_field.gd").new()
var water_mat: ShaderMaterial
var current := preload("res://scripts/water_current.gd").new()
var wakes
var rocks
var tree_cells: Array = []
var flat_list: Array = []
var seed_used = 0
var spec = {}
var _ctx = {}
var islands: Array = []
var _zn1: FastNoiseLite
var _zn2: FastNoiseLite
var zone_tex: ImageTexture
var _why = ""
var _layout = 0
var _mist_volumes: Array[FogVolume] = []

static func _volcano_height(p: Vector2, size: float, base: float, wobble: float) -> float:
	var d := p.distance_to(Maps.volcano_center(size)) + wobble * 3.0
	if d >= 38.0:
		return base
	var cone := lerpf(30.0, 2.5, smoothstep(11.0, 38.0, d))
	var crater := lerpf(13.0, cone, smoothstep(5.5, 11.0, d))
	return lerpf(crater, base, smoothstep(30.0, 38.0, d))

func prepare_land(sp: Dictionary, starts: Array, depots: Array) -> bool:
	spec = sp
	SIZE = int(sp["size"])
	N = SIZE + 1
	_layout = int(sp.get("layout", 0))
	_ctx = Maps.sea_ctx(sp, starts)
	_zn1 = FastNoiseLite.new()
	_zn1.seed = int(sp["seed"]) + 61
	_zn1.frequency = 0.010
	_zn1.fractal_octaves = 3
	_zn2 = FastNoiseLite.new()
	_zn2.seed = int(sp["seed"]) + 67
	_zn2.frequency = 0.013
	_zn2.fractal_octaves = 3
	var tries = 0
	var passes: bool = sp.get("passes",false) and not sp.has("hand")
	while tries < 24:
		if tries == 12 and _layout != 0:
			_layout = 0   # Rückfall auf die sichere Form
			var sp2 = sp.duplicate()
			sp2["layout"] = 0
			_ctx = Maps.sea_ctx(sp2, starts)
		seed_used = int(sp["seed"]) + tries * 101
		if _try_generate(seed_used, starts, depots, passes):
			break
		tries += 1
	var ok: bool = tries<24
	if not ok and not passes and not sp.has("hand"):
		# Nur nach 24 erfolglosen Varianten. Reguläre Karten behalten ihren Seed.
		ok = _try_generate(seed_used,starts,depots,true)
	var attempts: int = mini(tries+1,24) if passes or sp.has("hand") else tries+1
	print("KARTE %s: Größe %d, Form %s, Versuche %d%s" % [sp.get("name", "?"), SIZE, Maps.LAYOUT_NAMES[_layout], attempts, "  FEHLGESCHLAGEN: " + _why if not ok else ""])
	return ok

func generate(sp: Dictionary, starts: Array, depots: Array) -> void:
	prepare_land(sp,starts,depots)
	var placement: PackedFloat32Array = heights
	var relief := preload("res://scripts/mountain_relief.gd").new(sp,seed_used)
	heights = relief.sculpt(self)
	battle = preload("res://scripts/battle_atmosphere.gd").new()
	add_child(battle)
	battle.setup(SIZE)
	furrows.setup(SIZE)
	_build_mesh()
	_build_water()
	_build_props(placement)
	if DisplayServer.get_name() != "headless":
		relief.backdrop(self)
		_build_atmosphere()

func _build_atmosphere() -> void:
	var mist_zones: Array = []
	var natural := false
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		mist_zones = spec.get("mist",[])
		if mist_zones.is_empty() and spec.get("biome","") not in ["steppe","ashland","volcanic"]:
			natural = true
			mist_zones = _bank_mist()
	for spec_mist in mist_zones:
		var volume := FogVolume.new()
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		volume.size = Vector3(spec_mist[2], 4.2 if natural else 7.0, spec_mist[3])
		volume.position = Vector3(spec_mist[0], 0.94 if natural else 1.2, spec_mist[1])
		volume.set_meta("bank",natural)
		var fog := FogMaterial.new()
		fog.albedo = Color(0.76, 0.85, 0.87)
		fog.edge_fade = 0.52
		fog.height_falloff = 0.34 if natural else 1.5
		fog.density = float(spec_mist[4])
		volume.set_meta("density", fog.density)
		volume.material = fog
		add_child(volume)
		_mist_volumes.append(volume)
	if spec.get("biome") == "volcanic":
		var center := Maps.volcano_center(SIZE)
		var fx := preload("res://scripts/fx.gd")
		for offset in [Vector2(-2, 1), Vector2(2, -1), Vector2(0, -3)]:
			var p: Vector2 = center + offset
			fx.smoke_column(self, Vector3(p.x, height_at(p.x, p.y), p.y), true, false)

## Bodennebel nur an bewaldeten Flachwasserrändern. Vorgegebene Nebelbänke
## der Kampagne bleiben unverändert. Kein zusätzlicher Zufall im Spiel.
func _bank_mist() -> Array:
	var zones := []
	for c in tree_cells:
		var x: float = c.x*2+1-Game.HALF
		var z: float = c.y*2+1-Game.HALF
		if height_at(x,z)>2.35:
			continue
		var n := normal_at(x,z)
		var edge := Vector2(x,z)+Vector2(n.x,n.z).normalized()*6.0
		if height_at(edge.x,edge.y)>WATER_Y:
			continue
		var near := false
		for zone in zones:
			if edge.distance_squared_to(Vector2(zone[0],zone[1]))<42.0*42.0:
				near = true
				break
		if not near:
			zones.append([edge.x,edge.y,32.0,24.0,0.16])
			if zones.size()==8:
				break
	return zones

func update_mist(hour: float, rain: float) -> void:
	var dawn := smoothstep(4.3, 6.0, hour) * (1.0 - smoothstep(7.2, 10.0, hour))
	var factor := maxf(0.22 + 0.78 * dawn, rain * 0.72)
	for volume in _mist_volumes:
		var strength := maxf(dawn,rain*0.52) if volume.get_meta("bank") else factor
		volume.visible = strength>0.001
		(volume.material as FogMaterial).density = float(volume.get_meta("density")) * strength

## Vegetationszonen am Ort: r = trockene Steppe, g = Heide/Moor, b = Waldboden, a = Fels und Geröll;
## der Rest ist Wiese. Gewichte gehen weich ineinander über.
func zone_at(x: float, z: float) -> Color:
	var a = _zn1.get_noise_2d(x, z)
	var b = _zn2.get_noise_2d(x, z)
	var dry = smoothstep(0.12, 0.42, a)
	var heath = smoothstep(0.14, 0.44, -a) * (1.0 - dry)
	var forest = smoothstep(0.10, 0.38, b) * (1.0 - dry) * (1.0 - heath * 0.6)
	var rocky = smoothstep(0.28, 0.55, -b) * (1.0 - dry * 0.5)
	var s = dry + heath + forest + rocky
	if s > 1.0:
		dry /= s
		heath /= s
		forest /= s
		rocky /= s
	return Color(dry, heath, forest, rocky)

func _zone_image(res: int) -> Image:
	var img = Image.create(res, res, false, Image.FORMAT_RGBA8)
	for y in res:
		for x in res:
			img.set_pixel(x, y, zone_at((x + 0.5) / res * SIZE - Game.HALF, (y + 0.5) / res * SIZE - Game.HALF))
	return img

func bay_center(start: Vector2) -> Vector2:
	return Maps.bay_center(start)

func _wdist(p: Vector2) -> float:
	return Maps.sea_dist(p, _ctx)

func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab = b - a
	var t: float = clamp((p - a).dot(ab) / max(ab.dot(ab), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Abstand zu den Landbrücken: Ring durch die Startecken und Speichen entlang der Achsen.
func _bridge_dist(p: Vector2) -> float:
	var e: float = absf(_starts[0].x)
	# Außerhalb des Quadrats ist der Rand näher als jede Speiche.
	var q := p.abs()
	var rim := maxf(q.x, q.y)
	if rim > e:
		return (q - Vector2(e,e)).max(Vector2.ZERO).length()
	return minf(e - rim, minf(q.x,q.y))

func _mesa(p: Vector2, base: float, noise: float) -> float:
	var q := p.abs() * (240.0 / SIZE)
	var edge := maxf(absf(q.x - 31.0), absf(q.y - 31.0)) + noise * 4.0
	return lerpf(base, 8.5 + 4.0 * float(spec.hills) + noise, smoothstep(21.0, 9.0, edge))

## Einen sanften Übergang vom Lager zum äußeren Ring formen. Erst danach
## folgen die Gewässer, damit kein Pass einen Schifffahrtsweg zuschüttet.
func _passes(depots: Array) -> PackedByteArray:
	var clear := PackedByteArray()
	clear.resize(N*N)
	var half := SIZE/2
	var ring := absf(_starts[0].x)
	for depot in depots:
		var a: Vector2 = depot
		if _bridge_dist(a)<4.0:
			continue
		var b := a
		if absf(a.x)>absf(a.y):
			b.x = signf(a.x)*ring
		else:
			b.y = signf(a.y)*ring
		for z in range(maxi(-half,floori(minf(a.y,b.y))-9),mini(half,ceili(maxf(a.y,b.y))+9)):
			for x in range(maxi(-half,floori(minf(a.x,b.x))-9),mini(half,ceili(maxf(a.x,b.x))+9)):
				var i := (z+half)*N+x+half
				var dist := _seg_d(Vector2(x,z),a,b)
				heights[i] = lerpf(heights[i],2.2,1.0-smoothstep(4.0,9.0,dist))
				if dist<=4.0:
					clear[i] = 1
	return clear

func _try_generate(seed_val: int, starts: Array, depots: Array, passes := false) -> bool:
	_why = ""
	_starts = starts
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	var hills: float = spec["hills"]
	var water: float = spec["water"]
	var hm = lerp(0.55, 1.5, hills)
	var ridge_thr = lerp(0.75, 0.4, hills)
	var lake_thr = lerp(0.55, 0.05, water)
	var half: float = Game.HALF
	var n1 = FastNoiseLite.new()
	n1.seed = seed_val
	n1.frequency = 0.007
	n1.fractal_octaves = 4
	var n2 = FastNoiseLite.new()
	n2.seed = seed_val + 7
	n2.frequency = 0.022
	n2.fractal_octaves = 3
	var lake = FastNoiseLite.new()
	lake.seed = seed_val + 13
	lake.frequency = 0.011
	lake.fractal_octaves = 5
	lake.fractal_gain = 0.55
	# Verzerrung und Streckung: Seen werden länglich, gebuchtet und unregelmäßig statt kreisrund
	var warp = FastNoiseLite.new()
	warp.seed = seed_val + 31
	warp.frequency = 0.016
	warp.fractal_octaves = 3
	var wang: float = float(seed_val % 628) / 100.0
	var wca: float = cos(wang)
	var wsa: float = sin(wang)
	var ridge = FastNoiseLite.new()
	ridge.seed = seed_val + 21
	ridge.frequency = 0.013
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 2

	var flats: Array = []
	flat_list = flats
	for s in starts:
		flats.append(Vector3(s.x, s.y, 34.0 + max(0.0, float(SIZE) / 240.0 - 1.0) * 58.0))
	for sf in load("res://scripts/settlement.gd").flats(spec, starts):
		flats.append(sf)
	for d in depots:
		flats.append(Vector3(d.x, d.y, 9.0))

	# Inseln im Meer: nur dort, wo ringsum tiefes Wasser ist, nicht im Zentrum
	islands.clear()
	var want = int(round(float(spec["islands"]) * 10.0))
	var itry = 0
	while islands.size() < want and itry < 120:
		itry += 1
		var ir = rng.randf_range(2.6, 6.5)
		var ip = Vector2(rng.randf_range(-half * 0.55, half * 0.55), rng.randf_range(-half * 0.55, half * 0.55))
		if ip.length() < ir + 5.0:
			continue
		if _wdist(ip) > -(ir + 4.5):
			continue
		var clash = false
		for o in islands:
			if Vector2(ip.x - o[0].x, ip.y - o[0].y).length() < ir + o[1] + 4.0:
				clash = true
		if not clash:
			islands.append([ip, ir])

	heights.resize(N * N)
	var hand: bool = spec.has("hand")
	for iz in N:
		for ix in N:
			var x = float(ix) - half
			var z = float(iz) - half
			var h = (n1.get_noise_2d(x, z) * 7.5 + n2.get_noise_2d(x, z) * 1.6) * hm + 2.2
			var e: float = min(half - abs(x), half - abs(z))
			if hand:
				# Handkarte: ruhiges Grundland, darauf die festen Formen (scripts/handmaps.gd)
				h = HandMaps.ground(spec, n1, n2, Vector2(x, z))
				if e < 16.0:
					h += (16.0 - e) * (16.0 - e) * 0.085
				heights[iz * N + ix] = HandMaps.height(spec, Vector2(x, z), h)
				continue
			var r = ridge.get_noise_2d(x, z)
			if r > ridge_thr:
				h += (r - ridge_thr) * 26.0 * lerp(0.7, 1.3, hills)
			var lx = x + warp.get_noise_2d(x, z) * 30.0
			var lz = z + warp.get_noise_2d(x + 517.0, z - 311.0) * 30.0
			var l = lake.get_noise_2d((lx * wca + lz * wsa) * 0.72, (-lx * wsa + lz * wca) * 1.3)
			if l > lake_thr:
				h -= (l - lake_thr) * 11.0 + pow(l - lake_thr, 2.0) * 90.0
			if e < 16.0:
				h += (16.0 - e) * (16.0 - e) * 0.085
			if _layout == 9:
				h = _mesa(Vector2(x,z), h, r)
			var bd = _bridge_dist(Vector2(x, z))
			if bd < 9.0:
				h = lerp(h, 1.6, smoothstep(9.0, 4.0, bd))
			heights[iz * N + ix] = h
	var clear := _passes(depots) if passes else PackedByteArray()
	# flache Plätze (Basen, Vorkommen) nur im eigenen Umkreis einarbeiten
	for f in flats:
		var rr: float = f.z
		var ix0 = int(max(f.x + half - rr, 0.0))
		var ix1 = int(min(f.x + half + rr, float(SIZE)))
		var iz0 = int(max(f.y + half - rr, 0.0))
		var iz1 = int(min(f.y + half + rr, float(SIZE)))
		for iz in range(iz0, iz1 + 1):
			for ix in range(ix0, ix1 + 1):
				var d = Vector2(float(ix) - half, float(iz) - half).distance_to(Vector2(f.x, f.y))
				if d < rr:
					var tt = smoothstep(rr, rr * 0.6, d)
					heights[iz * N + ix] = lerp(heights[iz * N + ix], 3.0, tt)
	# Meer, Ufer und Inseln
	for iz in N:
		for ix in N:
			var p = Vector2(float(ix) - half, float(iz) - half)
			var wd = _wdist(p) + warp.get_noise_2d(p.x * 1.4 + 90.0, p.y * 1.4) * 9.0 + n2.get_noise_2d(p.x, p.y) * 3.0
			if wd < 18.0:
				var h = heights[iz * N + ix]
				h = lerp(h, 1.4, smoothstep(18.0, 9.0, wd))
				if wd < 6.0:
					h = lerp(h, -2.8, smoothstep(6.0, 3.0, wd))
				heights[iz * N + ix] = h
	for o in islands:
		var ip: Vector2 = o[0]
		var ir: float = o[1]
		var jx0 = int(max(ip.x + half - ir - 4.0, 0.0))
		var jx1 = int(min(ip.x + half + ir + 4.0, float(SIZE)))
		var jz0 = int(max(ip.y + half - ir - 4.0, 0.0))
		var jz1 = int(min(ip.y + half + ir + 4.0, float(SIZE)))
		for iz in range(jz0, jz1 + 1):
			for ix in range(jx0, jx1 + 1):
				var d2 = Vector2(float(ix) - half, float(iz) - half).distance_to(ip)
				if d2 < ir + 4.0:
					var wob = n2.get_noise_2d(float(ix) * 3.0, float(iz) * 3.0) * 0.8
					var tt2 = smoothstep(ir + 3.0 + wob, ir * 0.55, d2)
					heights[iz * N + ix] = lerp(heights[iz * N + ix], 1.5 + wob * 0.5, tt2)
	if spec.get("biome") == "volcanic":
		var center := Maps.volcano_center(SIZE) + Vector2(half, half)
		for iz in range(int(center.y) - 39, int(center.y) + 40):
			for ix in range(int(center.x) - 39, int(center.x) + 40):
				var p := Vector2(ix - half, iz - half)
				heights[iz * N + ix] = _volcano_height(p, SIZE, heights[iz * N + ix], n2.get_noise_2d(p.x * 2.5, p.y * 2.5))

	# Begehbarkeit je 2-m-Zelle
	var G: int = Game.GRID
	blocked.resize(G * G)
	blocked.fill(0)
	road_cells.resize(G * G)
	road_cells.fill(0)
	for cz in G:
		for cx in G:
			var mn = 999.0
			var mx = -999.0
			var sum = 0.0
			for oz in 3:
				for ox in 3:
					var hv = heights[(cz * 2 + oz) * N + cx * 2 + ox]
					mn = min(mn, hv)
					mx = max(mx, hv)
					sum += hv
			var avg = sum / 9.0
			var crater: bool = spec.get("biome") == "volcanic" and Vector2(cx * 2.0 + 1.0 - half, cz * 2.0 + 1.0 - half).distance_to(Maps.volcano_center(SIZE)) < 12.5
			if crater or avg < WATER_Y + 0.25 or mx - mn > 1.9 or cx < 5 or cz < 5 or cx >= G - 5 or cz >= G - 5:
				blocked[cz * G + cx] = 1

	# Meer: zusammenhängende tiefe Zellen ab der Seemitte
	sea.resize(G * G)
	sea.fill(0)
	var deep = PackedByteArray()
	deep.resize(G * G)
	for cz in G:
		for cx in G:
			var sm = 0.0
			for oz in 3:
				for ox in 3:
					sm += heights[(cz * 2 + oz) * N + cx * 2 + ox]
			deep[cz * G + cx] = 1 if sm / 9.0 < WATER_Y - 0.3 else 0
	var sstack: Array = []
	var mid_deep: bool = deep[(G / 2) * G + G / 2] == 1
	if _layout < 4 and not mid_deep and float(_ctx.get("dry", 0.0)) <= 0.0 and float(_ctx.get("cw", 0.0)) <= 0.0:
		return false
	if mid_deep:
		sstack.append(Vector2i(G / 2, G / 2))
		sea[(G / 2) * G + G / 2] = 1
	for bay in _ctx["bays"]:
		var sc0 = _cell_of(bay)
		if deep[sc0.y * G + sc0.x] == 1 and sea[sc0.y * G + sc0.x] == 0:
			sea[sc0.y * G + sc0.x] = 1
			sstack.append(sc0)
	while not sstack.is_empty():
		var sc: Vector2i = sstack.pop_back()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var sn: Vector2i = sc + dv
			if sn.x < 0 or sn.y < 0 or sn.x >= G or sn.y >= G:
				continue
			var si = sn.y * G + sn.x
			if sea[si] == 1 or deep[si] == 0:
				continue
			sea[si] = 1
			sstack.append(sn)
	for bay in _ctx["bays"]:
		var bc = _cell_of(bay)
		if sea[bc.y * G + bc.x] == 0:
			_why = "Bucht kein Wasser"
			return false

	# Waldstuecke
	tree_cells.clear()
	var forest = FastNoiseLite.new()
	forest.seed = seed_val + 33
	forest.frequency = 0.03
	# Schwelle: bei Waldanteil 0.5 liegt sie bei 0.18 (vorher 0.375, das Rauschen kam fast nie darüber -> kaum Bäume)
	var fthr = lerp(0.5, -0.12, float(spec["forest"]))
	var grove = FastNoiseLite.new()
	grove.seed = seed_val + 71
	grove.frequency = 0.11
	var lone_p: float = 0.006 + 0.02 * float(spec["forest"])
	# benannte Orte (Dörfer, Lager, Masten …) bleiben frei von Bäumen
	var site_free: Array = []
	var Settle = load("res://scripts/settlement.gd")
	for sd in spec.get("sites", []):
		site_free.append(Vector3(Settle.resolve(sd["at"], starts).x, Settle.resolve(sd["at"], starts).y, float(sd.get("r", 12.0)) + 8.0))
	# Ortsangaben der Mission (Ziele, Spawns, Kamerapunkte) ebenfalls
	for at in spec.get("keep_free", []):
		var q: Vector2 = Settle.resolve(at, starts)
		site_free.append(Vector3(q.x, q.y, 9.0))
	for cz in G:
		for cx in G:
			if blocked[cz * G + cx] == 1:
				continue
			var wp = Vector2(cx * 2.0 - half + 1.0, cz * 2.0 - half + 1.0)
			if passes and (_bridge_dist(wp)<=4.0 or clear[(cz*2+1)*N+cx*2+1]):
				continue
			if spec.get("biome") == "volcanic" and wp.distance_to(Maps.volcano_center(SIZE)) < 31.0:
				continue
			var near_flat = false
			for f in flats:
				if wp.distance_to(Vector2(f.x, f.y)) < f.z + 4.0:
					near_flat = true
					break
			if near_flat:
				continue
			for sf in site_free:
				if wp.distance_to(Vector2(sf.x, sf.y)) < sf.z:
					near_flat = true
					break
			if near_flat:
				continue
			# Damm über den Mittelsee bleibt frei: sonst sperrt dichter Wald den einzigen Übergang
			if float(_ctx.get("cw", 0.0)) > 0.0:
				var ax: Vector2 = _ctx["axis"]
				if absf(wp.x * ax.y - wp.y * ax.x) < float(_ctx["cw"]) + 10.0 and absf(wp.dot(ax)) < float(_ctx["R"]) + 24.0:
					continue
			if spec.has("hand"):
				if HandMaps.tree_roll(spec, cx, cz, G) < HandMaps.forest(spec, wp) and height_at(wp.x, wp.y) > WATER_Y + 0.8:
					blocked[cz * G + cx] = 1
					tree_cells.append(Vector2i(cx, cz))
				continue
			var fv: float = forest.get_noise_2d(wp.x, wp.y)
			# im Wald dichter zur Mitte hin, am Waldrand lichter
			var dens: float = clampf(0.35 + (fv - fthr) * 2.2, 0.35, 0.85)
			var place := false
			if fv > fthr:
				place = rng.randf() < dens
			elif fv > fthr - 0.12:
				place = rng.randf() < 0.12   # lichter Waldsaum
			elif grove.get_noise_2d(wp.x, wp.y) > 0.45:
				place = rng.randf() < 0.3    # kleine Baumgruppen im offenen Land
			else:
				place = rng.randf() < lone_p  # Einzelbäume
			if place and height_at(wp.x, wp.y) > WATER_Y + 0.8:
				blocked[cz * G + cx] = 1
				tree_cells.append(Vector2i(cx, cz))

	# Erreichbarkeit: alles, was vom ersten Start nicht erreichbar ist, sperren
	var start_c = _cell_of(starts[0])
	if blocked[start_c.y * G + start_c.x] == 1:
		_why = "Start blockiert"
		return false
	var seen = PackedByteArray()
	seen.resize(G * G)
	seen.fill(0)
	var stack: Array = [start_c]
	seen[start_c.y * G + start_c.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + dv
			if n.x < 0 or n.y < 0 or n.x >= G or n.y >= G:
				continue
			var i = n.y * G + n.x
			if seen[i] == 1 or blocked[i] == 1:
				continue
			seen[i] = 1
			stack.append(n)
	for p in starts + depots:
		var c = _cell_of(p)
		if seen[c.y * G + c.x] == 0:
			_why = "unerreichbar bei %s" % str(p)
			return false
	for i in G * G:
		if seen[i] == 0:
			blocked[i] = 1
	return true
## Schnelle Vorschau einer Karte (Gewässer, Höhen, Startpunkte, Vorkommen) für das Startmenü.
func preview_image(sp: Dictionary, res: int) -> Image:
	var size = float(sp["size"])
	var half = size * 0.5
	var lay = Maps.layout(sp)
	_starts = lay["starts"]
	spec = sp
	SIZE = int(size)
	_layout = int(sp.get("layout", 0))
	_ctx = Maps.sea_ctx(sp, _starts)
	var seed_val = int(sp["seed"])
	var hills: float = sp["hills"]
	var hm = lerp(0.55, 1.5, hills)
	var ridge_thr = lerp(0.75, 0.4, hills)
	var lake_thr = lerp(0.55, 0.05, float(sp["water"]))
	var n1 = FastNoiseLite.new()
	n1.seed = seed_val
	n1.frequency = 0.007
	n1.fractal_octaves = 4
	var n2 = FastNoiseLite.new()
	n2.seed = seed_val + 7
	n2.frequency = 0.022
	n2.fractal_octaves = 3
	var lake = FastNoiseLite.new()
	lake.seed = seed_val + 13
	lake.frequency = 0.011
	lake.fractal_octaves = 5
	lake.fractal_gain = 0.55
	var warp = FastNoiseLite.new()
	warp.seed = seed_val + 31
	warp.frequency = 0.016
	warp.fractal_octaves = 3
	var wang: float = float(seed_val % 628) / 100.0
	var wca: float = cos(wang)
	var wsa: float = sin(wang)
	var ridge = FastNoiseLite.new()
	ridge.seed = seed_val + 21
	ridge.frequency = 0.013
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 2
	var flats: Array = []
	for s in _starts:
		flats.append(Vector3(s.x, s.y, 34.0 + max(0.0, size / 240.0 - 1.0) * 58.0))
	for d in lay["depots"]:
		flats.append(Vector3(d[0].x, d[0].y, 9.0))
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val
	var isl: Array = []
	var want = int(round(float(sp["islands"]) * 10.0))
	var itry = 0
	while isl.size() < want and itry < 120:
		itry += 1
		var ir = rng.randf_range(2.6, 6.5)
		var ip = Vector2(rng.randf_range(-half * 0.55, half * 0.55), rng.randf_range(-half * 0.55, half * 0.55))
		if ip.length() < ir + 5.0 or _wdist(ip) > -(ir + 4.5):
			continue
		var clash = false
		for o in isl:
			if Vector2(ip.x - o[0].x, ip.y - o[0].y).length() < ir + o[1] + 4.0:
				clash = true
		if not clash:
			isl.append([ip, ir])
	var img = Image.create(res, res, false, Image.FORMAT_RGB8)
	for y in res:
		for x in res:
			var wx = (x + 0.5) / res * size - half
			var wz = (y + 0.5) / res * size - half
			var h = (n1.get_noise_2d(wx, wz) * 7.5 + n2.get_noise_2d(wx, wz) * 1.6) * hm + 2.2
			var r = ridge.get_noise_2d(wx, wz)
			if r > ridge_thr:
				h += (r - ridge_thr) * 26.0 * lerp(0.7, 1.3, hills)
			var lx = wx + warp.get_noise_2d(wx, wz) * 30.0
			var lz = wz + warp.get_noise_2d(wx + 517.0, wz - 311.0) * 30.0
			var l = lake.get_noise_2d((lx * wca + lz * wsa) * 0.72, (-lx * wsa + lz * wca) * 1.3)
			if l > lake_thr:
				h -= (l - lake_thr) * 11.0 + pow(l - lake_thr, 2.0) * 90.0
			var e: float = min(half - abs(wx), half - abs(wz))
			if sp.has("hand"):
				h = HandMaps.ground(sp, n1, n2, Vector2(wx, wz))
				if e < 16.0:
					h += (16.0 - e) * (16.0 - e) * 0.085
				h = HandMaps.height(sp, Vector2(wx, wz), h)
				for f in flats:
					var dh = Vector2(wx, wz).distance_to(Vector2(f.x, f.y))
					if dh < f.z:
						h = lerp(h, 3.0, smoothstep(f.z, f.z * 0.6, dh))
				img.set_pixel(x, y, Color(0.05, 0.14, 0.22).lerp(Color(0.1, 0.25, 0.35), clamp((h + 3.0) / 3.0, 0.0, 1.0)) if h < WATER_Y else Color(0.22, 0.32, 0.12).lerp(Color(0.55, 0.52, 0.45), clamp((h - 2.0) / 9.0, 0.0, 1.0)))
				continue
			if e < 16.0:
				h += (16.0 - e) * (16.0 - e) * 0.085
			var p = Vector2(wx, wz)
			if _layout == 9:
				h = _mesa(p, h, r)
			var bd = _bridge_dist(p)
			if bd < 9.0:
				h = lerp(h, 1.6, smoothstep(9.0, 4.0, bd))
			for f in flats:
				var d = p.distance_to(Vector2(f.x, f.y))
				if d < f.z:
					h = lerp(h, 3.0, smoothstep(f.z, f.z * 0.6, d))
			var wd = _wdist(p) + warp.get_noise_2d(p.x * 1.4 + 90.0, p.y * 1.4) * 9.0 + n2.get_noise_2d(p.x, p.y) * 3.0
			if wd < 18.0:
				h = lerp(h, 1.4, smoothstep(18.0, 9.0, wd))
				if wd < 6.0:
					h = lerp(h, -2.8, smoothstep(6.0, 3.0, wd))
			for o in isl:
				var d2 = p.distance_to(o[0])
				if d2 < o[1] + 4.0:
					h = lerp(h, 1.5, smoothstep(o[1] + 3.0, o[1] * 0.55, d2))
			if sp.get("biome") == "volcanic":
				h = _volcano_height(p, size, h, n2.get_noise_2d(p.x * 2.5, p.y * 2.5))
			var c: Color
			if h < WATER_Y:
				c = Color(0.05, 0.14, 0.22).lerp(Color(0.1, 0.25, 0.35), clamp((h + 3.0) / 3.0, 0.0, 1.0))
			else:
				c = Color(0.22, 0.32, 0.12).lerp(Color(0.55, 0.52, 0.45), clamp((h - 2.0) / 9.0, 0.0, 1.0))
			img.set_pixel(x, y, c)
	for d in lay["depots"]:
		var px = int((d[0].x + half) / size * res)
		var pz = int((d[0].y + half) / size * res)
		var col = Defs.RES_COLORS[d[1]]
		for ox in range(-1, 2):
			for oz in range(-1, 2):
				img.set_pixel(clampi(px + ox, 0, res - 1), clampi(pz + oz, 0, res - 1), col)
	for s in _starts:
		var sx = int((s.x + half) / size * res)
		var sz = int((s.y + half) / size * res)
		for ox in range(-3, 4):
			for oz in range(-3, 4):
				img.set_pixel(clampi(sx + ox, 0, res - 1), clampi(sz + oz, 0, res - 1), Color(1, 1, 1))
	return img

func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int((p.x + Game.HALF) / 2.0), int((p.y + Game.HALF) / 2.0))

func height_at(x: float, z: float) -> float:
	return sample_height(heights,x,z)

func sample_height(field: PackedFloat32Array,x: float,z: float) -> float:
	var fx := clampf(x + Game.HALF, 0.0, SIZE - 0.001)
	var fz := clampf(z + Game.HALF, 0.0, SIZE - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var index := iz * N + ix
	var top := lerpf(field[index], field[index+1], tx)
	var bottom := lerpf(field[index+N], field[index+N+1], tx)
	return lerpf(top, bottom, fz-iz)

func normal_at(x: float, z: float) -> Vector3:
	return sample_normal(heights,x,z)

func sample_normal(field: PackedFloat32Array,x: float,z: float) -> Vector3:
	var hl = sample_height(field,x - 1.0, z)
	var hr = sample_height(field,x + 1.0, z)
	var hd = sample_height(field,x, z - 1.0)
	var hu = sample_height(field,x, z + 1.0)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()

func ground_y(x: float, z: float) -> float:
	return max(height_at(x, z), WATER_Y)

## Strahl gegen Gelände (Marschieren + Bisektion).
func raycast(origin: Vector3, dir: Vector3) -> Variant:
	var t = 0.0
	var prev = origin
	var step = 1.5
	for i in 600:
		t += step
		var p = origin + dir * t
		if p.y <= ground_y(p.x, p.z):
			var a = prev
			var b = p
			for k in 10:
				var m = (a + b) * 0.5
				if m.y <= ground_y(m.x, m.z):
					b = m
				else:
					a = m
			return b
		prev = p
		if p.y < -30.0:
			break
	return null

func _build_mesh() -> void:
	# Statische Mulden und Baumkronen einmal im Gitter auswerten.
	var shade := PackedColorArray()
	shade.resize(N * N)
	var verts = PackedVector3Array()
	var norms = PackedVector3Array()
	var uvs = PackedVector2Array()
	verts.resize(N * N)
	norms.resize(N * N)
	uvs.resize(N * N)
	for iz in N:
		for ix in N:
			var i = iz * N + ix
			var x = float(ix) - Game.HALF
			var z = float(iz) - Game.HALF
			verts[i] = Vector3(x, heights[i], z)
			var hl = heights[iz * N + max(ix - 1, 0)]
			var hr = heights[iz * N + min(ix + 1, N - 1)]
			var hd = heights[max(iz - 1, 0) * N + ix]
			var hu = heights[min(iz + 1, N - 1) * N + ix]
			norms[i] = Vector3(hl - hr, 2.0, hd - hu).normalized()
			var mean: float = (heights[iz*N+maxi(0,ix-5)] + heights[iz*N+mini(SIZE,ix+5)]
				+ heights[maxi(0,iz-5)*N+ix] + heights[mini(SIZE,iz+5)*N+ix])*0.25
			shade[i] = Color(1.0-smoothstep(0.2,3.5,mean-heights[i]),1,1)
			uvs[i] = Vector2(ix, iz) / float(N - 1)
	for cell in tree_cells:
		var cx: int = cell.x*2+1
		var cz: int = cell.y*2+1
		for z in range(maxi(0,cz-4),mini(N,cz+5)):
			for x in range(maxi(0,cx-4),mini(N,cx+5)):
				var d2 := (x-cx)*(x-cx)+(z-cz)*(z-cz)
				var i: int = z*N+x
				shade[i].r = minf(shade[i].r,smoothstep(0.0,18.0,d2))
	var idx = PackedInt32Array()
	idx.resize((N - 1) * (N - 1) * 6)
	var k = 0
	for iz in N - 1:
		for ix in N - 1:
			var a = iz * N + ix
			var b = a + 1
			var c = a + N
			var d = c + 1
			idx[k] = a; idx[k + 1] = b; idx[k + 2] = c
			idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c
			k += 6
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = shade
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	if DisplayServer.get_name()!="headless":
		rocks = preload("res://scripts/rock_field.gd").new()
		add_child(rocks)
		rocks.source.add_mesh_array(arr,Transform3D.IDENTITY)
	var am = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("sedimentary",spec.get("biome","") in ["steppe","ashland"])
	if DisplayServer.get_name()!="headless":
		mat.set_shader_parameter("runoff_tex",preload("res://scripts/erosion.gd").build(N,heights,norms,tree_cells,talus_sites))
	var nt = NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	var nn = FastNoiseLite.new()
	nn.frequency = 0.012
	nn.fractal_octaves = 5
	nt.noise = nn
	# Die Bodenstruktur liefert die Höhen für das Relief direkt im Shader.
	mat.set_shader_parameter("noise_tex", nt)
	mat.set_shader_parameter("stone_tex", preload("res://models/resources/bio_stone_albedo.png"))
	mat.set_shader_parameter("slate_tex",preload("res://models/strata/schiefer_heightmap.res"))
	mat.set_shader_parameter("soil_tex", preload("res://models/resources/bio_rubble_albedo.png"))
	for pair in [["turf","gras"],["litter","wald"],["earth","erde"]]:
		mat.set_shader_parameter(pair[0]+"_tex", load("res://models/ground/boden_%s_albedo.png" % pair[1]))
		mat.set_shader_parameter(pair[0]+"_n", load("res://models/ground/boden_%s_normal.png" % pair[1]))
	mat.set_shader_parameter("disturbance", battle.texture)
	mat.set_shader_parameter("ground_scars", battle.scars.texture)
	battle.ruts.bind(mat)
	furrows.shown.bind(mat)
	furrows.surface.setup(SIZE,mat,shade,heights,norms)
	mat.set_shader_parameter("crater_shape",Vector2(-battle.scars.DEPTH,battle.scars.RIM))

	mat.set_shader_parameter("fog_tex", Game.fog_tex)
	mat.set_shader_parameter("occ_tex", Game.occ_tex)
	mat.set_shader_parameter("map_size", float(SIZE))
	zone_tex = ImageTexture.create_from_image(_zone_image(128))
	mat.set_shader_parameter("zone_tex", zone_tex)
	var bio: Dictionary = load("res://scripts/biome.gd").of(self)
	if bio.has("grass_a"):
		var ca: Color = bio["grass_a"]
		var cb: Color = bio["grass_b"]
		mat.set_shader_parameter("bio_a", Vector3(ca.r, ca.g, ca.b))
		mat.set_shader_parameter("bio_b", Vector3(cb.r, cb.g, cb.b))
	mat.set_shader_parameter("snow_y", float(bio.get("snow_y", 999.0)))
	if spec.get("biome") == "tropical":
		mat.set_shader_parameter("surface_kind", 1)
		mat.set_shader_parameter("landmark_tex", load("res://models/resources/bio_mangrove_silt_albedo.png"))
	elif spec.get("biome") == "volcanic":
		mat.set_shader_parameter("surface_kind", 2)
		mat.set_shader_parameter("landmark_tex", load("res://models/resources/bio_basalt_lava_albedo.png"))
		mat.set_shader_parameter("crater_center", Maps.volcano_center(SIZE))

	var mi = MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.name = "TerrainMesh"
	add_child(mi)

func _build_water() -> void:
	var pm = PlaneMesh.new()
	pm.size = Vector2(SIZE + 180, SIZE + 180)
	pm.subdivide_width = 260
	pm.subdivide_depth = 260
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("n_ripple", load("res://models/water/water_ripple_normal.png"))
	water_mat.set_shader_parameter("n_swell", load("res://models/water/water_swell_normal.png"))
	water_mat.set_shader_parameter("foam_tex", load("res://models/water/water_foam_albedo.png"))
	water_mat.set_shader_parameter("caus_tex", load("res://models/water/water_caustics_albedo.png"))
	water_mat.set_shader_parameter("fog_tex", Game.fog_tex)
	current.setup(self)
	if DisplayServer.get_name()!="headless":
		wakes = preload("res://scripts/naval_water.gd").new()
		add_child(wakes)
		wakes.setup(self)
	var mi = MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = water_mat
	mi.position.y = WATER_Y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_props(placement: PackedFloat32Array) -> void:
	if OS.get_cmdline_user_args().has("--fauna"): print("BAEUME ", tree_cells.size(), " Zellen bei Raster ", Game.GRID)
	load("res://scripts/vegetation.gd").build(self,seed_used,placement)
	load("res://scripts/doodads.gd").build(self, seed_used)

## Farbiges Abbild für die Minikarte.
func minimap_image(res: int) -> Image:
	var img = Image.create(res, res, false, Image.FORMAT_RGB8)
	var tree_set = {}
	for tc in tree_cells:
		tree_set[tc] = true
	for y in res:
		for x in res:
			var wx = (x + 0.5) / res * SIZE - Game.HALF
			var wz = (y + 0.5) / res * SIZE - Game.HALF
			var h = height_at(wx, wz)
			var c: Color
			if h < WATER_Y:
				c = Color(0.06, 0.16, 0.22)
			else:
				var n = normal_at(wx, wz)
				c = Color(0.2, 0.27, 0.1).lerp(Color(0.38, 0.36, 0.32), clamp((1.0 - n.y) * 8.0, 0.0, 1.0))
				c = c.lightened(clamp(h * 0.02, -0.2, 0.25))
			var cx = int((wx + Game.HALF) / 2.0)
			var cz = int((wz + Game.HALF) / 2.0)
			if tree_set.has(Vector2i(cx, cz)):
				c = Color(0.08, 0.16, 0.06)
			img.set_pixel(x, y, c)
	return img
