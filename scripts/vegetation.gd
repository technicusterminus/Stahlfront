extends RefCounted
## Vegetation und Felsen: Gras, Blumen, Büsche, Schilf, Nadel- und Laubbäume, Felsbrocken.
## Alles als MultiMesh in Kacheln (für Sichtbarkeits-Culling), Wind per Shader.

const CHUNK := 30.0
const Maps = preload("res://scripts/maps.gd")
const FX = preload("res://scripts/fx.gd")

## Bäume je Rasterzelle: [MultiMesh, Index, Grundstellung] für Stamm und Krone (zum Umknicken)
static var tree_slots := {}
## Umgeknickte Bäume (Rasterzellen), für den Spielstand
static var felled: Array = []

static func build(t, seed_val: int) -> void:
	tree_slots = {}
	felled = []
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val + 5
	var dens = FastNoiseLite.new()
	dens.seed = seed_val + 41
	dens.frequency = 0.035
	var dry = FastNoiseLite.new()
	dry.seed = seed_val + 43
	dry.frequency = 0.02
	var kind = FastNoiseLite.new()
	kind.seed = seed_val + 47
	kind.frequency = 0.03

	var grass_mesh = _clump(rng, 15, 0.55, 0.032, 0.30)
	var short_mesh = _clump(rng, 13, 0.26, 0.028, 0.22)
	var tall_mesh = _clump(rng, 13, 1.0, 0.03, 0.32)
	var reed_mesh = _clump(rng, 7, 1.7, 0.035, 0.2)
	var flower_mesh = _flowers(rng)
	var bush_mesh = _shrub(rng, 5, 0.55, 0.35)

	var grass_m = _foliage(Color(0.42, 0.52, 0.28), Color(0.95, 1.0, 0.75), 0.13, 0.6, true, 0.45)
	var reed_m = _foliage(Color(0.35, 0.4, 0.22), Color(0.75, 0.7, 0.45), 0.2, 1.7, true, 0.3)
	var flower_m = _foliage(Color(0.9, 0.9, 0.9), Color(1, 1, 1), 0.1, 0.5, true, 0.5)
	var bush_m = _foliage(Color(0.38, 0.45, 0.3), Color(0.75, 0.8, 0.6), 0.05, 1.2, true, 0.2)
	for material in [grass_m, reed_m, flower_m, bush_m]:
		material.set_shader_parameter("disturbance", t.battle.texture)
	flower_m.set_shader_parameter("flowers", true)

	var grass := {}
	var grass_s := {}
	var grass_t := {}
	var flowers := {}
	var reeds := {}
	var bushes := {}
	var flats: Array = t.flat_list
	var bio: Dictionary = load("res://scripts/biome.gd").of(t)
	var gdens: float = float(bio.get("grass_dens", 1.0))
	var volcanic: bool = t.spec.get("biome", "") == "volcanic"
	var crater := Maps.volcano_center(t.SIZE)

	var lim: float = Game.HALF - 8.0
	var x: float = -lim
	while x < lim:
		var z: float = -lim
		while z < lim:
			var px = x + rng.randf_range(-0.45, 0.45)
			var pz = z + rng.randf_range(-0.45, 0.45)
			z += 0.64
			if volcanic and Vector2(px, pz).distance_to(crater) < 29.0:
				continue
			var h: float = t.height_at(px, pz)
			var n: Vector3 = t.normal_at(px, pz)
			# Schilf am Ufer und im Flachwasser
			if h > t.WATER_Y - 0.3 and h < t.WATER_Y + 0.45:
				if rng.randf() < 0.55:
					var s = rng.randf_range(0.7, 1.2)
					_add(reeds, Vector3(px, h, pz), s, rng, Color(0.75, 0.8, 0.55).lerp(Color(0.6, 0.5, 0.3), rng.randf() * 0.5))
				continue
			if h < t.WATER_Y + 0.45 or n.y < 0.84:
				continue
			var d = dens.get_noise_2d(px, pz) * 0.5 + 0.5
			var zr: Color = t.zone_at(px, pz)
			var meadow = max(1.0 - (zr.r + zr.g + zr.b + zr.a), 0.0)
			var dmul = meadow + zr.r * 0.75 + zr.g * 0.9 + zr.b * 0.95 + zr.a * 0.22
			if rng.randf() > d * 1.15 * dmul * gdens:
				continue
			var dr = clamp(dry.get_noise_2d(px, pz) * 1.6 + 0.2, 0.0, 1.0)
			var gc = Color(0.55, 0.8, 0.4).lerp(Color(0.95, 0.85, 0.5), dr * 0.7)
			gc = gc.lerp(Color(0.4, 0.6, 0.3), rng.randf() * 0.3)
			# Farbe nach Zone: Steppe strohgelb, Heide rötlich-braun, Waldboden dunkel, Fels grau-grün
			gc = gc.lerp(Color(0.83, 0.73, 0.38), zr.r * 0.8).lerp(Color(0.48, 0.55, 0.30), zr.g * 0.8)
			gc = gc.lerp(Color(0.28, 0.48, 0.26), zr.b * 0.7).lerp(Color(0.56, 0.6, 0.46), zr.a * 0.7)
			if bio.has("blade"):
				gc = gc.lerp(bio["blade"], float(bio["blade_amt"]) * (0.75 + rng.randf() * 0.4))
			var gs = rng.randf_range(0.7, 1.3)
			var pick = rng.randf()
			if pick < zr.g * 0.9 + zr.a * 0.85:
				_add(grass_s, Vector3(px, h, pz), gs, rng, gc)
			elif pick < zr.g * 0.9 + zr.a * 0.85 + zr.r * 1.1:
				_add(grass_t, Vector3(px, h, pz), gs * rng.randf_range(0.85, 1.15), rng, gc)
			else:
				_add(grass, Vector3(px, h, pz), gs, rng, gc)
			var fl = 0.035 * meadow * (1.0 - dr) + zr.g * 0.09 + zr.r * 0.012 + zr.b * 0.01
			if rng.randf() < fl:
				var fc = [Color(1, 1, 1), Color(1, 0.85, 0.2), Color(0.7, 0.45, 1.0), Color(0.95, 0.25, 0.2), Color(0.4, 0.6, 1.0)][rng.randi() % 5]
				if zr.g > 0.4:
					fc = [Color(0.75, 0.3, 0.7), Color(0.85, 0.4, 0.75), Color(0.6, 0.25, 0.6)][rng.randi() % 3]
				elif zr.r > 0.4:
					fc = [Color(1, 0.85, 0.25), Color(0.95, 0.6, 0.2)][rng.randi() % 2]
				_add(flowers, Vector3(px, h, pz), rng.randf_range(0.8, 1.2), rng, fc)
			if rng.randf() < 0.012 + zr.g * 0.02 + zr.b * 0.014 + zr.a * 0.004 and not _in_flat(px, pz, flats):
				var bc = Color(0.3, 0.45, 0.2).lerp(Color(0.45, 0.42, 0.22), dr * 0.6 + rng.randf() * 0.2)
				bc = bc.lerp(Color(0.4, 0.3, 0.3), zr.g * 0.7)
				_add(bushes, Vector3(px, h - 0.1, pz), rng.randf_range(0.7, 1.6), rng, bc)
		x += 0.64

	_emit_chunks(t, grass, grass_mesh, grass_m, 118.0)
	_emit_chunks(t, grass_s, short_mesh, grass_m, 96.0)
	_emit_chunks(t, grass_t, tall_mesh, grass_m, 132.0)
	_emit_chunks(t, flowers, flower_mesh, flower_m, 130.0)
	_emit_chunks(t, reeds, reed_mesh, reed_m, 170.0)
	_emit_chunks(t, bushes, bush_mesh, bush_m, 220.0, true)
	_trees(t, rng, kind)
	_rocks(t, rng)

