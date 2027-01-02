extends RefCounted
## Vegetation und Felsen: Gras, Blumen, Büsche, Schilf, Nadel- und Laubbäume, Felsbrocken.
## Alles als MultiMesh in Kacheln (für Sichtbarkeits-Culling), Wind per Shader.

const CHUNK := 30.0
const Maps = preload("res://scripts/maps.gd")
const FX = preload("res://scripts/fx.gd")
const TreeBuilder = preload("res://scripts/tree_builder.gd")
const FLOOR_LIMIT := 3600

## Bäume je Rasterzelle: [MultiMesh, Index, Grundstellung] für Stamm und Krone (zum Umknicken)
static var tree_slots := {}
## Umgeknickte Bäume (Rasterzellen), für den Spielstand
static var felled: Array = []
static var fall_dirs := {}
static var charred := {}
static var _fires := {}

static func build(t, seed_val: int, placement: PackedFloat32Array) -> void:
	tree_slots = {}
	felled = []
	fall_dirs = {}
	charred = {}
	_fires = {}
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

	var grass_mesh = _clump(rng, 15, 0.46, 0.038, 0.39)
	var short_mesh = _clump(rng, 13, 0.24, 0.031, 0.29)
	var tall_mesh = _clump(rng, 13, 0.87, 0.034, 0.40)
	var reed_mesh = _clump(rng, 7, 1.7, 0.035, 0.2)
	var flower_mesh = _flowers(rng)
	# Früher würfelte hier der Strauch. Die Zahl der Würfe bleibt, damit Bäume und Felsen
	# in bestehenden Spielständen exakt an ihren Standorten stehen.
	for i in 5:
		rng.randf_range(0.7, 1.1)
		for k in 4:
			rng.randf()
	var bush_mesh = TreeBuilder.shrub()

	var grass_m = _foliage(Color(0.42, 0.52, 0.28), Color(0.95, 1.0, 0.75), 0.13, 0.6, true, 0.45)
	var reed_m = _foliage(Color(0.35, 0.4, 0.22), Color(0.75, 0.7, 0.45), 0.2, 1.7, true, 0.3)
	var flower_m = _foliage(Color(0.9, 0.9, 0.9), Color(1, 1, 1), 0.1, 0.5, true, 0.5)
	var bush_m = TreeBuilder.leaf_material(true)
	for material in [grass_m, reed_m, flower_m, bush_m]:
		material.set_shader_parameter("disturbance", t.battle.texture)
		material.set_shader_parameter("ground_scars", t.battle.scars.texture)
	flower_m.set_shader_parameter("flowers", true)
	for material in [grass_m,reed_m,flower_m]:
		t.ground_materials.append(material)
		t.battle.ruts.bind(material)
		t.furrows.shown.bind(material)

	var grass := {}
	var grass_s := {}
	var grass_t := {}
	var flowers := {}
	var reeds := {}
	var bushes := {}
	var flats: Array = t.flat_list
	var bio: Dictionary = load("res://scripts/biome.gd").of(t)
	var snow_y: float = bio.get("snow_y",999.0)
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
			var h: float = t.height_at(px,pz)
			# Die alte Hangprüfung erhält die Würfelfolge bis zu den Bäumen.
			# Die Wurzeln selbst folgen bereits der neuen Oberfläche.
			var n: Vector3 = t.sample_normal(placement,px,pz)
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
			var cover := 1.0
			if h>2.0:
				cover = smoothstep(0.65,0.93,t.normal_at(px,pz).y)
				cover *= 1.0-smoothstep(snow_y-0.7,snow_y+1.65,h+2.0*(d-0.5))
			var dr = clamp(dry.get_noise_2d(px, pz) * 1.6 + 0.2, 0.0, 1.0)
			var gc = Color(0.55, 0.8, 0.4).lerp(Color(0.95, 0.85, 0.5), dr * 0.7)
			gc = gc.lerp(Color(0.4, 0.6, 0.3), rng.randf() * 0.3)
			# Farbe nach Zone: Steppe strohgelb, Heide rötlich-braun, Waldboden dunkel, Fels grau-grün
			gc = gc.lerp(Color(0.83, 0.73, 0.38), zr.r * 0.8).lerp(Color(0.48, 0.55, 0.30), zr.g * 0.8)
			gc = gc.lerp(Color(0.28, 0.48, 0.26), zr.b * 0.7).lerp(Color(0.56, 0.6, 0.46), zr.a * 0.7)
			if bio.has("blade"):
				gc = gc.lerp(bio["blade"], float(bio["blade_amt"]) * (0.75 + rng.randf() * 0.4))
			# Niedrige trockene Stellen wechseln mit hohen, satten Büscheln.
			var lush := smoothstep(0.24,0.73,d - dr*0.19)
			gc = gc.lerp(Color(0.86,0.68,0.39), (1.0-lush)*0.38)
			var gs = rng.randf_range(0.7, 1.3) * lerpf(0.66,1.22,lush)*cover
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
				_add(flowers, Vector3(px, h, pz), rng.randf_range(0.8, 1.2)*cover, rng, fc)
			if rng.randf() < 0.012 + zr.g * 0.02 + zr.b * 0.014 + zr.a * 0.004 and not _in_flat(px, pz, flats):
				# Verhältnis zur Farbe im Zweigatlas: trocken gelblich, Heide rötlich
				var bc = Color(1.0, 1.0, 1.0).lerp(Color(1.45, 1.05, 0.85), dr * 0.6 + rng.randf() * 0.2)
				bc = bc.lerp(Color(1.4, 0.8, 1.25), zr.g * 0.7)
				_add(bushes, Vector3(px, h - 0.1, pz), rng.randf_range(0.7, 1.6)*sqrt(cover), rng, bc)
		x += 0.64

	_emit_chunks(t, grass, grass_mesh, grass_m, 118.0)
	_emit_chunks(t, grass_s, short_mesh, grass_m, 96.0)
	_emit_chunks(t, grass_t, tall_mesh, grass_m, 132.0)
	_emit_chunks(t, flowers, flower_mesh, flower_m, 130.0)
	_emit_chunks(t, reeds, reed_mesh, reed_m, 170.0)
	_emit_chunks(t, bushes, bush_mesh, bush_m, 220.0, true)
	_trees(t, rng, kind)
	_rocks(t, rng)