static func _in_flat(x: float, z: float, flats: Array) -> bool:
	for f in flats:
		if Vector2(x, z).distance_to(Vector2(f.x, f.y)) < f.z:
			return true
	return false

static func _add(dict: Dictionary, p: Vector3, s: float, rng, col: Color) -> void:
	var k = Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))
	if not dict.has(k):
		dict[k] = []
	var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
	dict[k].append([Transform3D(b, p), col])

static func _emit_chunks(t, dict: Dictionary, mesh: Mesh, m: Material, vis_end: float, shadows := false, trees := false) -> void:
	for k in dict:
		var arr: Array = dict[k]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i][0])
			mm.set_instance_color(i, arr[i][1])
			if trees:
				var cell: Vector2i = Game.world_to_cell(arr[i][0].origin)
				if not tree_slots.has(cell):
					tree_slots[cell] = []
				tree_slots[cell].append([mm, i, arr[i][0]])
		var mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		t.add_child(mmi)

static func _foliage(base: Color, tip: Color, wind: float, sway_h: float, occ: bool, transl: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("fog_tex", Game.fog_tex)
	m.set_shader_parameter("occ_tex", Game.occ_tex)
	m.set_shader_parameter("use_occ", occ)
	m.set_shader_parameter("wind", wind)
	m.set_shader_parameter("sway_h", sway_h)
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("tip_col", tip)
	m.set_shader_parameter("translucency", transl)
	return m

# ---------------------------------------------------------------- Meshes

## Halme mit nach außen hängenden Spitzen und vereinzelten Rispen.
static func _clump(rng, blades: int, h: float, w: float, spread: float) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := PackedInt32Array()
	var cursor := 0
	for i in blades:
		var a = rng.randf() * TAU
		var r = sqrt(rng.randf()) * spread
		var base = Vector3(cos(a) * r, 0, sin(a) * r)
		var face = rng.randf() * TAU
		var right = Vector3(cos(face), 0, sin(face)) * w * (0.40 + 0.085 * (i % 4))
		var hh = h * rng.randf_range(0.6, 1.1)
		var lean = Vector3(cos(a), 0, sin(a)) * hh * rng.randf_range(0.26, 0.84)
		var bend := 0.73 + 0.09 * (i%5)
		var mid: Vector3 = base + lean * 0.23 + Vector3.UP * hh * 0.48
		var tip: Vector3 = base + lean*bend + Vector3.UP * hh * (0.94 - (bend-0.73)*0.66)
		var tint := Color("#d5b376") if i == 3 else Color.WHITE * (0.77 + 0.057 * (i%5))
		var crossbar: Vector3 = right.rotated(Vector3.UP,0.37*sin(face))*0.65
		var points := [base-right,base+right,mid-crossbar,mid+crossbar,tip]
		var normal: Vector3 = (Vector3.UP + lean*1.6).normalized()
		for j in [0,1,3,0,3,2,2,3,4]:
			st.set_color(tint if j<4 else tint.lerp(Color("#ffe7a9"),0.27))
			st.set_normal((normal + right*(8 if j%2 else -8)).normalized())
			st.add_vertex(points[j])
		# In der Ferne reicht ein Dreieck von der Wurzel zur Spitze.
		far.append_array(PackedInt32Array([cursor,cursor+1,cursor+8]))
		cursor += 9
		if h > 0.8 and i % 5 == 0:
			_leaf_blade(st, tip, (Vector3.UP + lean).normalized(), h*0.17, w*0.82, Color("#bf864e"))
			cursor += 6
	st.index()
	var arrays: Array = st.commit_to_arrays()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for j in far.size():
		far[j] = indices[far[j]]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{0.048:far})
	return mesh

static func _flowers(rng) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a = rng.randf() * TAU
		var r = rng.randf() * 0.18
		var p = Vector3(cos(a) * r, rng.randf_range(0.3, 0.48), sin(a) * r)
		# Die Blattfarbe ist unabhängig von der Blütenfarbe im MultiMesh.
		var foot := Vector3(p.x, -0.035, p.z) * 0.65
		var blade := Vector3(cos(a), 0, sin(a))
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(1,0))
		for v in [foot - blade*0.009, foot + blade*0.009, p]:
			st.add_vertex(v)
		_leaf_blade(st,foot.lerp(p,0.56), (blade+Vector3.UP*0.5).normalized(), 0.115, 0.023, Color.WHITE)
		st.set_uv(Vector2.ZERO)
		for j in 6:
			var yaw: float = a+j*TAU/6.0
			var dir := Vector3(cos(yaw),0.4+0.12*sin(j*4.0),sin(yaw)).normalized()
			_leaf_blade(st,p,dir,0.076,0.027,Color.WHITE)
		st.set_uv(Vector2(0,1))
		st.set_normal(Vector3.UP)
		for v in [p+Vector3(-0.028,0.01,-0.02),p+Vector3(0.028,0.01,-0.02),p+Vector3(0,0.012,0.03)]:
			st.add_vertex(v)
	st.index()
	return st.commit()