## Erst nach dem Straßenbau. Eigener Zufall lässt die Baumstandorte unberührt.
static func forest_floor(t) -> void:
	if tree_slots.is_empty():
		return
	var m := _foliage(Color(0.45,0.59,0.44),Color(0.88,0.93,0.88),0.105,0.7,true,0.38)
	t.ground_materials.append(m)
	m.set_shader_parameter("disturbance",t.battle.texture)
	m.set_shader_parameter("ground_scars",t.battle.scars.texture)
	t.battle.ruts.bind(m)
	t.furrows.shown.bind(m)
	var bio := preload("res://scripts/biome.gd").of(t)
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed_used+5939
	var dry: bool = t.spec.get("biome") in ["steppe","ashland","volcanic"]
	var jungle: bool = bio.get("mangrove",false)
	m.set_shader_parameter("broadleaf",jungle)
	var hue := Color(0.31,0.48,0.21) if not jungle else Color(0.19,0.54,0.26)
	if dry:
		hue = Color(0.86,0.65,0.34)
		m.set_shader_parameter("tip_col",Color(1.0,0.94,0.82))
	var groups := {}
	var used := {}
	var cells := tree_slots.keys()
	# Stichprobe über die ganze Karte, auch wenn ein dichtes Biom ans Limit stößt.
	for i in range(cells.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var tmp = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	for c in cells:
		var foot: Vector3 = tree_slots[c][0][2].origin
		var yaw := rng.randf()*TAU
		var center := foot+Vector3(cos(yaw),0,sin(yaw))*rng.randf_range(1.28,3.55)
		for i in (4 if dry else 6):
			if used.size()>=FLOOR_LIMIT:
				break
			var p := center+Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))
			var key := Vector2i(floori(p.x*1.3),floori(p.z*1.3))
			if used.has(key) or maxf(absf(p.x),absf(p.z))>=Game.HALF-1.0 or Game.on_road(p) or _in_flat(p.x,p.z,t.flat_list):
				continue
			p.y = t.height_at(p.x,p.z)
			if p.y<t.WATER_Y+0.12 or p.y>float(bio.get("snow_y",999.0)) or t.normal_at(p.x,p.z).y<0.86:
				continue
			used[key] = true
			var scale := rng.randf_range(0.5,1.15) * (1.25 if jungle else 1.0)
			var tint := hue.lerp(Color(0.86,0.73,0.36),rng.randf_range(0.0,0.34))
			_add(groups,p,scale,rng,tint*rng.randf_range(0.71,1.18))
		if used.size()>=FLOOR_LIMIT:
			break
	var mesh := preload("res://scripts/forest_floor.gd").new().rosette(dry,jungle)
	mesh.resource_name = "Understory"
	_emit_chunks(t,groups,mesh,m,86.0,true)

static func _in_flat(x: float, z: float, flats: Array) -> bool:
	for f in flats:
		if Vector2(x, z).distance_to(Vector2(f.x, f.y)) < f.z:
			return true
	return false

static func _add(dict: Dictionary, p: Vector3, s: float, rng, col: Color) -> void:
	var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
	if s<0.14:
		return
	var k = Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))
	if not dict.has(k):
		dict[k] = []
	dict[k].append([Transform3D(b, p), col])