## Verzweigte Stauden. Zufallsfolge bleibt gleich, damit Bäume und Felsen
## in bestehenden Spielständen exakt an ihren Standorten bleiben.
static func _shrub(rng, blobs: int, r: float, spread: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blobs:
		var rr = r * rng.randf_range(0.7, 1.1)
		var a = rng.randf() * TAU
		var off = Vector3(cos(a) * spread * rng.randf(), rr * 0.75 + rng.randf() * spread * 0.6, sin(a) * spread * rng.randf())
		for k in 9:
			var yaw: float = a + k*2.39996
			var radial := Vector3(cos(yaw),0,sin(yaw))
			var tip: Vector3 = off + (radial * (k%3)*0.41 + Vector3.UP * (0.96-0.14*(k%4))) * rr
			var side := radial.cross(Vector3.UP)
			st.set_color(Color("#725947"))
			st.set_normal(Vector3.UP)
			for v in [-side*0.036, side*0.036, tip]:
				st.add_vertex(v)
			for j in 6:
				var dir := (radial * 0.58 + side * (1 if j%2 else -1) + Vector3.UP*(0.1+j*0.13)).normalized()
				var tint := Color("#807b52").lerp(Color("#fff9af"),j*0.18)
				_leaf_blade(st,tip*(0.32+j*0.13),dir,rr*0.59,rr*0.19,tint)
	st.index()
	return st.commit()

static func _rock_mesh(rng) -> ArrayMesh:
	var sm = SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.5
	sm.radial_segments = 12
	sm.rings = 7
	var arr = sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nz = FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.9
	for i in verts.size():
		var v = verts[i]
		var k = 1.0 + nz.get_noise_3dv(v) * 0.35
		v *= k
		v.y = max(v.y, -0.67) # an Böschungen bis in den Hang reichen
		verts[i] = Vector3(round(v.x * 6.0) / 6.0, v.y, round(v.z * 6.0) / 6.0).lerp(v, 0.6)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

# ---------------------------------------------------------------- Bäume

## Mischwald je nach Bodenzone, Höhenlage und Biom. Jedes Modell wird pro Kachel instanziert.
const TREE_COLORS := {
	"spruce": [Color(0.17, 0.30, 0.18), Color(0.22, 0.16, 0.11)],
	"pine": [Color(0.29, 0.39, 0.18), Color(0.35, 0.22, 0.14)],
	"oak": [Color(0.40, 0.48, 0.22), Color(0.27, 0.19, 0.13)],
	"willow": [Color(0.37, 0.56, 0.26), Color(0.26, 0.21, 0.16)],
	"birch": [Color(0.51, 0.61, 0.30), Color(0.52, 0.50, 0.44)],
	"snag": [Color(0.0, 0.0, 0.0), Color(0.32, 0.28, 0.23)],
	"mangrove": [Color(0.21, 0.52, 0.25), Color(0.27, 0.22, 0.17)],
	"palm": [Color(0.30, 0.63, 0.28), Color(0.40, 0.32, 0.22)],
}

static func _trees(t, rng, kind) -> void:
	var bio: Dictionary = load("res://scripts/biome.gd").of(t)
	var density: float = bio.get("trees", 1.0)
	var families := {}
	for cell in t.tree_cells:
		for k in 2:
			if rng.randf() > minf(density, 1.0):
				continue
			if k == 1 and rng.randf() > 0.35:
				continue # Begrenze die Zahl der Bäume pro Zelle.
			var x: float = cell.x * 2.0 - Game.HALF + rng.randf_range(0.2, 1.8)
			var z: float = cell.y * 2.0 - Game.HALF + rng.randf_range(0.2, 1.8)
			var y: float = t.height_at(x, z)
			var zone: Color = t.zone_at(x, z)
			var family := _tree_family(bio, zone, y, kind.get_noise_2d(x, z), rng.randf())
			if not families.has(family):
				families[family] = [[], []]
			var width: float = rng.randf_range(0.74, 1.26)
			var height: float = rng.randf_range(0.74, 1.34) * (0.86 if zone.a > 0.4 else 1.0)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(width, height, width))
			var pose := Transform3D(basis, Vector3(x, y, z))
			var leaf: Color = TREE_COLORS[family][0].lerp(bio.get("leaf", TREE_COLORS[family][0]), 0.28)
			leaf *= rng.randf_range(0.83, 1.18)
			families[family][0].append([pose, Color.WHITE])
			families[family][1].append([pose, leaf])
	var leaf_material := _foliage(Color(0.55, 0.63, 0.43), Color(0.98, 1.0, 0.85), 0.15, 5.5, false, 0.36)
	var shadows := not OS.get_cmdline_user_args().has("--notreeshadow")
	for family in families:
		var meshes := _tree_meshes(family)
		var bark: Color = TREE_COLORS[family][1] * 2.55
		bark.a = 1.0
		_emit_list(t, families[family][0], meshes[0], Game.resource_material("bio_bark", bark, 0.96, 0.39, 0.0, 0.0, false), false, true)
		if meshes[1] != null:
			_emit_list(t, families[family][1], meshes[1], leaf_material, shadows, true)