static func _emit_chunks(t, dict: Dictionary, mesh: Mesh, m: Material, vis_end: float, shadows := false, trees := false, fences := false) -> void:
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
			if fences:
				t.battle.fences.register(mm, i, arr[i][0], m)
			if trees:
				var cell: Vector2i = Game.world_to_cell(arr[i][0].origin)
				if not tree_slots.has(cell):
					tree_slots[cell] = []
				tree_slots[cell].append([mm, i, arr[i][0], arr[i][1]])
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
		if h<1.0 and i%2==0:
			# Jüngere, feine Seitentriebe nur im Nahbereich.
			var shoot: Vector3 = lean.rotated(Vector3.UP,1.42)
			_leaf_blade(st,base-Vector3.UP*0.025,(Vector3.UP*hh+shoot).normalized(),hh*0.81,w*0.39,tint)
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

static func _rock_mesh(rng) -> ArrayMesh:
	var sm = SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.5
	sm.radial_segments = 22
	sm.rings = 12
	var arr = sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nz = FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.9
	# Bruchflächen aus eigenem Zufall: Findlinge brechen, sie sind keine Eier.
	var cut := RandomNumberGenerator.new()
	cut.seed = nz.seed
	var planes: Array[Plane] = []
	for i in 9:
		var yaw := i * 2.39996 + cut.randf_range(-0.4, 0.4)
		planes.append(Plane(Vector3(cos(yaw), cut.randf_range(-0.2, 1.1), sin(yaw)).normalized(), cut.randf_range(0.62, 0.86)))
	for i in verts.size():
		var v = verts[i]
		var k = 1.0 + nz.get_noise_3dv(v) * 0.35
		v *= k
		for plane in planes:
			v -= plane.normal * maxf(0.0, plane.distance_to(v)) * 0.88
		v *= 1.12
		v.y = max(v.y, -0.67) # an Böschungen bis in den Hang reichen
		verts[i] = v
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

# ---------------------------------------------------------------- Bäume

## Mischwald je nach Bodenzone, Höhenlage und Biom. Jedes Modell wird pro Kachel instanziert.
## Grundton der Krone, Bezug für die Laubfarbe des Bioms.
const TREE_COLORS := {
	"spruce": Color(0.17, 0.30, 0.18),
	"pine": Color(0.29, 0.39, 0.18),
	"oak": Color(0.40, 0.48, 0.22),
	"willow": Color(0.37, 0.56, 0.26),
	"birch": Color(0.51, 0.61, 0.30),
	"snag": Color(0.3, 0.3, 0.3),
	"mangrove": Color(0.21, 0.52, 0.25),
	"palm": Color(0.30, 0.63, 0.28),
}
const VARIANTS := 2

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
			var patch: float = kind.get_noise_2d(x,z)
			var family := _tree_family(bio, zone, y, patch, rng.randf())
			var width: float = rng.randf_range(0.74, 1.26)
			var height: float = rng.randf_range(0.74, 1.34) * (0.86 if zone.a > 0.4 else 1.0)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(width, height, width))
			var pose := Transform3D(basis, Vector3(x, y, z))
			var own: Color = TREE_COLORS[family]
			var hue: Color = own.lerp(bio.get("leaf", own), 0.35)
			# Kühle Altbestände im Schatten, hellere Triebspitzen in Lichtungen.
			hue *= Color(0.69,0.85,0.98).lerp(Color(1.11,1.04,0.79),smoothstep(-0.43,0.36,patch))
			var light: float = rng.randf_range(0.83, 1.18)
			# Wuchsform aus dem Standort, ohne den gemeinsamen Zufall weiterzudrehen
			var variant := int(absf(x * 7.3 + z * 3.1)) % VARIANTS
			var key := [family, variant]
			if not families.has(key):
				families[key] = [[], []]
			families[key][0].append([pose, Color.WHITE])
			families[key][1].append([pose, Color(hue.r / own.r, hue.g / own.g, hue.b / own.b) * light * (0.66 if family == "palm" else 1.0)])
	var leaf_material := TreeBuilder.leaf_material()
	var shadows := not OS.get_cmdline_user_args().has("--notreeshadow")
	for key in families:
		var meshes := _tree_meshes(key[0], key[1])
		_emit_list(t, families[key][0], meshes[0], TreeBuilder.bark_material(key[0]), shadows, true)
		if meshes[1] != null:
			_emit_list(t, families[key][1], meshes[1], leaf_material, shadows, true)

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

static func _tree_meshes(family: String, variant := 0) -> Array:
	return TreeBuilder.tree(family, variant)