static func _tree_family(bio: Dictionary, zone: Color, height: float, patch: float, choice: float) -> String:
	if bio.get("mangrove", false):
		if height < 2.9:
			return "mangrove"
		return "palm" if choice < 0.68 else "oak"
	if choice < float(bio.get("dead", 0.0)):
		return "snag"
	if height < 1.4 or (zone.g > 0.37 and height < 3.8):
		return "willow" if choice < 0.75 else "birch"
	var conifers: float = bio.get("conifer", 0.52)
	conifers = clampf(conifers + 0.27 * zone.b + 0.26 * zone.a + 0.27 * smoothstep(3.5, 9.0, height), 0.0, 1.0)
	if choice < conifers:
		return "pine" if zone.a + zone.r > 0.38 or patch < -0.23 else "spruce"
	return "birch" if zone.b > 0.32 or patch < -0.16 else "oak"

static func _tree_meshes(family: String) -> Array:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.radial_segments = 8
	stem.rings = 1
	var clump := _tree_leaf_pad(family) if family not in ["snag", "palm"] else null
	var bases := {"spruce": 6.4, "pine": 5.7, "oak": 3.5, "willow": 3.7,
		"birch": 5.5, "snag": 4.9, "mangrove": 2.45, "palm": 5.7}
	var h: float = bases[family]
	var bend := Vector3(0.24, h * 0.58, -0.15)
	var tip := Vector3(-0.13, h, 0.18)
	var thick := 0.42 if family == "oak" else (0.19 if family == "birch" else 0.28)
	_tree_branch(wood, stem, Vector3(0, -0.45, 0), bend, thick, thick * 0.63)
	if family not in ["mangrove", "palm"]:
		for k in 5:
			var a := k*2.39996
			var base := Vector3(cos(a), -0.38, sin(a)) * thick * (2.1 + 0.45*(k%3))
			_tree_branch(wood, stem, Vector3(0,thick*2.4,0), base, thick*0.7, 0.036)
	_tree_branch(wood, stem, bend, tip, thick * 0.64, 0.038)

	if family == "spruce":
		for layer in 5:
			var y := 1.55 + layer * 0.94
			var width := 1.82 - layer * 0.28
			for j in 5:
				var yaw := layer * 0.71 + j * TAU / 5.0
				var p := Vector3(cos(yaw) * width * 0.57, y + sin(yaw * 2.0) * 0.20, sin(yaw) * width * 0.57)
				_tree_pad(crown, clump, p, Vector3(width * 1.04, 1.08, width * 0.93), yaw)
		_tree_pad(crown, clump, tip - Vector3(0, 0.28, 0), Vector3(0.68, 1.22, 0.68), 0.0)
	elif family == "palm":
		for j in 8:
			var yaw := 0.3 + j * TAU / 8.0
			_palm_frond(crown, tip, yaw, 2.25 + float(j % 3) * 0.30)
	else:
		var branches: int = {"oak": 6, "willow": 7, "birch": 5, "pine": 6, "snag": 5, "mangrove": 7}[family]
		var spread: float = {"oak": 1.8, "willow": 1.68, "birch": 0.95, "pine": 1.5, "snag": 1.2, "mangrove": 1.74}[family]
		var thickness: float = {"oak": 0.97, "willow": 1.24, "birch": 0.75, "pine": 0.47, "snag": 0.0, "mangrove": 0.53}[family]
		for j in branches:
			var yaw := 0.45 + j * 2.39996
			var reach := spread * (0.68 + 0.34 * sin(j * 1.91 + 1.8))
			var v := Vector3(cos(yaw), 0.0, sin(yaw))
			var joint := bend.lerp(tip, 0.08 + 0.12 * j)
			var fork := joint + v * reach * 0.52 + Vector3(0.0, 0.30, 0.0)
			var end := joint + v * reach + Vector3(0.0, 0.47 + 0.2 * sin(j), 0.0)
			_tree_branch(wood, stem, joint, fork, thick * 0.45, thick * 0.24)
			_tree_branch(wood, stem, fork, end, thick * 0.25, 0.026)
			if family == "snag":
				_tree_branch(wood, stem, fork, end + v.cross(Vector3.UP) * 0.4 + Vector3.UP * 0.38, 0.046, 0.014)
				continue
			var pad_height := thickness * (0.85 + 0.18 * cos(j))
			var pad_width := (0.75 + 0.17 * (j % 3)) * (0.96 if family == "birch" else 1.59)
			_tree_pad(crown, clump, end + Vector3.UP * 0.26, Vector3(pad_width, pad_height, pad_width * 0.91), yaw)
			if family in ["willow", "oak", "mangrove"]:
				var droop := -0.62 if family == "willow" else 0.06
				_tree_pad(crown, clump, end + v * 0.45 + Vector3.UP * droop, Vector3(pad_width * 0.66, pad_height * 0.78, pad_width * 0.54), yaw + 0.6)
			if family == "willow":
				var cross := v.cross(Vector3.UP)
				for stripe in [-0.75, 0.75]:
					var hanging := end + v * 0.43 + cross * float(stripe) * 0.32
					hanging.y -= 0.72 + 0.22 * absf(stripe)
					_tree_pad(crown, clump, hanging, Vector3(0.31, 1.8 + 0.22 * sin(j), 0.40), yaw)
		if family in ["pine","birch","willow"]:
			_tree_pad(crown,clump,tip-Vector3.UP*0.14,Vector3(1.42,1.15,1.26),0.72)
		if family == "oak" or family == "mangrove":
			var broad := 2.4 if family == "oak" else 2.1
			_tree_pad(crown, clump, tip + Vector3(-0.1, 0.44, 0.28), Vector3(broad, 1.06, broad * 0.88), 0.37)
	if family == "mangrove":
		for j in 6:
			var yaw := TAU * j / 6.0
			var v := Vector3(cos(yaw), 0.0, sin(yaw))
			var root := v * (1.10 + float(j % 3) * 0.19)
			var knee := v * 0.65 + Vector3.UP * (0.39 + 0.06 * j)
			_tree_branch(wood, stem, Vector3(0.0, 1.28, 0.0), knee, 0.13, 0.08)
			_tree_branch(wood, stem, knee, root - Vector3.UP * 0.16, 0.082, 0.040)
	if family=="snag":
		return [wood.commit(),null]
	if family=="palm":
		return [wood.commit(),crown.commit()]
	# Jedes Blatt besteht aus zwei Dreiecken. Im Fernbild ganze Blätter
	# auslassen und dabei beide Seiten jedes Zweigs beibehalten.
	var arrays := crown.commit_to_arrays()
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var reduced := PackedInt32Array()
	var far := PackedInt32Array()
	for i in range(0,full.size(),6):
		var leaf := i/6
		if leaf%3!=1:
			reduced.append_array(full.slice(i,i+6))
		if leaf%5 in [0,3]:
			far.append_array(full.slice(i,i+6))
	var canopy := ArrayMesh.new()
	canopy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{0.039:reduced,0.081:far})
	return [wood.commit(),canopy]

static func _tree_branch(st: SurfaceTool, mesh: CylinderMesh, a: Vector3, b: Vector3, base: float, tip: float) -> void:
	var span := b - a
	mesh.height = span.length()
	mesh.top_radius = tip
	mesh.bottom_radius = base
	var turn := Basis(Quaternion(Vector3.UP, span.normalized()))
	st.append_from(mesh, 0, Transform3D(turn, (a + b) * 0.5))

## Lockere, räumlich verteilte Zweige mit einzeln modellierten Blättern oder Nadelbüscheln.
static func _tree_leaf_pad(family: String) -> ArrayMesh:
	var needles: bool = family in ["spruce", "pine"]
	var length: float = {"spruce": 0.24, "pine": 0.27, "oak": 0.31, "willow": 0.30, "birch": 0.25, "mangrove": 0.28}[family]
	var half_width: float = {"spruce": 0.073, "pine": 0.056, "oak": 0.099, "willow": 0.057, "birch": 0.083, "mangrove": 0.099}[family]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = family.hash()
	for shoot in (6 if needles else 8):
		var angle := float(shoot) * 2.39996 + rng.randf_range(-0.24, 0.24)
		var height := -0.70 + float(shoot % 4) * 0.46
		var axis := Vector3(cos(angle), height, sin(angle)).normalized()
		var side := axis.cross(Vector3.UP).normalized()
		for pair in (4 if needles else 5):
			var t := 0.09 + (0.126 if needles else 0.077)*pair
			var stem := axis * t + Vector3.UP * (0.055 * sin(float(shoot + pair)))
			for s in [-1.0, 1.0]:
				var width := half_width * rng.randf_range(0.72, 1.22)
				var tilt := -0.25 if family == "willow" else rng.randf_range(-0.24, 0.29)
				var dir := (axis * (0.66 if needles else 0.42) + side * float(s) * 0.76 + Vector3.UP * tilt).normalized()
				var tint := Color("#a9c6a2").lerp(Color("#fff5bd"),pair*0.18) * rng.randf_range(0.77, 1.3)
				if needles:
					dir = (dir + Vector3.UP*(0.52*sin(shoot*2.4)-0.18)).normalized()
					width *= 1.18
				_leaf_blade(st, stem + side * float(s) * 0.012, dir, length * rng.randf_range(0.72, 1.22), width, tint, true)
	st.index()
	return st.commit()