static func _leaf_blade(st: SurfaceTool, root: Vector3, dir: Vector3, length: float, width: float, tint: Color) -> void:
	var edge := dir.cross(Vector3.UP).normalized()
	var normal := edge.cross(dir)
	var tip := root + dir * length - normal * (length * 0.09)
	var center := root + dir * (length * 0.46) - normal * (width * 0.33)
	var lhs := center + edge * width
	var rhs := center - edge * width
	for p in [root, lhs, tip, root, tip, rhs]:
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
	if dir.length_squared() < 0.0001:
		dir = Vector3(1, 0, 0)
	dir = dir.normalized()
	fall_dirs[c] = dir
	if slots.is_empty():
		return true
	var axis := Vector3.UP.cross(dir)
	var tip: Vector3
	# Stamm und Krone drehen um dieselbe Wurzel. Der höchste Auflagepunkt
	# zwischen Wurzel und Krone bestimmt, wie weit der Baum am Hang kippt.
	var angles := PackedFloat32Array()
	for sl in slots:
		var pose: Transform3D = sl[2]
		var reach := 4.5*pose.basis.y.length()
		var slope := -0.75
		for i in range(1,4):
			var step := reach*i/3.0
			tip = pose.origin+dir*step
			tip.y = Game.terrain.height_at(tip.x,tip.z)
			slope = maxf(slope,(tip.y-pose.origin.y)/step)
		angles.append(PI*0.5-atan(slope+0.07))
	var fire = _fires.get(c)
	var root: Vector3 = slots[0][2].origin
	var fall := func(t: float):
		for i in slots.size():
			var sl: Array = slots[i]
			var pose: Transform3D = sl[2]
			var rot := Basis(axis,angles[i]*t)
			var b := rot*pose.basis
			var contact := smoothstep(0.82,1.0,t)
			b = b.scaled_local(Vector3(1.0-contact*0.14,1.0,1.0-contact*0.14))
			sl[0].set_instance_transform(sl[1],Transform3D(b,pose.origin+Vector3.UP*0.095*contact))
			if i==0 and is_instance_valid(fire):
				fire.global_position = root+rot*Vector3.UP*4.6*pose.basis.y.length()
	if instant:
		fall.call(1.0)   # Spielstand laden: Baum liegt schon
		return true
	var tw := Game.fx_root.create_tween()
	var mass: float = slots[0][2].basis.y.length()
	tw.tween_method(fall,0.0,0.095,0.16)
	tw.tween_method(fall,0.095,1.0,0.52+0.26*mass).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): FX.dust(tip,1.2*mass))
	tw.tween_method(fall,1.0,0.94,0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(fall,0.94,1.0,0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return true

## Nur aus der synchronen Trefferberechnung aufrufen. Der Einschlag verändert das Wegenetz,
## auch wenn er außerhalb des Blickfelds liegt. Das Feuer am Rand ist lokal.
static func blast_trees(pos: Vector3, splash: float, ignite := true) -> void:
	var y: float = Game.terrain.height_at(pos.x,pos.z)
	if y<=Game.terrain.WATER_Y or absf(pos.y-y)>3.0 or splash<1.5:
		return
	knock_area(pos,splash*0.6)
	if ignite:
		ignite_area(pos,splash*1.3,splash*0.6)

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

static func char_tree(c: Vector2i) -> void:
	if not tree_slots.has(c):
		return
	charred[c] = true
	for sl in tree_slots[c]:
		sl[0].set_instance_color(sl[1],sl[3]*Color(0.38,0.18,0.11))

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
			if not tree_slots.has(c) or is_instance_valid(_fires.get(c)):
				continue
			var d: float = Game.flat_dist(Game.cell_center(c), pos)
			if d > inner and d <= outer:
				found.append(c)
	found.shuffle()
	for c in found.slice(0, max_fires):
		var slot: Array = tree_slots[c][0]
		var pose: Transform3D = slot[2]
		char_tree(c)
		Game.terrain.battle.burn(pose.origin,2.1*pose.basis.y.length())
		var top: Vector3 = pose.origin + Vector3(0, 4.6 * pose.basis.get_scale().y, 0)
		var holder := Node3D.new()
		_fires[c] = holder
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
	m.set_shader_parameter("noise_tex", nt)
	m.set_shader_parameter("stone_tex", load("res://models/resources/bio_stone_albedo.png"))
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
		var variant: int = rng.randi() % 3
		# Keep the random sequence, but let bedrock replace round boulders on steep cuts.
		if n.y<0.86 or h>4.5 or (h>3.5 and s>1.2):
			continue
		if t.spec.get("biome") in ["ashland","steppe"]:
			col *= Color(0.94,0.54,0.34)
		lists[variant].append([Transform3D(b, site), col])
	for j in 3:
		_emit_list(t, lists[j], meshes[j], m, true)