static func _tree_pad(st: SurfaceTool, clump: Mesh, center: Vector3, size: Vector3, yaw: float) -> void:
	st.append_from(clump, 0, Transform3D(Basis(Vector3.UP, yaw).scaled(size), center))

static func _palm_frond(st: SurfaceTool, root: Vector3, yaw: float, length: float) -> void:
	var out := Vector3(cos(yaw), 0.0, sin(yaw))
	var left := out.cross(Vector3.UP)
	var prev := root
	for segment in range(1, 13):
		var t := float(segment) / 12.0
		var point := root + out * length * t + Vector3.UP * (sin(t * PI) * 0.57 - t * t * 0.85)
		_leaf_blade(st, prev, (point - prev).normalized(), (point - prev).length() + 0.03, 0.047 * (1.04 - t), Color(0.76, 0.83, 0.65))
		var leaflet := 0.20 + 0.65 * sin(PI * t)
		for s in [-1.0, 1.0]:
			var dir := (out * 0.43 + left * float(s) * 0.83 - Vector3.UP * (0.52 * t)).normalized()
			_leaf_blade(st, point - out * (0.05 if s < 0.0 else 0.0), dir, leaflet, 0.105 * (1.08 - t), Color.WHITE)
		prev = point

static func _leaf_blade(st: SurfaceTool, root: Vector3, dir: Vector3, length: float, width: float, tint: Color, canopy := false) -> void:
	var edge := dir.cross(Vector3.UP).normalized()
	var normal := edge.cross(dir)
	var tip := root + dir * length - normal * (length * 0.09)
	var center := root + dir * (length * 0.46) - normal * (width * 0.33)
	var lhs := center + edge * width
	var rhs := center - edge * width
	for p in [root, lhs, tip, root, tip, rhs]:
		if canopy:
			st.set_uv(Vector2(0.5+0.5*(p-root).dot(edge)/width,(p-root).dot(dir)/length))
		st.set_normal((normal+(p-center)*1.95).normalized())
		st.set_color(tint.darkened(0.27) if p==root else tint)
		st.add_vertex(p)

static func _emit_list(t, arr: Array, mesh: Mesh, m: Material, shadows: bool, trees := false) -> void:
	var dict := {}
	for e in arr:
		var p: Vector3 = e[0].origin
		var k = Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))
		if not dict.has(k):
			dict[k] = []
		dict[k].append(e)
	_emit_chunks(t, dict, mesh, m, 400.0, shadows, trees)

## Knickt den Baum in Zelle c in Richtung dir um und gibt die Zelle für Fahrzeuge frei.
## Wird nur aus der Spiellogik aufgerufen (Einschläge, Panzer), damit alle Rechner gleich bleiben.
static func knock(c: Vector2i, dir: Vector3, instant := false) -> bool:
	if not Game.terrain.tree_cells.has(c):
		return false
	felled.append(c)
	Game.terrain.tree_cells.erase(c)
	Game.terrain.blocked[c.y * Game.GRID + c.x] = 0
	Game.set_land_solid(c, false)
	if Game.astar_heavy != null:
		Game.astar_heavy.set_point_weight_scale(c, 1.0)
	var slots: Array = tree_slots.get(c, [])
	tree_slots.erase(c)
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3(1, 0, 0)
	var axis := Vector3.UP.cross(dir.normalized()).normalized()
	var ang := randf_range(1.38, 1.52)
	var fall := func(t: float):
		for sl in slots:
			var pose: Transform3D = sl[2]
			sl[0].set_instance_transform(sl[1], Transform3D(Basis(axis, ang * t) * pose.basis, pose.origin))
	if instant:
		fall.call(1.0)   # Spielstand laden: Baum liegt schon
		return true
	var tw := Game.fx_root.create_tween()
	tw.tween_method(fall, 0.0, 1.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(fall, 1.0, 0.95, 0.08)
	tw.tween_method(fall, 0.95, 1.0, 0.12)
	if not slots.is_empty():
		var tip: Vector3 = slots[0][2].origin + dir.normalized() * 3.0
		tw.tween_callback(func(): FX.dust(tip, 0.9))
	return true

## Alle Bäume im Umkreis knicken vom Mittelpunkt weg.
static func knock_area(pos: Vector3, radius: float) -> void:
	var c0: Vector2i = Game.world_to_cell(pos)
	var r := int(ceil(radius / 2.0))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dz)
			var cp: Vector3 = Game.cell_center(c)
			if Game.flat_dist(cp, pos) <= radius:
				knock(c, cp - pos)

## Stehende Bäume am Rand eines Einschlags fangen Feuer: nur Optik (Flammen und Rauch an der Krone,
## gut zehn Sekunden), höchstens max_fires Stück je Einschlag.
static func ignite_area(pos: Vector3, outer: float, inner: float, max_fires := 5) -> void:
	if not Game.is_visible_cell(pos):
		return
	var c0: Vector2i = Game.world_to_cell(pos)
	var r := int(ceil(outer / 2.0))
	var found: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := c0 + Vector2i(dx, dz)
			if not tree_slots.has(c):
				continue
			var d: float = Game.flat_dist(Game.cell_center(c), pos)
			if d > inner and d <= outer:
				found.append(c)
	found.shuffle()
	for c in found.slice(0, max_fires):
		var slot: Array = tree_slots[c][0]
		var pose: Transform3D = slot[2]
		var top: Vector3 = pose.origin + Vector3(0, 4.6 * pose.basis.get_scale().y, 0)
		var holder := Node3D.new()
		Game.fx_root.add_child(holder)
		holder.global_position = top
		# Glut, Rauch und Licht klein halten, die Optik tragen längliche Flammenzungen
		FX.flame(holder, Vector3(0, -0.6, 0), 0.6, true)
		for k in 3:
			FX.tongues(holder, Vector3(randf_range(-0.9, 0.9), randf_range(-1.8, 0.2), randf_range(-0.9, 0.9)), randf_range(1.0, 1.5))
		var stop := func():
			for ch in holder.get_children():
				if ch is GPUParticles3D:
					ch.emitting = false
		var tw := holder.create_tween()
		tw.tween_interval(randf_range(7.0, 11.0))
		tw.tween_callback(stop)
		tw.tween_interval(4.0)
		tw.tween_callback(holder.queue_free)

# ---------------------------------------------------------------- Felsen

static func _rocks(t, rng) -> void:
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/rock.gdshader")
	m.set_shader_parameter("fog_tex", Game.fog_tex)
	var nt = NoiseTexture2D.new()
	nt.seamless = true
	var fn = FastNoiseLite.new()
	fn.frequency = 0.03
	fn.fractal_octaves = 5
	nt.noise = fn
	var nn = NoiseTexture2D.new()
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 12.0
	var fn2 = FastNoiseLite.new()
	fn2.frequency = 0.05
	fn2.fractal_octaves = 4
	nn.noise = fn2
	m.set_shader_parameter("noise_tex", nt)
	m.set_shader_parameter("noise_n", nn)
	var meshes = [_rock_mesh(rng), _rock_mesh(rng), _rock_mesh(rng)]
	var lists = [[], [], []]
	var rbio: Dictionary = load("res://scripts/biome.gd").of(t)
	var volcanic: bool = t.spec.get("biome", "") == "volcanic"
	var crater := Maps.volcano_center(t.SIZE)
	# Felsen über die ganze Karte streuen (früher fest ±110 m aus der Zeit der kleinen Karten)
	var area_k: float = clampf(pow(Game.HALF / 120.0, 2.0), 1.0, 2.0)
	var lim: float = Game.HALF * 0.94
	for i in int(1400 * float(rbio.get("rocks", 1.0)) * area_k):
		var x = rng.randf_range(-lim, lim)
		var z = rng.randf_range(-lim, lim)
		if volcanic and Vector2(x, z).distance_to(crater) < 27.0:
			continue
		var n: Vector3 = t.normal_at(x, z)
		var h: float = t.height_at(x, z)
		if h < t.WATER_Y + 0.2:
			continue
		var steep = n.y < 0.9
		if not steep and rng.randf() > 0.06:
			continue
		var s = rng.randf_range(0.6, 2.4) if steep else rng.randf_range(0.3, 0.9)
		var b = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.3, 0.3))
		b = b.scaled(Vector3(s * rng.randf_range(0.8, 1.4), s * rng.randf_range(0.5, 0.9), s))
		var gv = rng.randf_range(0.3, 0.42)
		var col = Color(gv, gv * 0.97, gv * 0.9).lerp(Color(0.42, 0.36, 0.28), rng.randf() * 0.4)
		var site: Vector3 = Vector3(x, h, z) - n * (0.19 * s)
		lists[rng.randi() % 3].append([Transform3D(b, site), col])
	for j in 3:
		_emit_list(t, lists[j], meshes[j], m, true)
