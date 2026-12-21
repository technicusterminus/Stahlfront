extends RefCounted
## Prozedurale Modelle aus Grundkoerpern. Vorwaerts = +Z.

const ART_SURFACES = preload("res://scripts/art_surfaces.gd")

static var _meshes = {}
static var _mats = {}

# ---------------------------------------------------------------- Materialien

static func mat(col: Color, metal := 0.3, rough := 0.55, emit := 0.0) -> StandardMaterial3D:
	var key = "%s|%s|%s|%s" % [col.to_html(), metal, rough, emit]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

# ---------------------------------------------------------------- Fraktionsstil
# Waehrend ein Modell gebaut wird, liefern paint/dark/steel/olive/wall/concrete
# Hard-Surface-Materialien im Stil der Fraktion (Tarnmuster, Fugen, Rost, Schmutz).

static var _fac = ""
static var _team = Color.WHITE
static var _bld = false
static var _tex = {}
static var _soldier = false
static var _painted_materials = {}

const STYLE = {
	"west":   {"panel": 1.7, "pw": 0.018, "rivet": 0.0, "rust": 0.03, "dirt": 0.18, "metal": 0.55, "rough": 0.3, "grain": 0.1, "nd": 0.35, "ds": 2.4, "camo_scale": 0.075},
	"red":    {"panel": 0.85, "pw": 0.028, "rivet": 1.0, "rust": 0.24, "dirt": 0.5, "metal": 0.35, "rough": 0.56, "grain": 0.2, "nd": 0.8, "ds": 1.6, "camo_scale": 0.13},
	"shadow": {"panel": 1.15, "pw": 0.034, "rivet": 0.6, "rust": 0.5, "dirt": 0.65, "metal": 0.2, "rough": 0.72, "grain": 0.3, "nd": 1.3, "ds": 1.2, "camo_scale": 0.12},
}

static func set_style(faction: String, team: Color, building := false) -> void:
	_fac = faction
	_team = team
	_bld = building

static func clear_style() -> void:
	_fac = ""

static func _gradient(stops: Array) -> Gradient:
	var g = Gradient.new()
	var offs = PackedFloat32Array()
	var cols = PackedColorArray()
	for s in stops:
		offs.append(s[0])
		cols.append(s[1])
	g.offsets = offs
	g.colors = cols
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return g

## Tarnmuster je Fraktion, mit einem Farbton der Spielerfarbe.
static func camo_tex(faction: String, team: Color) -> Texture2D:
	var key = "camo_%s_%s" % [faction, team.to_html()]
	if _tex.has(key):
		return _tex[key]
	var nt = NoiseTexture2D.new()
	nt.seamless = true
	var fn = FastNoiseLite.new()
	fn.seed = hash(faction)
	match faction:
		"west":   # digitales Pixelmuster
			nt.width = 64
			nt.height = 64
			fn.frequency = 0.09
			fn.fractal_octaves = 2
			nt.color_ramp = _gradient([[0.0, Color(0.27, 0.3, 0.35)], [0.42, Color(0.47, 0.5, 0.54)], [0.62, Color(0.6, 0.62, 0.64)], [0.8, team.lerp(Color(0.45, 0.48, 0.52), 0.35)]])
		"red":    # grobes Waldmuster
			nt.width = 512
			nt.height = 512
			fn.frequency = 0.011
			fn.fractal_octaves = 3
			nt.color_ramp = _gradient([[0.0, Color(0.06, 0.08, 0.05)], [0.33, Color(0.19, 0.23, 0.12)], [0.6, Color(0.3, 0.27, 0.16)], [0.8, (team * 0.6).lerp(Color(0.2, 0.15, 0.1), 0.3)]])
		_:        # zusammengeflickte Wuestenplatten
			nt.width = 512
			nt.height = 512
			fn.noise_type = FastNoiseLite.TYPE_CELLULAR
			fn.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
			fn.frequency = 0.022
			nt.color_ramp = _gradient([[0.0, Color(0.5, 0.41, 0.27)], [0.3, Color(0.63, 0.54, 0.37)], [0.55, Color(0.36, 0.24, 0.14)], [0.75, team.lerp(Color(0.55, 0.45, 0.3), 0.4)]])
	nt.noise = fn
	_tex[key] = nt
	return nt

static func _shared(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var nt = NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	var fn = FastNoiseLite.new()
	fn.fractal_octaves = 5
	if name == "grime":
		fn.frequency = 0.02
	else:
		fn.frequency = 0.06
		nt.as_normal_map = true
		nt.bump_strength = 10.0
	nt.noise = fn
	_tex[name] = nt
	return nt

## Hard-Surface-Material. kind: camo, roof, dark, steel, olive, wall, concrete.
static func hard(kind: String, col := Color.WHITE) -> Material:
	var key = "hs_%s_%s_%s_%s" % [_fac, kind, _team.to_html(), col.to_html()]
	if _mats.has(key):
		return _mats[key]
	var st: Dictionary = STYLE[_fac]
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/hardsurface.gdshader")
	m.set_shader_parameter("grime", _shared("grime"))
	m.set_shader_parameter("detail_n", _shared("detail"))
	m.set_shader_parameter("panel_scale", st["panel"])
	m.set_shader_parameter("panel_width", st["pw"])
	m.set_shader_parameter("rivet", st["rivet"])
	m.set_shader_parameter("rust", st["rust"])
	m.set_shader_parameter("dirt", st["dirt"])
	m.set_shader_parameter("grain", st["grain"])
	m.set_shader_parameter("metallic_v", st["metal"])
	m.set_shader_parameter("rough_v", st["rough"])
	m.set_shader_parameter("normal_depth", st["nd"])
	m.set_shader_parameter("detail_scale", st["ds"])
	m.set_shader_parameter("camo_scale", st["camo_scale"])
	m.set_shader_parameter("use_camo", kind == "camo" or kind == "uniform")
	if kind == "camo":
		# Lackierte Flächen reflektieren anders als blankes Metall. Kleine Fugen
		# und zurückhaltender Schmutz lassen die Form in der RTS-Kamera lesbar.
		m.set_shader_parameter("metallic_v", 0.13)
		m.set_shader_parameter("rough_v", maxf(st["rough"], 0.48))
		m.set_shader_parameter("panel_width", st["pw"] * 0.55)
		m.set_shader_parameter("rivet", st["rivet"] * 0.45)
		m.set_shader_parameter("dirt", st["dirt"] * 0.6)
		m.set_shader_parameter("normal_depth", st["nd"] * 0.5)
		m.set_shader_parameter("camo_weight", 0.68)
	if kind == "uniform":
		m.set_shader_parameter("cloth", true)
		m.set_shader_parameter("camo_scale", st["camo_scale"] * 6.0)
		m.set_shader_parameter("panel_lines", false)
		m.set_shader_parameter("metallic_v", 0.0)
		m.set_shader_parameter("rough_v", 0.83)
		m.set_shader_parameter("rust", 0.0)
		m.set_shader_parameter("dirt", 0.08)
		m.set_shader_parameter("normal_depth", 0.13)
		m.set_shader_parameter("camo_weight", 0.62)
	m.set_shader_parameter("camo", camo_tex(_fac, _team))
	var base := col
	match kind:
		"roof":
			base = _team.lerp(Color(0.31, 0.32, 0.31), 0.53)
			m.set_shader_parameter("metallic_v", 0.14)
			m.set_shader_parameter("rough_v", maxf(st["rough"], 0.50))
			m.set_shader_parameter("normal_depth", st["nd"] * 0.64)
			m.set_shader_parameter("dirt", st["dirt"] * 0.65)
		"ceramic", "turret_ceramic", "industrial":
			m.set_shader_parameter("panel_lines", false)
			m.set_shader_parameter("metallic_v", 0.16)
			m.set_shader_parameter("rough_v", 0.59)
			m.set_shader_parameter("grain", 0.13)
			m.set_shader_parameter("rust", 0.025)
			m.set_shader_parameter("dirt", 0.098 if kind == "turret_ceramic" else 0.27)
			m.set_shader_parameter("normal_depth", 0.24)
			m.set_shader_parameter("coating_wear", 0.84 if kind == "ceramic" else 0.55)
		"dark":
			base = Color(0.07, 0.07, 0.075)
		"steel":
			base = Color(0.42, 0.43, 0.45)
			m.set_shader_parameter("metallic_v", 0.85)
			m.set_shader_parameter("rough_v", st["rough"] * 0.6)
		"olive":
			base = {"west": Color(0.3, 0.32, 0.34), "red": Color(0.2, 0.23, 0.13), "shadow": Color(0.42, 0.34, 0.22)}[_fac]
		"camo", "uniform":
			base = {"west": Color(0.35, 0.39, 0.43), "red": Color(0.31, 0.34, 0.25), "shadow": Color(0.47, 0.4, 0.31)}[_fac]
			if kind == "uniform" and ART_SURFACES.active():
				base = ART_SURFACES.FABRIC_COLORS[_fac]
				m.set_shader_parameter("camo_weight", 0.46)
		"wall", "concrete":
			base = col
			m.set_shader_parameter("metallic_v", 0.05 if kind == "concrete" or _fac != "west" else 0.3)
			m.set_shader_parameter("rough_v", 0.85 if kind == "concrete" or _fac == "shadow" else 0.55)
			m.set_shader_parameter("panel_scale", st["panel"] * 0.45)
			m.set_shader_parameter("rivet", 0.0)
			m.set_shader_parameter("dirt", st["dirt"] * 0.8)
	m.set_shader_parameter("base_col", base)
	var surface_kind := "metal"
	if kind == "uniform":
		surface_kind = "fabric"
	elif kind == "concrete" or (kind == "wall" and _fac == "red"):
		surface_kind = "concrete"
	elif kind == "wall" and _fac == "shadow":
		surface_kind = "timber"
	ART_SURFACES.apply_shader(m, surface_kind)
	_mats[key] = m
	return m

static func paint(col: Color) -> Material:
	if _fac != "":
		return hard("roof" if _bld else "camo")
	return mat(col, 0.55, 0.38)

static func dark() -> Material:
	if _fac != "":
		return hard("dark")
	return mat(Color(0.09, 0.09, 0.1), 0.5, 0.7)

static func steel() -> Material:
	if _fac != "":
		return hard("steel")
	return mat(Color(0.45, 0.46, 0.48), 0.85, 0.32)

static func olive() -> Material:
	if _fac != "":
		return hard("olive")
	return mat(Color(0.24, 0.27, 0.17), 0.2, 0.75)

static func concrete() -> Material:
	if _fac != "":
		return hard("concrete", Color(0.46, 0.46, 0.45))
	return mat(Color(0.46, 0.46, 0.45), 0.0, 0.92)

static func glass() -> StandardMaterial3D:
	return mat(Color(0.05, 0.08, 0.1), 0.9, 0.08)

static func glow(col: Color, e := 3.0) -> StandardMaterial3D:
	return mat(col, 0.0, 0.4, e)

static func wall(faction: String) -> Material:
	var c: Color
	match faction:
		"west":
			c = Color(0.62, 0.64, 0.67)
		"red":
			c = Color(0.5, 0.43, 0.38)
		_:
			c = Color(0.6, 0.5, 0.36)
	if _fac != "":
		return hard("wall", c)
	return mat(c, 0.1, 0.8)

# ---------------------------------------------------------------- Grundkoerper

static func _mi(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var key = "b%s" % size
	if not _meshes.has(key):
		var bm = BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	return _mi(p, _meshes[key], pos, m, rot)

static func cyl(p: Node3D, rt: float, rb: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
	var key = "c%s_%s_%s_%s" % [rt, rb, h, seg]
	if not _meshes.has(key):
		var cm = CylinderMesh.new()
		cm.top_radius = rt
		cm.bottom_radius = rb
		cm.height = h
		cm.radial_segments = seg
		cm.rings = 1
		_meshes[key] = cm
	return _mi(p, _meshes[key], pos, m, rot)

static func sph(p: Node3D, r: float, pos: Vector3, m: Material, scl := Vector3.ONE, hemi := false) -> MeshInstance3D:
	var key = "s%s_%s" % [r, hemi]
	if not _meshes.has(key):
		var sm = SphereMesh.new()
		sm.radius = r
		sm.height = r * (1.0 if hemi else 2.0)
		sm.is_hemisphere = hemi
		sm.radial_segments = 18
		sm.rings = 9
		_meshes[key] = sm
	var mi = _mi(p, _meshes[key], pos, m, Vector3.ZERO)
	mi.scale = scl
	return mi

static func node(p: Node3D, pos := Vector3.ZERO) -> Node3D:
	var n = Node3D.new()
	n.position = pos
	p.add_child(n)
	return n

static func wheels(p: Node3D, xs: float, zs: Array, r := 0.42, y := 0.42) -> void:
	for z in zs:
		for sx in [-1.0, 1.0]:
			cyl(p, r, r, 0.35, Vector3(sx * xs, y, z), dark(), Vector3(0, 0, PI / 2), 10)

# ---------------------------------------------------------------- Einheiten

# ---------------------------------------------------------------- Eigene Modelle (.glb)
# Suchreihenfolge: models/units/<fraktion>_<modell>.glb, dann models/units/<modell>.glb
# (Gebaeude: models/buildings/<fraktion>_<rolle>.glb bzw. <rolle>.glb).
# Konventionen im Modell: Vorwaerts = +Z (in Blender: -Y), 1 Einheit = 1 m, Ursprung am Boden.
# Optionale Objektnamen: Turret (dreht sich), Muzzle (Muendung), Rotor, TailRotor, Spin.
# Materialien, deren Name "Team" enthaelt, werden in der Spielerfarbe eingefaerbt.

static func load_custom(dir: String, names: Array, col: Color) -> Dictionary:
	for n in names:
		var p = "res://models/%s/%s.glb" % [dir, n]
		if not ResourceLoader.exists(p):
			continue
		var scene = load(p)
		if scene == null:
			continue
		var inst: Node3D = scene.instantiate()
		var root = Node3D.new()
		root.add_child(inst)
		var regular_soldier := dir == "units" and (String(n).ends_with("inf") or String(n).ends_with("inf_at") or String(n).ends_with("worker"))
		_soldier = regular_soldier or (dir == "units" and String(n).ends_with("_hero"))
		_teamcolor(inst, col)
		_soldier = false
		if regular_soldier:
			_individualize(inst)
		var out = {"root": root, "turret": null, "muzzle": Vector3(0, 1.2, 1.0), "rotor": null,
			"tail_rotor": null, "spin": null, "height": 2.0, "smoke": [], "custom": true}
		var t = inst.find_child("Turret", true, false)
		if t != null:
			out["turret"] = t
		var brl = inst.find_child("Barrel", true, false)
		if brl != null:
			out["barrel"] = brl
		var m = inst.find_child("Muzzle", true, false)
		if m != null:
			var ref: Node3D = t if t != null else root
			out["muzzle"] = (_rel(ref, root).affine_inverse() * _rel(m, root)).origin
		for key in [["Rotor", "rotor"], ["TailRotor", "tail_rotor"], ["Spin", "spin"], ["Prop","prop"]]:
			var nd = inst.find_child(key[0], true, false)
			if nd != null:
				out[key[1]] = nd
		var rotors = []
		for nd2 in inst.find_children("Rotor*", "Node3D", true, false):
			rotors.append(nd2)
		out["rotors"] = rotors
		# Räder, die sich beim Fahren drehen (Motorrad, Dünenbuggy): [Knoten, Radius im Modell]
		var wheels: Array = []
		for wn in inst.find_children("Wheel*", "Node3D", true, false):
			var vi := wn as VisualInstance3D
			if vi == null:
				var kids: Array = wn.find_children("*", "VisualInstance3D", true, false)
				if kids.is_empty():
					continue
				vi = kids[0]
			var wb: AABB = vi.get_aabb()
			wheels.append([wn, maxf(wb.size.y, wb.size.z) * 0.5])
		if not wheels.is_empty():
			out["wheels"] = wheels
			var steer := []
			for wheel in wheels:
				if wheel[0].name in [&"Wheel0L",&"Wheel0R",&"WheelFL",&"WheelFR",&"WheelF",&"Wheel0",&"Wheel1"] and wheel[0].position.z>0.0:
					steer.append(wheel[0])
			if not steer.is_empty():
				out["steer"] = steer
		# Animierte Modelle (Soldaten): AnimationPlayer mitliefern, Schleifen setzen
		var aps = inst.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap: AnimationPlayer = aps[0]
			for an in ["Idle", "Walk", "Crouch", "LowWalk"]:
				if ap.has_animation(an):
					ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			out["anim"] = ap
			if ap.has_animation("Idle"):
				ap.play("Idle")
			if m == null:
				out["muzzle"] = Vector3(-0.07, 1.45, 1.15)
		var top = 0.0
		var foot := Vector2.ZERO   # halbe Breite (x) und halbe Länge (z) der Grundfläche, ungeskaliert
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var aabb: AABB = _rel(mi, root) * (mi as MeshInstance3D).get_aabb()
			top = max(top, aabb.end.y)
			foot.x = maxf(foot.x, maxf(absf(aabb.position.x), absf(aabb.end.x)))
			foot.y = maxf(foot.y, maxf(absf(aabb.position.z), absf(aabb.end.z)))
		out["height"] = max(top, 0.5)
		out["foot"] = foot
		return out
	return {}

## Transformation eines Knotens relativ zu einem Vorfahren (funktioniert ausserhalb des Baums).
static func _rel(n: Node3D, ancestor: Node3D) -> Transform3D:
	var tf = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != ancestor:
		if cur is Node3D:
			tf = (cur as Node3D).transform * tf
		cur = cur.get_parent()
	return tf

const SKIN_TONES = [Color(0.93, 0.78, 0.66), Color(0.8, 0.6, 0.46), Color(0.66, 0.46, 0.33), Color(0.46, 0.3, 0.21), Color(0.97, 0.84, 0.72), Color(0.58, 0.4, 0.28)]
const HAIR_TONES = [Color(0.08, 0.06, 0.05), Color(0.28, 0.18, 0.09), Color(0.5, 0.36, 0.17), Color(0.62, 0.62, 0.6), Color(0.04, 0.04, 0.04), Color(0.38, 0.22, 0.1)]

## Jede Figur bekommt Hautton und Haarfarbe: die Materialien Skin, SkinDark und Hair werden je Instanz ersetzt.
static func _individualize(n: Node) -> void:
	var tone: Color = SKIN_TONES[randi() % SKIN_TONES.size()]
	var hair: Color = HAIR_TONES[randi() % HAIR_TONES.size()]
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = mi
		for i in mesh.mesh.get_surface_count():
			var mt = mesh.mesh.surface_get_material(i)
			if mt is BaseMaterial3D:
				var nm = String(mt.resource_name)
				if nm in ["Skin","FieldSkin","SkinDark","Hair"]:
					var dm: BaseMaterial3D = mt.duplicate()
					dm.albedo_color = tone if nm in ["Skin","FieldSkin"] else (tone.darkened(0.35) if nm == "SkinDark" else hair)
					mesh.set_surface_override_material(i, dm)

static func _teamcolor(n: Node, col: Color) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var mi = n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var imported := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if imported != null:
				var finish := _imported_finish(imported, mi.name, col)
				if finish != null:
					mi.set_surface_override_material(i, finish)
	for c in n.get_children():
		_teamcolor(c, col)

static func _imported_finish(material: BaseMaterial3D, mesh_name: StringName, col: Color) -> Material:
	var surface := String(material.resource_name)
	if surface=="FleetPaint" or surface=="FleetWheel":
		if not _painted_materials.has(surface):
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://shaders/weathered.gdshader")
			finish.set_shader_parameter("linear_colors",true)
			finish.set_shader_parameter("wheel",surface=="FleetWheel")
			finish.set_shader_parameter("metal",surface=="FleetPaint")
			ART_SURFACES.apply_shader(finish,"metal")
			_painted_materials[surface] = finish
		return _painted_materials[surface]
	if "team" in surface.to_lower():
		if surface == "TeamMarking":
			return mat(col.lerp(Color(0.29, 0.31, 0.32), 0.17), 0.03, 0.54)
		if _fac != "":
			if not _soldier and material.albedo_texture != null:
				return _painted_finish(material, col)
			return hard("uniform" if _soldier else ("roof" if _bld else "camo"))
		var simple: BaseMaterial3D = material.duplicate()
		simple.albedo_color = col.lerp(Color(0.45, 0.45, 0.42), 0.25)
		return simple
	if _soldier:
		if surface in ["Overall", "Gear", "Pack", "Cloth", "Scarf", "HiViz", "Lace", "Boots", "Gloves", "KarpowBandana"]:
			return _detail_finish(material, "fabric")
		if surface in ["Armor","HardHat","MiraCeramic","KarpowCopper"]:
			return _detail_finish(material, "metal")
		return null
	if _bld:
		return _architecture_finish(material)
	if _fac == "":
		return null
	if surface.begins_with("LightWhite"):
		if not _painted_materials.has(material):
			var light := material.duplicate() as BaseMaterial3D
			light.emission_energy_multiplier = minf(light.emission_energy_multiplier,0.76)
			_painted_materials[material] = light
		return _painted_materials[material]
	if surface.begins_with("Glass"):
		if not _painted_materials.has(material):
			var pane := material.duplicate() as BaseMaterial3D
			pane.metallic = 0.34
			pane.roughness = 0.18
			pane.albedo_color = Color(0.49,0.65,0.78)
			_painted_materials[material] = pane
		return _painted_materials[material]
	if surface.begins_with("FalkeArmor"):
		var treatment := "ceramic" if mesh_name == "FalkeHull" else "turret_ceramic"
		return hard(treatment, material.albedo_color)
	if surface.begins_with("Hull") or surface.begins_with("TruckRust") or surface.begins_with("RustBlue") or surface.begins_with("TruckRedPaint"):
		return _painted_finish(material, Color.WHITE, false)
	if surface.begins_with("Steel") or surface.begins_with("FalkeSteel") or surface.begins_with("Olive") or surface.begins_with("Dark") or surface.begins_with("Transport") or surface.begins_with("DozerYellow"):
		return _detail_finish(material, "metal")
	if surface.begins_with("Wood") or surface.begins_with("Board"):
		return _detail_finish(material, "timber")
	if surface.begins_with("Canvas") or surface.begins_with("ShipCloth"):
		return _detail_finish(material, "fabric")
	return null

static func _detail_finish(source: BaseMaterial3D, kind: String) -> BaseMaterial3D:
	var key := "detail/%d/%s" % [source.get_instance_id(), kind]
	if not _painted_materials.has(key):
		var material: BaseMaterial3D = source.duplicate()
		if kind == "fabric":
			material.metallic = 0.0
			material.roughness = maxf(0.82,material.roughness)
			material.rim_enabled = true
			material.rim = 0.11
			material.rim_tint = 0.86
		ART_SURFACES.apply_standard(material, kind)
		_painted_materials[key] = material
	return _painted_materials[key]

static func _painted_finish(source: BaseMaterial3D, col: Color, livery := true) -> Material:
	# Gebackene Karten bleiben erhalten. Die Detailtextur liegt auf einer eigenen Projektion.
	var key := "%d/%s/%s/%s/%s" % [source.get_instance_id(), _fac, col.to_html(), _bld, livery]
	if not _painted_materials.has(key):
		var painted: BaseMaterial3D = source.duplicate()
		if livery:
			var fallback: Color
			if _bld:
				fallback = {"west": Color(0.38, 0.48, 0.63), "red": Color(0.58, 0.24, 0.20), "shadow": Color(0.59, 0.46, 0.29)}[_fac]
			else:
				fallback = {"west": Color(0.43, 0.52, 0.59), "red": Color(0.38, 0.44, 0.31), "shadow": Color(0.57, 0.47, 0.34)}[_fac]
			painted.albedo_color = source.albedo_color * fallback.lerp(col, 0.13)
		painted.metallic = minf(source.metallic, 0.22)
		painted.roughness = maxf(source.roughness, 0.52)
		if not _bld and ART_SURFACES.active() and source.albedo_texture!=null and source.normal_texture!=null:
			var coating := ShaderMaterial.new()
			coating.shader = preload("res://shaders/vehicle_paint.gdshader")
			coating.set_shader_parameter("paint",source.albedo_texture)
			coating.set_shader_parameter("relief",source.normal_texture)
			coating.set_shader_parameter("finish",source.roughness_texture)
			coating.set_shader_parameter("tint",painted.albedo_color)
			coating.set_shader_parameter("gloss",painted.roughness)
			ART_SURFACES.apply_shader(coating,"metal")
			_painted_materials[key] = coating
		else:
			ART_SURFACES.apply_standard(painted, "metal")
			_painted_materials[key] = painted
	return _painted_materials[key]

static func _architecture_finish(source: BaseMaterial3D) -> BaseMaterial3D:
	var surface := String(source.resource_name)
	var tint := Color.WHITE
	var roughness := 0.56
	var metal_limit := 0.16
	var kind := "metal"
	if surface.begins_with("Panel"):
		tint = Color(0.82, 0.88, 0.91)
	elif surface.begins_with("Concrete") or surface.begins_with("Brick") or surface.begins_with("Rock"):
		tint = Color(0.89, 0.87, 0.83)
		roughness = 0.82
		metal_limit = 0.0
		kind = "concrete"
	elif surface.begins_with("Wood") or surface.begins_with("Canvas") or surface.begins_with("Sandbag"):
		tint = Color(0.87, 0.80, 0.71)
		roughness = 0.88
		metal_limit = 0.0
		kind = "timber" if surface.begins_with("Wood") else "fabric"
	elif surface.begins_with("Tin") or surface.begins_with("Rust"):
		tint = Color(0.89, 0.84, 0.78)
		roughness = 0.64
		metal_limit = 0.34
	elif surface.begins_with("Ground") or surface.begins_with("Asphalt"):
		return _detail_finish(source, "concrete")
	elif ART_SURFACES.active() and (surface.begins_with("Cont") or surface.begins_with("Barrel")):
		tint = Color(0.69, 0.72, 0.68)
		roughness = 0.71
	else:
		return null
	var key := "facade/%d" % source.get_instance_id()
	if not _painted_materials.has(key):
		var finish: BaseMaterial3D = source.duplicate()
		finish.albedo_color = source.albedo_color * tint
		finish.roughness = maxf(source.roughness, roughness)
		finish.metallic = minf(source.metallic, metal_limit)
		ART_SURFACES.apply_standard(finish, kind)
		_painted_materials[key] = finish
	return _painted_materials[key]

const TRACKED := ["tank", "heavy_tank", "aa", "artillery", "dozer", "laser_tank", "flame_tank", "scorpion"]

static func build_unit(model: String, col: Color, faction: String) -> Dictionary:
	set_style(faction, col, false)
	var out = _build_unit(model, col, faction)
	if model in ["technical","technical_aa","rocketlauncher","scud","toxin_truck","bombtruck"]:
		load("res://scripts/bodywork.gd").new().utility(out.root,faction,model)
	elif model=="dozer":
		load("res://scripts/bodywork.gd").new().tractor(out.root)
	if model in ["inf","inf_at","hero"] and out.has("anim") and faction in ["west","red","shadow"]:
		load("res://scripts/uniform_detail.gd").new().fit(out.root, faction, model)
	if model in ["tank", "scorpion", "heavy_tank", "flame_tank", "laser_tank", "truck"]:
		load("res://scripts/bodywork.gd").new().vehicle(out, faction, model)
	if model in ["inf", "inf_at"] and out.has("anim") and faction in ["west", "red", "shadow"]:
		load("res://scripts/infantry_detail.gd").new().setup(out.root, faction, model, col)
	# laufende Ketten für alle Kettenfahrzeuge ohne eigenes Kettenmodell (der Falke hat track_visual)
	if model in TRACKED and not out.has("track_visual") and not OS.get_cmdline_user_args().has("--notrackbelt"):
		var belt = load("res://scripts/track_belt.gd").new()
		if belt.setup(out["root"]):
			out["root"].add_child(belt)
			out["track_belt"] = belt
		else:
			belt.free()
	if VEH.has(model) and not OS.get_cmdline_user_args().has("--nofit"):
		load("res://scripts/faction_detail.gd").vehicle(out, faction, model, col)
	if model in preload("res://scripts/squad_support.gd").TANKS and STYLE.has(faction):
		load("res://scripts/armor_finish.gd").fit(out,faction)
	clear_style()
	return out

static func _build_unit(model: String, col: Color, faction: String) -> Dictionary:
	var custom = load_custom("units", [faction + "_" + model, model], col)
	if not custom.is_empty():
		if custom["root"].find_child("TrackPrototype", true, false) != null:
			var track_visual = load("res://scripts/tracked_visual.gd").new()
			custom["root"].add_child(track_visual)
			track_visual.setup(custom["root"])
			custom["track_visual"] = track_visual
			_add_bore_to_custom(custom["root"])
			custom["chassis"] = custom["root"].find_child("Chassis", true, false)
		if model in ["corvette", "cruiser", "gunboat", "battleship", "skiff", "frigate", "speedboat", "jetski", "submarine", "minisub", "carrier", "landingcraft"]:
			load("res://scripts/ships.gd").dress_custom(custom, model, faction)
		return custom
	var root = Node3D.new()
	var out = {"root": root, "turret": null, "muzzle": Vector3(0, 1.2, 1.0), "rotor": null, "height": 2.0}
	var pc = paint(col)
	match model:
		"inf", "inf_at", "worker", "hero":
			_inf(root, col, faction, model, out)
		"tank", "laser_tank", "flame_tank", "scorpion":
			_tank(root, pc, model, out, faction)
		"heavy_tank":
			_heavy(root, pc, out)
		"aa":
			_aa(root, pc, faction, out)
		"truck":
			_truck(root, pc, out)
		"dozer":
			_dozer(root, pc, out)
		"rocketlauncher":
			_rocketlauncher(root, pc, out)
		"artillery":
			_artillery(root, pc, out)
		"heli":
			_heli(root, pc, faction, out)
		"technical", "technical_aa":
			_technical(root, pc, model == "technical_aa", out)
		"buggy":
			_buggy(root, pc, out)
		"toxin_truck":
			_toxin(root, pc, out)
		"scud":
			_scud(root, pc, out)
		"drone", "builddrone":
			_drone(root, pc, model == "builddrone", out)
		"bombtruck":
			_bombtruck(root, pc, out)
		"jet":
			_jet(root, pc, faction, out)
		"bomber":
			_bomber(root, pc, faction, out)
		"glider", "sprayer":
			_biplane(root, pc, model == "sprayer", out)
		"corvette", "cruiser", "gunboat", "battleship", "skiff", "frigate", "speedboat", "jetski", "submarine", "minisub", "carrier":
			load("res://scripts/ships.gd").build(root, model, faction, pc, out)
		_:
			box(root, Vector3(2, 1, 3), Vector3(0, 0.5, 0), pc)
	if VEH.has(model) and not OS.get_cmdline_user_args().has("--nofit"):
		_fittings(root, faction, model, out)
	return out

static func _inf(r: Node3D, col: Color, faction: String, model: String, out: Dictionary) -> void:
	var s = node(r)
	s.scale = Vector3(1.3, 1.3, 1.3)
	# Uniform im Tarnmuster der Fraktion (feiner skaliert), Teamfarbe als Armbinde/Schulterband
	var uni: Material = hard("uniform") if _fac != "" else mat(Color(0.4, 0.4, 0.32), 0.0, 0.85)
	if model == "worker":
		uni = mat(Color(0.85, 0.45, 0.1), 0.0, 0.8)
	box(s, Vector3(0.16, 0.75, 0.2), Vector3(-0.11, 0.38, 0), uni)
	box(s, Vector3(0.16, 0.75, 0.2), Vector3(0.11, 0.38, 0), uni)
	box(s, Vector3(0.18, 0.14, 0.24), Vector3(-0.11, 0.07, 0.02), dark())
	box(s, Vector3(0.18, 0.14, 0.24), Vector3(0.11, 0.07, 0.02), dark())
	box(s, Vector3(0.48, 0.6, 0.3), Vector3(0, 1.05, 0), uni)
	box(s, Vector3(0.5, 0.12, 0.32), Vector3(0, 1.3, 0), mat(col, 0.1, 0.6))
	box(s, Vector3(0.36, 0.34, 0.14), Vector3(0, 1.05, -0.2), olive())
	sph(s, 0.15, Vector3(0, 1.52, 0), mat(Color(0.75, 0.58, 0.45), 0.0, 0.8))
	if faction == "shadow" and model != "worker":
		sph(s, 0.17, Vector3(0, 1.56, -0.01), mat(Color(0.2, 0.18, 0.16), 0.0, 0.9), Vector3(1, 0.75, 1))
	else:
		sph(s, 0.17, Vector3(0, 1.6, 0), paint(col.darkened(0.2)), Vector3(1, 0.62, 1.05))
	if model == "inf_at":
		cyl(s, 0.08, 0.08, 1.1, Vector3(0.2, 1.42, 0.1), olive(), Vector3(PI / 2, 0, 0), 8)
		out["muzzle"] = Vector3(0.26, 1.85, 0.9)
	elif model == "worker":
		box(s, Vector3(0.3, 0.25, 0.2), Vector3(0.28, 0.75, 0.1), steel())
	else:
		box(s, Vector3(0.06, 0.09, 0.75), Vector3(0.17, 1.1, 0.32), dark())
		out["muzzle"] = Vector3(0.22, 1.43, 0.95)
	out["height"] = 2.2

## Rohre sind hohl: dunkle Seelenbohrung, deren Vorderseite knapp vor der Mündung liegt (Lauf entlang +Z des Knotens).
static func bore(parent: Node3D, radius: float, front_z: float, y := 0.0, x := 0.0) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.5
	c.radial_segments = 14
	c.rings = 1
	m.mesh = c
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.01, 0.01, 0.01)
	bm.roughness = 0.95
	m.material_override = bm
	m.rotation = Vector3(PI / 2, 0, 0)
	m.position = Vector3(x, y, front_z + 0.006 - 0.25)
	m.name = "Bore"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

## Falke (eigenes GLB): Bohrung an das Rohrende setzen.
static func _add_bore_to_custom(root: Node3D) -> void:
	var br: Node3D = root.find_child("Barrel", true, false)
	if br == null:
		return
	var zmax := -INF
	var w := 0.0
	for mi in br.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		zmax = max(zmax, a.end.z + (mi as Node3D).position.z)
		w = max(w, a.size.x)
	if zmax > -INF:
		bore(br, w * 0.24, zmax)

static func _tank(r: Node3D, pc: Material, model: String, out: Dictionary, faction: String) -> void:
	var small = model == "scorpion"
	var k = 0.82 if small else 1.0
	for sx in [-1.0, 1.0]:
		var tr = box(r, Vector3(0.7 * k, 0.8, 4.3 * k), Vector3(sx * 1.15 * k, 0.45, 0), dark())
		if tr != null:
			tr.set_meta("track", true)
		box(r, Vector3(0.74 * k, 0.12, 4.0 * k), Vector3(sx * 1.15 * k, 0.88, 0), pc)
	var profile = load("res://scripts/bodywork.gd")
	# Die durchgehende Wanne entsteht in Bodywork zusammen mit den Seitenteilen.
	box(r, Vector3(1.6 * k, 0.3, 0.6), Vector3(0, 1.2, -1.85 * k), dark())
	var t = node(r, Vector3(0, 1.28, -0.1))
	profile.new().shell(t, Vector3(1.74 * k, 0.55, 1.97 * k), Vector3(0, 0.27, 0), pc, 0.32, 0.79)
	box(t, Vector3(1.2 * k, 0.35, 0.5), Vector3(0, 0.25, 1.1 * k), pc, Vector3(-0.5, 0, 0))
	cyl(t, 0.22, 0.25, 0.25, Vector3(0.35, 0.65, -0.3), pc)
	var br = node(t, Vector3.ZERO)
	match model:
		"laser_tank":
			cyl(br, 0.16, 0.2, 2.2, Vector3(0, 0.3, 1.9), steel(), Vector3(PI / 2, 0, 0))
			cyl(t, 0.22, 0.22, 0.5, Vector3(0, 0.3, 0.9), glow(Color(0.2, 0.9, 1.0), 4.0), Vector3(PI / 2, 0, 0))
			sph(br, 0.18, Vector3(0, 0.3, 3.0), glow(Color(0.4, 1.0, 1.0), 6.0))
			out["muzzle"] = Vector3(0, 0.3, 3.1)
		"flame_tank":
			cyl(br, 0.14, 0.2, 1.2, Vector3(0, 0.3, 1.4), steel(), Vector3(PI / 2, 0, 0))
			bore(br, 0.08, 2.0, 0.3)
			for sx in [-0.5, 0.5]:
				cyl(r, 0.32, 0.32, 1.4, Vector3(sx, 1.45, -1.4), mat(Color(0.5, 0.18, 0.1), 0.4, 0.5), Vector3(PI / 2, 0, 0))
			out["muzzle"] = Vector3(0, 0.3, 2.1)
		_:
			cyl(br, 0.09, 0.11, 2.6 * k, Vector3(0, 0.3, 1.9 * k), steel(), Vector3(PI / 2, 0, 0), 10)
			cyl(br, 0.14, 0.14, 0.35, Vector3(0, 0.3, 3.1 * k), dark(), Vector3(PI / 2, 0, 0), 10)
			bore(br, 0.06, 3.1 * k + 0.175, 0.3)
			out["muzzle"] = Vector3(0, 0.3, 3.3 * k)
	if small:
		profile.new().shell(t,Vector3(0.4,0.35,0.9),Vector3(0.81,0.32,-0.2),olive(),0.085,0.9)
	load("res://scripts/armor_joints.gd").new().cupola(t,faction,model)
	out["barrel"] = br
	out["turret"] = t
	out["height"] = 2.2

static func _heavy(r: Node3D, pc: Material, out: Dictionary) -> void:
	for sx in [-1.0, 1.0]:
		box(r, Vector3(0.9, 1.0, 4.8), Vector3(sx * 1.5, 0.55, 0), dark())
		box(r, Vector3(1.0, 0.16, 4.6), Vector3(sx * 1.5, 1.08, 0), pc)
	box(r, Vector3(2.6, 0.85, 4.4), Vector3(0, 1.15, -0.1), pc)
	box(r, Vector3(2.6, 0.5, 1.0), Vector3(0, 1.05, 2.3), pc, Vector3(-0.45, 0, 0))
	box(r, Vector3(0.8, 0.8, 0.8), Vector3(1.4, 1.9, -1.8), dark())
	var t = node(r, Vector3(0, 1.58, -0.3))
	box(t, Vector3(2.1, 0.75, 2.4), Vector3(0, 0.37, 0), pc)
	box(t, Vector3(1.8, 0.4, 0.7), Vector3(0, 0.3, 1.4), pc, Vector3(-0.5, 0, 0))
	var br = node(t, Vector3.ZERO)
	for sx in [-0.35, 0.35]:
		cyl(br, 0.11, 0.13, 3.0, Vector3(sx, 0.4, 2.3), steel(), Vector3(PI / 2, 0, 0), 10)
	box(t, Vector3(0.6, 0.4, 0.6), Vector3(-0.6, 0.95, -0.4), dark())
	out["barrel"] = br
	out["turret"] = t
	out["muzzle"] = Vector3(0, 0.4, 3.8)
	out["height"] = 2.8

static func _aa(r: Node3D, pc: Material, faction: String, out: Dictionary) -> void:
	if faction == "red":
		for sx in [-1.0, 1.0]:
			box(r, Vector3(0.7, 0.8, 4.0), Vector3(sx * 1.1, 0.45, 0), dark())
	else:
		wheels(r, 1.05, [-1.3, 0.0, 1.3])
	box(r, Vector3(2.0, 0.8, 3.7), Vector3(0, 1.0, 0), pc)
	box(r, Vector3(1.8, 0.5, 0.8), Vector3(0, 1.1, 1.9), pc, Vector3(-0.4, 0, 0))
	var t = node(r, Vector3(0, 1.45, -0.3))
	cyl(t, 0.7, 0.8, 0.4, Vector3(0, 0.2, 0), pc)
	box(t, Vector3(1.2, 0.6, 1.0), Vector3(0, 0.6, 0), pc)
	var br = node(t, Vector3.ZERO)
	for sx in [-0.45, 0.45]:
		for sy in [0.45, 0.75]:
			cyl(br, 0.06, 0.06, 1.8, Vector3(sx, sy, 1.1), steel(), Vector3(PI / 2 - 0.35, 0, 0), 8)
	box(t, Vector3(0.5, 0.35, 0.4), Vector3(0, 1.05, -0.2), dark())
	out["barrel"] = br
	out["turret"] = t
	out["muzzle"] = Vector3(0, 0.9, 1.9)

static func _truck(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.0, [-1.4, -0.4, 1.5])
	box(r, Vector3(1.9, 0.4, 4.4), Vector3(0, 0.75, 0), dark())
	box(r, Vector3(2.0, 1.3, 1.3), Vector3(0, 1.55, 1.5), pc)
	box(r, Vector3(1.8, 0.5, 0.05), Vector3(0, 1.85, 2.16), glass())
	box(r, Vector3(2.0, 0.9, 2.6), Vector3(0, 1.4, -0.75), olive())
	for i in 3:
		box(r, Vector3(0.7, 0.6, 0.7), Vector3(-0.45 + (i % 2) * 0.9, 2.15, -0.3 - i * 0.7), mat(Color(0.5, 0.38, 0.2), 0.0, 0.9))
	out["height"] = 2.6

static func _dozer(r: Node3D, pc: Material, out: Dictionary) -> void:
	for sx in [-1.0, 1.0]:
		box(r, Vector3(0.6, 0.7, 3.4), Vector3(sx * 1.0, 0.4, 0), dark())
	box(r, Vector3(1.6, 0.8, 3.0), Vector3(0, 1.0, -0.2), mat(Color(0.95, 0.72, 0.1), 0.4, 0.5))
	box(r, Vector3(1.3, 1.1, 1.2), Vector3(0, 1.9, -0.6), pc)
	box(r, Vector3(1.2, 0.5, 0.05), Vector3(0, 2.1, 0.02), glass())
	box(r, Vector3(2.8, 0.9, 0.25), Vector3(0, 0.6, 2.0), steel(), Vector3(-0.2, 0, 0))
	for sx in [-0.8, 0.8]:
		box(r, Vector3(0.15, 0.15, 1.2), Vector3(sx, 0.8, 1.3), steel())
	sph(r, 0.12, Vector3(0.5, 2.55, -0.6), glow(Color(1, 0.6, 0.1), 5.0))
	out["height"] = 2.6

static func _rocketlauncher(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.05, [-1.5, -0.4, 1.4])
	box(r, Vector3(2.0, 0.5, 4.6), Vector3(0, 0.85, 0), dark())
	box(r, Vector3(2.0, 1.2, 1.2), Vector3(0, 1.6, 1.7), pc)
	box(r, Vector3(1.8, 0.45, 0.05), Vector3(0, 1.85, 2.31), glass())
	var t = node(r, Vector3(0, 1.4, -0.9))
	var pod = node(t, Vector3(0, 0.4, 0))
	pod.rotation.x = -0.45
	box(pod, Vector3(1.7, 0.9, 2.4), Vector3(0, 0, 0), pc)
	for ix in 4:
		for iy in 2:
			cyl(pod, 0.15, 0.15, 0.1, Vector3(-0.6 + ix * 0.4, -0.2 + iy * 0.4, 1.21), dark(), Vector3(PI / 2, 0, 0), 8)
	out["turret"] = t
	out["muzzle"] = Vector3(0, 1.2, 1.2)
	out["height"] = 2.8

static func _artillery(r: Node3D, pc: Material, out: Dictionary) -> void:
	for sx in [-1.0, 1.0]:
		box(r, Vector3(0.7, 0.8, 4.4), Vector3(sx * 1.15, 0.45, 0), dark())
	box(r, Vector3(2.0, 0.8, 4.2), Vector3(0, 1.0, 0), pc)
	var t = node(r, Vector3(0, 1.4, -0.5))
	box(t, Vector3(1.9, 1.0, 2.4), Vector3(0, 0.5, 0), pc)
	var b = node(t, Vector3(0, 0.6, 1.0))
	b.rotation.x = -0.4
	var br = node(b, Vector3.ZERO)
	cyl(br, 0.14, 0.18, 4.4, Vector3(0, 0, 2.2), steel(), Vector3(PI / 2, 0, 0), 10)
	cyl(br, 0.22, 0.22, 0.5, Vector3(0, 0, 4.3), dark(), Vector3(PI / 2, 0, 0), 10)
	out["barrel"] = br
	out["turret"] = t
	out["muzzle"] = Vector3(0, 2.4, 5.0)
	out["height"] = 2.8

static func _heli(r: Node3D, pc: Material, faction: String, out: Dictionary) -> void:
	var b = node(r)
	sph(b, 1.0, Vector3(0, 0, 0.2), pc, Vector3(0.85, 0.8, 2.1))
	sph(b, 0.6, Vector3(0, 0.2, 1.6), glass(), Vector3(0.9, 0.8, 1.2))
	cyl(b, 0.12, 0.28, 3.6, Vector3(0, 0.25, -2.8), pc, Vector3(PI / 2, 0, 0), 10)
	box(b, Vector3(0.1, 1.1, 0.7), Vector3(0, 0.75, -4.5), pc)
	box(b, Vector3(1.4, 0.08, 0.5), Vector3(0, 0.3, -4.3), pc)
	box(b, Vector3(3.0, 0.12, 0.7), Vector3(0, -0.1, 0.0), pc)
	for sx in [-1.35, 1.35]:
		cyl(b, 0.18, 0.18, 1.1, Vector3(sx, -0.3, 0.1), olive(), Vector3(PI / 2, 0, 0), 8)
	for sx in [-0.7, 0.7]:
		box(b, Vector3(0.08, 0.08, 2.4), Vector3(sx, -1.0, 0.1), dark())
	cyl(b, 0.12, 0.12, 0.6, Vector3(0, 0.95, 0), dark())
	var rot = node(b, Vector3(0, 1.25, 0))
	box(rot, Vector3(0.3, 0.05, 8.0), Vector3.ZERO, dark())
	box(rot, Vector3(8.0, 0.05, 0.3), Vector3.ZERO, dark())
	var tr = node(b, Vector3(0.15, 0.75, -4.5))
	box(tr, Vector3(0.03, 1.4, 0.15), Vector3.ZERO, dark())
	out["rotor"] = rot
	out["tail_rotor"] = tr
	out["muzzle"] = Vector3(1.35, -0.3, 0.8)
	if faction == "red":
		cyl(b, 0.08, 0.08, 0.9, Vector3(0, -0.6, 1.8), steel(), Vector3(PI / 2, 0, 0), 8)
		out["muzzle"] = Vector3(0, -0.6, 2.4)
	out["height"] = 2.0

static func _technical(r: Node3D, pc: Material, aa: bool, out: Dictionary) -> void:
	wheels(r, 0.95, [-1.2, 1.3], 0.4, 0.4)
	box(r, Vector3(1.8, 0.5, 4.0), Vector3(0, 0.8, 0), pc)
	box(r, Vector3(1.7, 0.75, 1.3), Vector3(0, 1.4, 0.6), pc)
	box(r, Vector3(1.6, 0.5, 0.05), Vector3(0, 1.5, 1.26), glass())
	box(r, Vector3(1.8, 0.35, 0.1), Vector3(0, 1.2, -1.95), pc)
	var t = node(r, Vector3(0, 1.2, -1.0))
	cyl(t, 0.08, 0.1, 0.8, Vector3(0, 0.4, 0), dark(), Vector3.ZERO, 8)
	if aa:
		for sx in [-0.2, 0.2]:
			cyl(t, 0.06, 0.06, 1.6, Vector3(sx, 0.95, 0.6), steel(), Vector3(PI / 2 - 0.5, 0, 0), 8)
		out["muzzle"] = Vector3(0, 1.4, 1.3)
	else:
		box(t, Vector3(0.25, 0.25, 0.6), Vector3(0, 0.85, 0.1), dark())
		cyl(t, 0.05, 0.05, 1.0, Vector3(0, 0.85, 0.8), steel(), Vector3(PI / 2, 0, 0), 8)
		box(t, Vector3(0.7, 0.4, 0.06), Vector3(0, 0.95, 0.35), steel())
		out["muzzle"] = Vector3(0, 0.85, 1.3)
	out["turret"] = t

static func _buggy(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.0, [-1.2, 1.2], 0.55, 0.55)
	box(r, Vector3(1.4, 0.35, 3.2), Vector3(0, 0.75, 0), pc)
	for sx in [-0.6, 0.6]:
		box(r, Vector3(0.08, 0.9, 0.08), Vector3(sx, 1.35, 0.3), dark())
		box(r, Vector3(0.08, 0.08, 1.6), Vector3(sx, 1.8, -0.3), dark())
	box(r, Vector3(1.3, 0.08, 0.08), Vector3(0, 1.8, 0.4), dark())
	var t = node(r, Vector3(0, 1.0, -1.0))
	var pod = node(t, Vector3(0, 0.4, 0))
	pod.rotation.x = -0.3
	box(pod, Vector3(1.1, 0.5, 1.1), Vector3.ZERO, olive())
	for ix in 3:
		cyl(pod, 0.12, 0.12, 0.08, Vector3(-0.35 + ix * 0.35, 0, 0.56), dark(), Vector3(PI / 2, 0, 0), 8)
	out["turret"] = t
	out["muzzle"] = Vector3(0, 0.6, 0.8)

static func _toxin(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.0, [-1.4, -0.4, 1.5])
	box(r, Vector3(1.9, 0.4, 4.4), Vector3(0, 0.75, 0), dark())
	box(r, Vector3(1.9, 1.2, 1.2), Vector3(0, 1.5, 1.55), pc)
	box(r, Vector3(1.7, 0.45, 0.05), Vector3(0, 1.75, 2.16), glass())
	cyl(r, 0.8, 0.8, 2.6, Vector3(0, 1.75, -0.75), mat(Color(0.3, 0.75, 0.15), 0.4, 0.4), Vector3(PI / 2, 0, 0))
	cyl(r, 0.82, 0.82, 0.2, Vector3(0, 1.75, -0.2), glow(Color(0.5, 1.0, 0.2), 2.5), Vector3(PI / 2, 0, 0))
	var t = node(r, Vector3(0, 2.2, 0.6))
	cyl(t, 0.08, 0.12, 1.0, Vector3(0, 0.2, 0.5), steel(), Vector3(PI / 2, 0, 0), 8)
	out["turret"] = t
	out["muzzle"] = Vector3(0, 0.2, 1.1)

static func _scud(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.1, [-2.0, -0.9, 0.9, 2.0])
	box(r, Vector3(2.1, 0.5, 6.0), Vector3(0, 0.9, 0), dark())
	box(r, Vector3(2.1, 1.3, 1.4), Vector3(0, 1.75, 2.4), pc)
	box(r, Vector3(1.9, 0.45, 0.05), Vector3(0, 2.0, 3.11), glass())
	var t = node(r, Vector3(0, 1.3, -0.4))
	var rail = node(t, Vector3(0, 0.3, -1.6))
	rail.rotation.x = -0.25
	box(rail, Vector3(0.6, 0.2, 4.2), Vector3(0, 0, 1.6), steel())
	cyl(rail, 0.38, 0.38, 3.8, Vector3(0, 0.45, 1.6), mat(Color(0.7, 0.72, 0.68), 0.5, 0.4), Vector3(PI / 2, 0, 0))
	cyl(rail, 0.0, 0.38, 0.9, Vector3(0, 0.45, 3.95), glow(Color(0.4, 1.0, 0.2), 2.0), Vector3(PI / 2, 0, 0))
	out["turret"] = t
	out["muzzle"] = Vector3(0, 1.6, 2.6)
	out["height"] = 2.8

## Quadrocopter; als Baudrohne größer mit Greifarm und Warnleuchten.
static func _drone(r: Node3D, pc: Material, builder: bool, out: Dictionary) -> void:
	var b = node(r)
	var k = 1.5 if builder else 1.0
	b.scale = Vector3(k, k, k)
	box(b, Vector3(1.0, 0.35, 1.4), Vector3.ZERO, pc)
	box(b, Vector3(0.8, 0.12, 1.2), Vector3(0, 0.22, 0), dark())
	sph(b, 0.18, Vector3(0, -0.12, 0.65), glass())
	var rot = node(b)
	for i in 4:
		var a = PI / 4 + i * PI / 2
		var arm = Vector3(cos(a), 0, sin(a)) * 1.0
		box(b, Vector3(0.12, 0.08, 1.0), arm * 0.5, dark(), Vector3(0, -a + PI / 2, 0))
		cyl(b, 0.12, 0.12, 0.2, arm + Vector3(0, 0.08, 0), steel(), Vector3.ZERO, 8)
		var prop = cyl(rot, 0.48, 0.48, 0.02, arm + Vector3(0, 0.2, 0), mat(Color(0.2, 0.2, 0.22), 0.2, 0.5), Vector3.ZERO, 16)
		prop.transparency = 0.6
	sph(b, 0.07, Vector3(0.5, 0, -0.7), glow(Color(1, 0.15, 0.1), 6.0))
	sph(b, 0.07, Vector3(-0.5, 0, -0.7), glow(Color(0.2, 1.0, 0.3), 6.0))
	if builder:
		box(b, Vector3(0.1, 0.9, 0.1), Vector3(0, -0.6, 0.3), steel())
		box(b, Vector3(0.5, 0.08, 0.35), Vector3(0, -1.05, 0.3), mat(Color(0.95, 0.72, 0.1), 0.4, 0.5))
		sph(b, 0.1, Vector3(0, 0.32, -0.3), glow(Color(1, 0.6, 0.1), 6.0))
	else:
		cyl(b, 0.14, 0.14, 0.25, Vector3(0, -0.28, 0.5), dark(), Vector3.ZERO, 10)
		sph(b, 0.09, Vector3(0, -0.42, 0.5), glow(Color(0.4, 0.9, 1.0), 4.0))
	out["height"] = 1.0

static func _bombtruck(r: Node3D, pc: Material, out: Dictionary) -> void:
	wheels(r, 1.0, [-1.4, -0.4, 1.5])
	box(r, Vector3(1.9, 0.4, 4.4), Vector3(0, 0.75, 0), dark())
	box(r, Vector3(1.9, 1.2, 1.2), Vector3(0, 1.5, 1.55), pc)
	box(r, Vector3(1.7, 0.45, 0.05), Vector3(0, 1.75, 2.16), glass())
	var barrel_m = mat(Color(0.55, 0.12, 0.08), 0.5, 0.55)
	for ix in 2:
		for iz in 3:
			cyl(r, 0.38, 0.38, 1.0, Vector3(-0.45 + ix * 0.9, 1.45, -1.6 + iz * 0.8), barrel_m, Vector3.ZERO, 12)
			cyl(r, 0.39, 0.39, 0.06, Vector3(-0.45 + ix * 0.9, 1.6, -1.6 + iz * 0.8), mat(Color(0.95, 0.8, 0.1), 0.3, 0.5), Vector3.ZERO, 12)
	box(r, Vector3(1.6, 0.05, 2.4), Vector3(0, 1.98, -0.8), mat(Color(0.3, 0.27, 0.18), 0.0, 0.95))
	sph(r, 0.12, Vector3(0, 2.2, 1.6), glow(Color(1, 0.1, 0.05), 8.0))
	out["height"] = 2.4

## Düsenjäger: Westbund spitz und schlank (Tarnkappenform), Rote Allianz mit Doppelleitwerk.
static func _jet(r: Node3D, pc: Material, faction: String, out: Dictionary) -> void:
	var b = node(r)
	var west = faction == "west"
	sph(b, 1.0, Vector3(0, 0, 0), pc, Vector3(0.55, 0.5, 3.0))
	cyl(b, 0.02, 0.5, 2.0, Vector3(0, 0, 3.4), pc, Vector3(PI / 2, 0, 0), 12)
	sph(b, 0.4, Vector3(0, 0.38, 1.1), glass(), Vector3(0.7, 0.65, 2.1))
	var sweep = 0.5 if west else 0.35
	for sx in [-1.0, 1.0]:
		box(b, Vector3(2.9, 0.08, 1.7 if west else 1.3), Vector3(sx * 1.75, -0.06, -0.4), pc, Vector3(0, -sx * sweep, sx * 0.04))
		box(b, Vector3(0.06, 0.06, 1.1), Vector3(sx * 2.2, -0.12, -0.2), steel())
		cyl(b, 0.07, 0.07, 1.3, Vector3(sx * 1.7, -0.3, 0.1), steel(), Vector3(PI / 2, 0, 0), 8)
		cyl(b, 0.0, 0.07, 0.3, Vector3(sx * 1.7, -0.3, 0.85), dark(), Vector3(PI / 2, 0, 0), 8)
		if west:
			box(b, Vector3(0.07, 0.8, 1.0), Vector3(sx * 0.4, 0.5, -2.3), pc, Vector3(0, 0, sx * 0.55))
			box(b, Vector3(1.3, 0.06, 0.8), Vector3(sx * 0.9, 0.0, -2.6), pc, Vector3(0, -sx * 0.4, 0))
		else:
			box(b, Vector3(0.07, 1.0, 1.2), Vector3(sx * 0.55, 0.6, -2.3), pc)
			box(b, Vector3(1.4, 0.06, 0.8), Vector3(sx * 0.9, 0.0, -2.6), pc, Vector3(0, -sx * 0.25, 0))
		sph(b, 0.26, Vector3(sx * 0.3, -0.05, -3.1), glow(Color(0.5, 0.8, 1.0) if west else Color(1.0, 0.55, 0.15), 7.0), Vector3(1, 1, 1.4))
		cyl(b, 0.3, 0.3, 1.2, Vector3(sx * 0.3, -0.05, -2.4), dark(), Vector3(PI / 2, 0, 0), 12)
	box(b, Vector3(0.6, 0.07, 0.3), Vector3(0, 0.05, 1.7), dark())
	out["muzzle"] = Vector3(0, -0.3, 2.4)
	out["height"] = 1.0

## Bomber: Westbund als Nurflügler, Rote Allianz viermotorig mit Doppelleitwerk.
static func _bomber(r: Node3D, pc: Material, faction: String, out: Dictionary) -> void:
	var b = node(r)
	var west = faction == "west"
	if west:
		sph(b, 1.0, Vector3(0, 0, 0.3), pc, Vector3(1.0, 0.45, 2.6))
		for sx in [-1.0, 1.0]:
			box(b, Vector3(4.6, 0.14, 2.9), Vector3(sx * 2.7, -0.05, -0.7), pc, Vector3(0, -sx * 0.5, sx * 0.03))
			sph(b, 0.3, Vector3(sx * 1.1, 0.0, -1.7), glow(Color(0.5, 0.8, 1.0), 6.0), Vector3(1, 1, 1.5))
		sph(b, 0.45, Vector3(0, 0.3, 1.4), glass(), Vector3(0.9, 0.6, 1.5))
		box(b, Vector3(1.3, 0.06, 2.0), Vector3(0, -0.45, -0.2), dark())
	else:
		sph(b, 1.0, Vector3(0, 0, 0), pc, Vector3(0.95, 0.9, 4.4))
		cyl(b, 0.03, 0.8, 2.0, Vector3(0, 0, 4.5), pc, Vector3(PI / 2, 0, 0), 14)
		sph(b, 0.5, Vector3(0, 0.55, 2.4), glass(), Vector3(0.9, 0.7, 1.6))
		for sx in [-1.0, 1.0]:
			box(b, Vector3(4.2, 0.16, 2.0), Vector3(sx * 2.8, -0.1, -0.3), pc, Vector3(0, -sx * 0.12, sx * 0.04))
			for ex in [1.6, 3.4]:
				cyl(b, 0.34, 0.34, 1.6, Vector3(sx * ex, -0.2, 0.3), dark(), Vector3(PI / 2, 0, 0), 14)
				cyl(b, 0.45, 0.45, 0.04, Vector3(sx * ex, -0.2, 1.15), steel(), Vector3(PI / 2, 0, 0), 14)
				sph(b, 0.16, Vector3(sx * ex, -0.2, -0.55), glow(Color(1.0, 0.5, 0.15), 5.0))
			box(b, Vector3(0.09, 1.6, 1.4), Vector3(sx * 1.0, 1.0, -4.2), pc)
			box(b, Vector3(2.4, 0.08, 1.0), Vector3(sx * 1.2, 0.15, -4.3), pc)
		box(b, Vector3(1.0, 0.07, 3.0), Vector3(0, -0.8, 0.0), dark())
	out["muzzle"] = Vector3(0, -0.8, 0.0)
	out["height"] = 1.2

## Doppeldecker (Schattenfront): Gleiter mit MG, Sprüher mit Tank und Sprühbalken.
static func _biplane(r: Node3D, pc: Material, sprayer: bool, out: Dictionary) -> void:
	var b = node(r)
	var wood = mat(Color(0.4, 0.28, 0.16), 0.0, 0.9)
	var canvas = mat(Color(0.55, 0.5, 0.35), 0.0, 0.95)
	box(b, Vector3(0.55, 0.55, 2.8), Vector3(0, 0.3, 0), pc, Vector3.ZERO)
	box(b, Vector3(0.4, 0.4, 0.9), Vector3(0, 0.3, 1.6), dark())
	box(b, Vector3(0.12, 0.8, 0.9), Vector3(0, 0.75, -1.7), pc)
	box(b, Vector3(1.6, 0.05, 0.6), Vector3(0, 0.45, -1.7), canvas)
	for y in [0.0, 0.95]:
		box(b, Vector3(4.2, 0.07, 1.0), Vector3(0, y + 0.1, 0.2), canvas if y == 0.0 else pc)
	for sx in [-1.5, 1.5]:
		box(b, Vector3(0.05, 0.95, 0.05), Vector3(sx, 0.55, 0.1), wood)
		box(b, Vector3(0.05, 0.95, 0.05), Vector3(sx, 0.55, 0.45), wood)
	var prop = node(b, Vector3(0, 0.3, 2.1))
	box(prop, Vector3(1.5, 0.08, 0.06), Vector3.ZERO, wood)
	sph(b, 0.12, Vector3(0, 0.3, 2.1), steel())
	box(b, Vector3(0.3, 0.3, 0.5), Vector3(0, 0.75, 0.6), dark())
	for sx in [-0.35, 0.35]:
		cyl(b, 0.14, 0.14, 0.12, Vector3(sx, -0.1, 0.0), dark(), Vector3(0, 0, PI / 2), 8)
	if sprayer:
		cyl(b, 0.45, 0.45, 1.4, Vector3(0, -0.45, 0.2), mat(Color(0.35, 0.7, 0.2), 0.3, 0.5), Vector3(PI / 2, 0, 0), 14)
		box(b, Vector3(4.0, 0.06, 0.06), Vector3(0, -0.85, -0.2), steel())
		for k in 7:
			cyl(b, 0.03, 0.03, 0.2, Vector3(-1.8 + k * 0.6, -1.0, -0.2), steel(), Vector3.ZERO, 6)
		out["muzzle"] = Vector3(0, -1.0, -0.2)
	else:
		box(b, Vector3(0.08, 0.08, 1.0), Vector3(0.0, 0.7, 1.0), dark())
		out["muzzle"] = Vector3(0.0, 0.7, 1.7)
	out["prop"] = prop
	out["height"] = 1.4
# ---------------------------------------------------------------- Flugzeug für Fähigkeiten

static func build_plane(col: Color) -> Node3D:
	var r = Node3D.new()
	var pc = paint(col)
	sph(r, 1.0, Vector3.ZERO, pc, Vector3(0.8, 0.7, 4.0))
	box(r, Vector3(9.0, 0.15, 1.8), Vector3(0, 0, -0.5), pc)
	box(r, Vector3(3.2, 0.12, 0.9), Vector3(0, 0.1, -3.4), pc)
	box(r, Vector3(0.12, 1.4, 1.0), Vector3(0, 0.8, -3.4), pc)
	sph(r, 0.5, Vector3(0, 0.35, 1.8), glass(), Vector3(0.8, 0.7, 1.6))
	for sx in [-0.5, 0.5]:
		sph(r, 0.25, Vector3(sx, -0.1, -3.9), glow(Color(1.0, 0.6, 0.2), 6.0))
	return r

# ---------------------------------------------------------------- Gebäude

static func build_building(d: Dictionary, col: Color) -> Dictionary:
	set_style(d["faction"], col, true)
	var out = _build_building(d, col)
	load("res://scripts/bodywork.gd").new().building(out.root, d)
	_service_area(out, d, col)
	clear_style()
	return out

static func _service_area(out: Dictionary, d: Dictionary, col: Color) -> void:
	# Ein kleiner, fraktionsübergreifender Funktionsbereich am Rand des Fundaments.
	var root: Node3D = out["root"]
	var half := float(d["size"])
	var dock: bool = d["role"] == "dock"
	var side := -1.0 if dock else 1.0
	var z := side * (half - 0.12)
	var border := mat(col.lerp(Color(0.24, 0.24, 0.22), 0.26), 0.05, 0.68)
	var approach := mat(Color(0.24, 0.25, 0.24), 0.0, 0.92)
	var stripe := mat(Color(0.73, 0.66, 0.44), 0.0, 0.78)
	var metal := mat(Color(0.11, 0.12, 0.13), 0.35, 0.65)
	var role: String = d["role"]
	var lane := minf(half * 0.83, 2.4)
	_bt.clear()
	if role in ["factory", "supply", "dock", "airfield"]:
		_bb(Vector3(lane * 2.0, 0.06, 0.74), Vector3(0, 0.085, z), approach)
		for x in [-lane, lane]:
			for stripe_index in 3:
				_bb(Vector3(0.09, 0.025, 0.43), Vector3(x, 0.13, z + (stripe_index - 1) * 0.21), stripe, Vector3(0, side * 0.48, 0))
		if role == "factory" or role == "supply":
			for x in [-lane * 0.78, lane * 0.78]:
				_bb(Vector3(0.09, 0.13, 0.75), Vector3(x, 0.15, z), metal)
		elif role == "airfield":
			for x in [-lane * 0.63, 0.0, lane * 0.63]:
				_bb(Vector3(0.17, 0.055, 0.17), Vector3(x, 0.144, z), mat(Color(0.67, 0.74, 0.8), 0.0, 0.42, 0.32))
	elif role in ["hq", "tech", "barracks"]:
		for stripe_index in 4:
			_bb(Vector3(0.18, 0.045, 0.53), Vector3((stripe_index - 1.5) * 0.32, 0.135, z), stripe)
	else:
		for x in [-lane * 0.67, lane * 0.67]:
			_bb(Vector3(0.36, 0.27, 0.42), Vector3(x, 0.19, z), metal)
			_bb(Vector3(0.33, 0.055, 0.054), Vector3(x, 0.34, z + side * 0.12), stripe)
	var signal_x := minf(half - 0.40, lane + 0.51)
	var signal_z := side * (half + 0.22)
	_bb(Vector3(0.39, 0.11, 0.42), Vector3(signal_x, 0.065, signal_z), approach)
	_bb(Vector3(0.25, 0.81, 0.24), Vector3(signal_x, 0.45, signal_z), metal)
	_bb(Vector3(0.27, 0.16, 0.26), Vector3(signal_x, 0.70, signal_z), border)
	_flush(root)
	var idle := mat(Color(0.32, 0.52, 0.42), 0.0, 0.36, 0.45)
	var active := mat(Color(0.30, 0.80, 0.55), 0.0, 0.33, 1.7)
	var reserve := mat(Color(0.96, 0.57, 0.19), 0.0, 0.37, 0.8)
	var lamp := box(root, Vector3(0.18, 0.102, 0.18), Vector3(signal_x, 0.91, signal_z), idle)
	out["service_signal"] = {"lamp": lamp, "materials": [idle, active, reserve]}
	var work_motion = load("res://scripts/building_motion.gd").new()
	work_motion.setup(d, col, side)
	root.add_child(work_motion)
	out["work_motion"] = work_motion
	if role == "factory":
		var arm := Node3D.new()
		arm.position = Vector3(signal_x - 0.1, 0.70, signal_z)
		root.add_child(arm)
		box(arm, Vector3(1.53, 0.081, 0.107), Vector3(-0.77, 0, 0), metal)
		for stripe_index in 4:
			box(arm, Vector3(0.14, 0.083, 0.111), Vector3(-0.17 - stripe_index * 0.36, 0, 0), stripe)
		out["service_signal"]["arm"] = arm

static func _build_building(d: Dictionary, col: Color) -> Dictionary:
	var custom = load_custom("buildings", [String(d["faction"]) + "_" + String(d["role"])], col)
	if not custom.is_empty():
		# Eigenes Modell: Fraktions-Ausstattung und Leben ergänzen
		var cw = float(d["size"]) * 2.0 - 0.6
		_dress(custom["root"], cw, d["faction"], d["role"], custom)
		var ce = cw * 0.5 + 0.6
		load("res://scripts/arch_detail.gd").walker(custom["root"], d["faction"],
			[Vector3(-ce, 0, ce), Vector3(ce, 0, ce), Vector3(ce, 0, -ce), Vector3(-ce, 0, -ce)], custom, 1.1)
		if d["role"] == "dock":
			_life(custom["root"], cw, d["faction"], "dock", custom)
			if d["faction"] == "red":
				custom["smoke"] = [Vector3(cw * 0.36, 5.3, -cw * 0.38)]
			elif d["faction"] == "shadow":
				custom["smoke"] = [Vector3(cw * 0.3, 3.5, -cw * 0.4)]
		if d["faction"] == "shadow" and d["role"] == "hq":
			load("res://scripts/fx.gd").flame(custom["root"], Vector3(-2.3, 0.15, 3.1), 1.0)
		if d["faction"] == "shadow" and d["role"] == "barracks":
			load("res://scripts/fx.gd").flame(custom["root"], Vector3(0.0, 0.12, 1.4), 0.9)
		return custom
	var root = Node3D.new()
	var faction: String = d["faction"]
	var role: String = d["role"]
	var s: int = d["size"]
	var w = s * 2.0 - 0.6
	var out = {"root": root, "turret": null, "muzzle": Vector3(0, 3, 0), "spin": null, "height": 4.0, "smoke": []}
	var wl = wall(faction)
	var pc = paint(col)
	# Fundament (reicht in den Boden, deckt Hanglagen ab) mit Sockelkante
	if faction == "shadow":
		box(root, Vector3(w + 0.2, 3.0, w + 0.2), Vector3(0, -1.4, 0), wall(faction))
	else:
		box(root, Vector3(w + 0.4, 3.0, w + 0.4), Vector3(0, -1.3, 0), concrete())
		box(root, Vector3(w + 0.9, 0.14, w + 0.9), Vector3(0, 0.02, 0), dark())
	var structure := node(root)
	structure.name = "Structure"
	if load("res://scripts/arch.gd").build(structure, faction, role, w, pc, wl, out):
		_dress(root, w, faction, role, out)
		if role in LIFE_ROLES and not OS.get_cmdline_user_args().has("--nolife"):
			_life(root, w, faction, role, out)
		return out
	structure.free()
	match role:
		"hq":
			_hq(root, w, wl, pc, faction, out)
		"power":
			_power(root, w, wl, pc, faction, out)
		"supply":
			_supply(root, w, wl, pc, faction, out)
		"barracks":
			_barracks(root, w, wl, pc, faction, out)
		"factory":
			_factory(root, w, wl, pc, faction, out)
		"airfield":
			_airfield(root, w, wl, pc, out)
		"defense":
			_defense(root, w, wl, pc, faction, out)
		"tech":
			_tech(root, w, wl, pc, faction, out)
		"super":
			_super(root, w, wl, pc, faction, out)
	_dress(root, w, faction, role, out)
	if role in LIFE_ROLES and not OS.get_cmdline_user_args().has("--nolife"):
		_life(root, w, faction, role, out)
	return out

const LIFE_ROLES = ["power", "supply", "defense", "tech", "super", "airfield", "dock"]

## Maße der Fahrzeugmodelle für die Anbauteile (Länge, Breite, Oberkante der Wanne).
const VEH = {
	"tank": {"len": 4.3, "w": 3.0, "top": 1.3}, "laser_tank": {"len": 4.3, "w": 3.0, "top": 1.3}, "flame_tank": {"len": 4.3, "w": 3.0, "top": 1.3},
	"scorpion": {"len": 3.6, "w": 2.5, "top": 1.15}, "heavy_tank": {"len": 4.8, "w": 3.9, "top": 1.6},
	"aa": {"len": 3.7, "w": 2.2, "top": 1.4}, "truck": {"len": 4.4, "w": 2.1, "top": 2.0}, "dozer": {"len": 3.4, "w": 2.3, "top": 1.5},
	"rocketlauncher": {"len": 4.6, "w": 2.1, "top": 1.3}, "artillery": {"len": 4.4, "w": 2.5, "top": 1.4},
	"technical": {"len": 4.0, "w": 1.9, "top": 1.2}, "technical_aa": {"len": 4.0, "w": 1.9, "top": 1.2}, "buggy": {"len": 3.2, "w": 2.1, "top": 0.95},
	"toxin_truck": {"len": 4.4, "w": 2.0, "top": 1.8}, "scud": {"len": 6.0, "w": 2.2, "top": 1.8}, "bombtruck": {"len": 4.4, "w": 2.0, "top": 1.9},
}

## Sammelt Anbauteile je Material, damit pro Fahrzeug nur ein Netz mit wenigen Zeichenaufrufen entsteht.
static var _bt = {}

static func _acc(mesh: Mesh, tf: Transform3D, m: Material) -> void:
	if not _bt.has(m):
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bt[m] = st
	_bt[m].append_from(mesh, 0, tf)

static func _bb(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	_acc(_boxmesh(size), Transform3D(Basis.from_euler(rot), pos), m)

static func _bc(rt: float, rb: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg := 10) -> void:
	var key = "bc%s_%s_%s_%s" % [rt, rb, h, seg]
	if not _meshes.has(key):
		var cm = CylinderMesh.new()
		cm.top_radius = rt
		cm.bottom_radius = rb
		cm.height = h
		cm.radial_segments = seg
		cm.rings = 1
		_meshes[key] = cm
	_acc(_meshes[key], Transform3D(Basis.from_euler(rot), pos), m)

static func _bs(radius: float, pos: Vector3, m: Material) -> void:
	var key = "bs%s" % radius
	if not _meshes.has(key):
		var sm = SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		_meshes[key] = sm
	_acc(_meshes[key], Transform3D(Basis.IDENTITY, pos), m)

static func _flush(parent: Node3D) -> void:
	if _bt.is_empty():
		return
	var am = ArrayMesh.new()
	for m in _bt:
		(_bt[m] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	_bt.clear()
	var mi = MeshInstance3D.new()
	mi.mesh = am
	parent.add_child(mi)

## Fraktionstypische Anbauteile an Fahrzeugen: macht jedes Modell einzigartig und erkennbar.
static func _fittings(r: Node3D, faction: String, model: String, out: Dictionary) -> void:
	var d = VEH[model]
	var L: float = d["len"]
	var W: float = d["w"]
	var top: float = d["top"]
	var team = mat(_team, 0.0, 0.8)
	var rear = -L * 0.5
	_bt.clear()
	# Panzer tragen bereits den beweglichen Wimpel am Seitenteil.
	var tank := model in preload("res://scripts/squad_support.gd").TANKS
	var ax = -W * 0.5 + 0.28
	_bc(0.018, 0.018, 2.0, Vector3(ax, top + 0.9, rear + 0.35), dark(), Vector3.ZERO, 6)
	if not tank:
		_bb(Vector3(0.02, 0.22, 0.5), Vector3(ax, top + 1.78, rear + 0.1), team)
	match faction:
		"west":
			var gm = glow(Color(0.4, 0.85, 1.0), 3.0)
			for sx in [-1.0, 1.0]:
				_bb(Vector3(0.04, 0.05, L * 0.62), Vector3(sx * (W * 0.5 + 0.03), top * 0.62, 0.0), gm)
			_bs(0.17, Vector3(W * 0.5 - 0.5, top + 0.12, rear + 0.8), gm)
			_bb(Vector3(0.28, 0.14, 0.34), Vector3(-0.3, top + 0.1, L * 0.5 - 0.7), dark())
			_bs(0.07, Vector3(-0.3, top + 0.12, L * 0.5 - 0.52), gm)
		"red":
			var era = mat(Color(0.2, 0.22, 0.14), 0.3, 0.7)
			var can = mat(Color(0.25, 0.3, 0.18), 0.3, 0.7)
			for sx in [-1.0, 1.0]:
				for i in 5:
					_bb(Vector3(0.07, 0.3, 0.46), Vector3(sx * (W * 0.5 + 0.03), top * 0.58, -L * 0.34 + i * (L * 0.17)), era)
			for sx in [-0.45, 0.45]:
				_bb(Vector3(0.3, 0.38, 0.2), Vector3(sx, top - 0.12, rear + 0.1), can)
			_bb(Vector3(W * 0.55, 0.1, 0.22), Vector3(0, top - 0.3, L * 0.5 + 0.05), steel())
		_:
			var rust = mat(Color(0.4, 0.2, 0.09), 0.5, 0.8)
			var tin = mat(Color(0.5, 0.47, 0.42), 0.65, 0.6)
			var cloth = mat(Color(0.25, 0.22, 0.18), 0.0, 0.95)
			for k in 3:
				_bb(Vector3(0.08, 0.5, 0.7 + k * 0.1), Vector3((W * 0.5 + 0.04) * (1.0 if k % 2 == 0 else -1.0), top * 0.6, -L * 0.2 + k * L * 0.18), rust if k != 1 else tin, Vector3(0.1 * k, 0, 0.12 * (k - 1)))
			for k in 4:
				_bc(0.0, 0.1, 0.4, Vector3(-0.45 + k * 0.3, top * 0.5, L * 0.5 + 0.12), steel(), Vector3(PI / 2, 0, 0), 6)
			_bc(0.3, 0.3, 0.16, Vector3(0, top + 0.5, rear + 0.1), dark(), Vector3(PI / 2, 0, 0), 14)
			_bc(0.26, 0.26, 0.55, Vector3(W * 0.5 - 0.4, top + 0.28, rear + 0.5), rust, Vector3.ZERO, 10)
			_bb(Vector3(0.55, 0.32, 0.4), Vector3(-W * 0.5 + 0.55, top + 0.16, rear + 0.5), mat(Color(0.5, 0.45, 0.3), 0.0, 0.95), Vector3(0, 0.3, 0))
			if not tank:
				_bc(0.02, 0.02, 1.3, Vector3(W * 0.5 - 0.3, top + 0.65, 0.2), dark(), Vector3.ZERO, 6)
				_bb(Vector3(0.02, 0.4, 0.6), Vector3(W * 0.5 - 0.3, top + 1.15, 0.5), cloth, Vector3(0, 0.3, 0))
	# Scheinwerfer vorn
	var lamp = glow(Color(1.0, 0.95, 0.8), 3.0)
	for sx in [-1.0, 1.0]:
		_bs(0.08, Vector3(sx * (W * 0.5 - 0.35), top * 0.55, L * 0.5 - 0.02), lamp)
	_flush(r)
	if faction == "red":
		var st = _star(r, Vector3(0, top + 0.03, rear + 0.9), 0.3, glow(Color(1.0, 0.82, 0.2), 1.2))
		st.rotation.x = -PI / 2
## Leben in Anlagen ohne Blender-Modell: Blinklichter, Fahnen, Arbeiter, Fahrzeuge, Fässer.
static func _life(r: Node3D, w: float, faction: String, role: String, out: Dictionary) -> void:
	var D = load("res://scripts/arch_detail.gd")
	var h: float = out.get("height", 4.0)
	var e = w * 0.5 + 0.2
	var warn = Color(1.0, 0.15, 0.08)
	var amber = Color(1.0, 0.7, 0.15)
	var cyan = Color(0.4, 0.85, 1.0)
	var accent = cyan if faction == "west" else (warn if faction == "red" else amber)
	match role:
		"power":
			for k in 4:
				D.blink_light(r, Vector3((1 if k % 2 == 0 else -1) * w * 0.34, h + 0.1, (1 if k < 2 else -1) * w * 0.34), accent, out, 1.3, k * 0.33)
			D.barrels(r, Vector3(e - 1.0, 0, -e + 0.4), 4)
			D.vent(r, Vector3(0, h, 0), out, 0.9)
			D.walker(r, faction, [Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(e, 0, -e * 0.2)], out, 0.9)
		"supply":
			D.forklift(r, [Vector3(-e * 0.8, 0, e), Vector3(e * 0.8, 0, e), Vector3(e * 0.8, 0, e * 0.55), Vector3(-e * 0.8, 0, e * 0.55)], out)
			D.pallet(r, Vector3(-e + 0.4, 0, e * 0.2), 0.2, 6)
			D.pallet(r, Vector3(-e + 0.5, 0, -e * 0.3), -0.1, 4)
			D.flag(r, Vector3(e - 0.2, 0, -e + 0.2), 3.2, _team, out)
			D.walker(r, faction, [Vector3(e, 0, -e), Vector3(e, 0, e * 0.3)], out, 0.8)
		"defense":
			D.flag(r, Vector3(e - 0.2, 0, e - 0.2), 2.8, _team, out)
			D.blink_light(r, Vector3(0, h + 0.35, 0), amber, out, 0.8)
			D.pallet(r, Vector3(-e + 0.4, 0, e - 0.4), 0.3, 4)
			D.walker(r, faction, [Vector3(-e, 0, e), Vector3(e, 0, e)], out, 0.7)
		"tech":
			D.blink_light(r, Vector3(w * 0.3, h + 0.2, w * 0.3), accent, out, 1.1)
			D.blink_light(r, Vector3(-w * 0.3, h + 0.2, -w * 0.3), accent, out, 1.1, 0.55)
			if faction == "west":
				D.planter(r, Vector3(-e + 0.2, 0.0, e), 0.55)
				D.planter(r, Vector3(e - 0.2, 0.0, e), 0.55)
			D.walker(r, faction, [Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(e, 0, -e)], out, 0.9)
		"super":
			for k in 10:
				var a = TAU * k / 10.0
				D.blink_light(r, Vector3(cos(a) * w * 0.48, 0.45, sin(a) * w * 0.48), warn if k % 2 == 0 else amber, out, 1.6, k * 0.16)
			D.blink_light(r, Vector3(0, h + 0.4, 0), warn, out, 0.7)
			D.flag(r, Vector3(-e, 0, e), 3.6, _team, out)
			D.flag(r, Vector3(e, 0, e), 3.6, _team, out)
			D.walker(r, faction, [Vector3(-e * 1.05, 0, -e), Vector3(e * 1.05, 0, -e), Vector3(e * 1.05, 0, e)], out, 0.9)
		"dock":
			var pz: float = e + 0.4
			D.walker(r, faction, [Vector3(-0.9, 0.31, pz), Vector3(-0.9, 0.31, pz + 6.5), Vector3(0.9, 0.31, pz + 6.5), Vector3(0.9, 0.31, pz)], out, 1.0)
			D.walker(r, faction, [Vector3(0.9, 0.31, pz + 2.0), Vector3(-0.9, 0.31, pz + 5.0)], out, 0.7)
			D.blink_light(r, Vector3(0.0, 0.7, pz + 8.4), accent, out, 1.1)
			D.flag(r, Vector3(1.5, 0.3, pz + 7.8), 3.0, _team, out)
			D.barrels(r, Vector3(-e + 0.4, 0, e * 0.2), 3)
			D.pallet(r, Vector3(e - 0.5, 0, -e * 0.2), 0.3, 4)
		"airfield":
			D.flag(r, Vector3(e * 0.8, 0, -e * 0.8), 2.6, Color(1.0, 0.45, 0.1), out)
			for k in 6:
				D.blink_light(r, Vector3(-e + 0.2, 0.35, -e + 0.8 + k * (w * 0.19)), amber, out, 1.2, k * 0.2)
			D.forklift(r, [Vector3(e * 0.7, 0, e * 0.6), Vector3(e * 0.7, 0, -e * 0.1)], out)
			D.walker(r, faction, [Vector3(e, 0, e), Vector3(-e * 0.3, 0, e)], out, 0.9)

## Fraktionstypische Ausstattung rund um das Gebäude.
static func _dress(r: Node3D, w: float, faction: String, role: String, out: Dictionary) -> void:
	var e = w * 0.5 + 0.25
	load("res://scripts/faction_detail.gd").entrance(r, e, faction, role, _team)
	match faction:
		"west":
			# Einlassmarkierungen aus beschichtetem Metall, jeweils an den Ecken.
			var gm = mat(_team.lerp(Color(0.31, 0.34, 0.38), 0.18), 0.08, 0.56)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					box(r, Vector3(0.08, 0.10, 0.78), Vector3(sx * (e + 0.16), 0.15, sz * (e - 0.42)), gm)
					box(r, Vector3(0.78, 0.10, 0.08), Vector3(sx * (e - 0.42), 0.15, sz * (e + 0.16)), gm)
			# Technikschrank mit Statusleuchte
			box(r, Vector3(0.6, 0.9, 0.4), Vector3(-e + 0.1, 0.45, -e + 0.2), steel())
			sph(r, 0.05, Vector3(-e + 0.1, 0.95, -e + 0.42), glow(Color(0.3, 1.0, 0.5), 6.0))
		"red":
			# Betonsperren hinten
			var n = int(w / 1.6)
			for i in n:
				var x = -w * 0.5 + 0.8 + i * 1.6
				box(r, Vector3(1.4, 0.7, 0.45), Vector3(x, 0.35, -e - 0.1), concrete())
				box(r, Vector3(1.4, 0.12, 0.25), Vector3(x, 0.76, -e - 0.1), concrete())
			# Lautsprecher
			cyl(r, 0.05, 0.05, 3.0, Vector3(-e, 1.5, 0), dark(), Vector3.ZERO, 6)
			cyl(r, 0.08, 0.22, 0.35, Vector3(-e, 3.0, 0.15), steel(), Vector3(PI / 2, 0, 0), 8)
		"shadow":
			# Sandsackwälle an den vorderen Ecken
			var sand = mat(Color(0.52, 0.45, 0.3), 0.0, 1.0)
			for sx in [-1, 1]:
				for row in 2:
					for i in 3:
						box(r, Vector3(0.7, 0.32, 0.42), Vector3(sx * (e - 0.4 - i * 0.65 - row * 0.3), 0.16 + row * 0.3, e + 0.05), sand, Vector3(0, 0.08 * (i - 1), 0))
			# Ölfässer
			var rust = mat(Color(0.35, 0.18, 0.08), 0.5, 0.7)
			var blue = mat(Color(0.12, 0.2, 0.35), 0.5, 0.6)
			for i in 4:
				cyl(r, 0.28, 0.28, 0.85, Vector3(e - 0.3 - (i % 2) * 0.6, 0.42, -e + 0.3 + (i / 2) * 0.6), rust if i % 3 != 0 else blue, Vector3.ZERO, 12)
			# Reifenstapel
			for i in 3:
				_tire(r, Vector3(-e + 0.4, 0.15 + i * 0.28, -e + 0.5))

static func _star(p: Node3D, pos: Vector3, r: float, m: Material) -> MeshInstance3D:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a0 = PI / 2 + i * TAU / 10.0
		var a1 = PI / 2 + (i + 1) * TAU / 10.0
		var r0 = r if i % 2 == 0 else r * 0.42
		var r1 = r if (i + 1) % 2 == 0 else r * 0.42
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a0) * r0, sin(a0) * r0, 0))
		st.add_vertex(Vector3(cos(a1) * r1, sin(a1) * r1, 0))
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = pos
	p.add_child(mi)
	return mi

static func _tire(p: Node3D, pos: Vector3) -> void:
	if not _meshes.has("tire"):
		var tm = TorusMesh.new()
		tm.inner_radius = 0.18
		tm.outer_radius = 0.38
		tm.rings = 14
		tm.ring_segments = 8
		_meshes["tire"] = tm
	_mi(p, _meshes["tire"], pos, mat(Color(0.05, 0.05, 0.05), 0.0, 0.85), Vector3.ZERO).scale = Vector3(1, 1.3, 1)

## Baustelle je Fraktion: Westbund Hologramm mit Drohnen, Rote Allianz Stahlgerüst mit
## Gitterturmkran, Schattenfront Holzgerüst mit Seilen.
static func build_construction(d: Dictionary, col: Color, w: float, h: float) -> Node3D:
	var faction: String = d["faction"]
	if faction == "west":
		var r = Node3D.new()
		var holo = build_building(d, col)["root"]
		var hm = StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hm.albedo_color = Color(0.25, 0.65, 1.0, 0.22)
		hm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_holo(holo, hm)
		r.add_child(holo)
		var orbit = node(r)
		orbit.name = "Orbit"
		for i in 2:
			var dr = build_unit("drone", col, "west")["root"]
			dr.position = Vector3(cos(i * PI) * (w * 0.55), h + 1.5, sin(i * PI) * (w * 0.55))
			dr.scale = Vector3.ONE * 0.8
			orbit.add_child(dr)
		return r
	if faction == "red":
		return _scaffold(w, h, true, mat(Color(0.55, 0.56, 0.58), 0.8, 0.4), mat(Color(0.5, 0.38, 0.22), 0.0, 0.9))
	return _scaffold(w, h, false, mat(Color(0.38, 0.27, 0.15), 0.0, 0.9), mat(Color(0.5, 0.4, 0.25), 0.0, 0.95), true)

static func _holo(n: Node, m: Material) -> void:
	# Figuren (Skelett mit angehängter Ausrüstung) gehören nicht ins Hologramm; ein Ersatzmaterial auf ihren
	# Knochen-Anhängen löst im Renderer „material is null“ aus.
	if n is Skeleton3D:
		(n as Node3D).visible = false
		return
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = m
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_holo(c, m)

## Gittermast entlang Y (vier Eckstiele, Diagonalen je Feld).
static func _lattice_mast(p: Node3D, base: Vector3, height: float, s: float, m: Material) -> void:
	var hs = s * 0.5
	for cx in [-hs, hs]:
		for cz in [-hs, hs]:
			box(p, Vector3(0.09, height, 0.09), base + Vector3(cx, height * 0.5, cz), m)
	var seg = s * 1.4
	var n = int(height / seg)
	var diag = sqrt(s * s + seg * seg)
	var ang = atan2(seg, s)
	for i in n:
		var y = base.y + i * seg + seg * 0.5
		for face in 4:
			var rot = face * PI / 2
			var b = Basis(Vector3.UP, rot)
			var c = b * Vector3(0, 0, hs)
			var mi = box(p, Vector3(diag, 0.05, 0.05), Vector3(base.x, y, base.z) + c, m, Vector3(0, rot, (ang if i % 2 == 0 else -ang)))
			mi.rotation = Vector3(0, rot, 0)
			mi.rotate_object_local(Vector3(0, 0, 1), ang if i % 2 == 0 else -ang)
		box(p, Vector3(s, 0.05, s), Vector3(base.x, base.y + (i + 1) * seg, base.z), m)

## Gitterausleger entlang X.
static func _lattice_jib(p: Node3D, start: Vector3, length: float, s: float, m: Material) -> void:
	for cz in [-s * 0.5, s * 0.5]:
		box(p, Vector3(length, 0.08, 0.08), start + Vector3(length * 0.5, 0, cz), m)
	box(p, Vector3(length, 0.08, 0.08), start + Vector3(length * 0.5, s * 0.8, 0), m)
	var seg = s * 1.2
	var n = int(length / seg)
	for i in n:
		var x = start.x + i * seg + seg * 0.5
		for cz in [-s * 0.25, s * 0.25]:
			var mi = box(p, Vector3(0.05, sqrt(seg * seg * 0.25 + s * s * 0.64), 0.05), Vector3(x, start.y + s * 0.4, start.z + cz), m)
			mi.rotation = Vector3(0, 0, (0.55 if i % 2 == 0 else -0.55))

## Gerüst mit Stangen, Laufbrettern, Warnbaken; optional Gitterturmkran oder Holzgerüst-Seile.
static func _scaffold(w: float, h: float, crane: bool, pole: Material, plank: Material, wooden := false) -> Node3D:
	var r = Node3D.new()
	var hazard = mat(Color(0.95, 0.72, 0.08), 0.2, 0.5)
	var half = w * 0.5
	var n = max(2, int(w / 2.0))
	for side in 4:
		var rot = side * PI / 2
		var b = Basis(Vector3.UP, rot)
		for i in n + 1:
			var x = -half + i * w / n
			var p = b * Vector3(x, h * 0.5, half + 0.3)
			cyl(r, 0.04, 0.04, h, p, pole, Vector3.ZERO, 6)
		for lvl in range(1, int(h / 1.6) + 1):
			var y = lvl * 1.6
			var pr = b * Vector3(0, y, half + 0.3)
			_mi(r, _boxmesh(Vector3(w, 0.04, 0.04)), pr, pole, Vector3(0, rot, 0))
			var pp = b * Vector3(0, y - 0.05, half + 0.55)
			_mi(r, _boxmesh(Vector3(w, 0.05, 0.4)), pp, plank, Vector3(0, rot, 0))
		if wooden:
			# Diagonale Holzstreben und Seile
			var dg = sqrt(w * w + h * h)
			var mi = _mi(r, _boxmesh(Vector3(dg, 0.08, 0.08)), b * Vector3(0, h * 0.5, half + 0.32), pole, Vector3.ZERO)
			mi.rotation = Vector3(0, rot, atan2(h, w) * (1 if side % 2 == 0 else -1))
			cyl(r, 0.012, 0.012, h + 1.0, b * Vector3(half * 0.6, (h + 1.0) * 0.5, half + 0.7), dark(), Vector3(0.12, 0, 0), 4)
	if not wooden:
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				cyl(r, 0.18, 0.25, 0.7, Vector3(sx * (half + 0.9), 0.35, sz * (half + 0.9)), hazard, Vector3.ZERO, 8)
	if crane:
		# Gitterturmkran: Mast, Ausleger, Gegenausleger mit Gewichten, Führerhaus, Laufkatze, Haken
		var cx = half + 1.8
		var cz = -half - 0.5
		var top = h + 6.0
		box(r, Vector3(2.0, 0.6, 2.0), Vector3(cx, 0.3, cz), concrete())
		_lattice_mast(r, Vector3(cx, 0.6, cz), top - 0.6, 1.0, hazard)
		var jl = w + 5.0
		_lattice_jib(r, Vector3(cx - jl, top, cz), jl, 0.8, hazard)
		_lattice_jib(r, Vector3(cx, top, cz), 4.0, 0.8, hazard)
		for k in 3:
			box(r, Vector3(0.6, 0.9, 1.0), Vector3(cx + 2.8 + k * 0.4, top - 0.2, cz), concrete())
		box(r, Vector3(0.6, 2.2, 0.6), Vector3(cx, top + 1.5, cz), hazard)
		cyl(r, 0.015, 0.015, 4.8, Vector3(cx - jl * 0.5, top + 1.3, cz), dark(), Vector3(0, 0, 1.3), 4)
		cyl(r, 0.015, 0.015, 2.6, Vector3(cx + 1.5, top + 1.3, cz), dark(), Vector3(0, 0, -1.1), 4)
		box(r, Vector3(1.1, 1.0, 1.1), Vector3(cx - 0.9, top - 0.6, cz + 0.6), mat(Color(0.85, 0.85, 0.82), 0.3, 0.5))
		box(r, Vector3(1.0, 0.5, 0.05), Vector3(cx - 0.9, top - 0.45, cz + 1.16), glass())
		var tx = cx - jl * 0.55
		box(r, Vector3(0.7, 0.3, 0.9), Vector3(tx, top - 0.15, cz), dark())
		cyl(r, 0.015, 0.015, top - 2.6, Vector3(tx, (top + 2.4) * 0.5, cz), dark(), Vector3.ZERO, 4)
		box(r, Vector3(0.35, 0.4, 0.2), Vector3(tx, 2.4, cz), hazard)
		cyl(r, 0.12, 0.12, 0.06, Vector3(tx, 2.15, cz), dark(), Vector3(PI / 2, 0, 0), 8)
		sph(r, 0.1, Vector3(cx - jl, top + 0.2, cz), glow(Color(1, 0.15, 0.1), 8.0))
	return r

static func _boxmesh(size: Vector3) -> Mesh:
	var key = "b%s" % size
	if not _meshes.has(key):
		var bm = BoxMesh.new()
		bm.size = size
		_meshes[key] = bm
	return _meshes[key]

static func _windows(p: Node3D, w: float, y: float, z: float, n: int, col := Color(1.0, 0.85, 0.55)) -> void:
	for i in n:
		var x = -w * 0.4 + (w * 0.8) * (i + 0.5) / n
		box(p, Vector3(w * 0.8 / n * 0.6, 0.35, 0.05), Vector3(x, y, z), glow(col, 2.2))

static func _flag(p: Node3D, pos: Vector3, pc: Material) -> void:
	cyl(p, 0.05, 0.05, 4.0, pos + Vector3(0, 2.0, 0), steel(), Vector3.ZERO, 6)
	box(p, Vector3(0.05, 0.8, 1.3), pos + Vector3(0, 3.5, 0.68), pc)

static func _tarp(p: Node3D, w: float, l: float, y: float, pc: Material) -> void:
	box(p, Vector3(w * 0.55, 0.08, l), Vector3(-w * 0.24, y, 0), pc, Vector3(0, 0, 0.45))
	box(p, Vector3(w * 0.55, 0.08, l), Vector3(w * 0.24, y, 0), pc, Vector3(0, 0, -0.45))

static func _hq(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	if faction == "shadow":
		box(r, Vector3(w * 0.8, 2.6, w * 0.6), Vector3(0, 1.3, -0.5), wl)
		_tarp(r, w * 0.9, w * 0.65, 3.0, pc)
		for i in 6:
			box(r, Vector3(0.9, 0.5, 0.5), Vector3(-w * 0.4 + i * 1.5, 0.25, w * 0.42), mat(Color(0.5, 0.45, 0.3), 0.0, 1.0))
		cyl(r, 0.08, 0.08, 6.0, Vector3(w * 0.35, 3.0, -w * 0.3), steel(), Vector3.ZERO, 6)
		out["height"] = 4.0
		return
	box(r, Vector3(w * 0.9, 3.2, w * 0.75), Vector3(0, 1.6, -0.3), wl)
	box(r, Vector3(w * 0.92, 0.3, w * 0.77), Vector3(0, 3.25, -0.3), pc)
	_windows(r, w * 0.9, 2.2, w * 0.75 * 0.5 - 0.3 + 0.03, 6)
	box(r, Vector3(3.0, 3.2, 3.0), Vector3(-w * 0.2, 4.8, -0.8), wl)
	_windows(r, 3.0, 5.4, -0.8 + 1.53, 2, Color(0.5, 0.9, 1.0))
	var sp = node(r, Vector3(w * 0.25, 3.4, -1.0))
	cyl(sp, 0.12, 0.12, 1.2, Vector3(0, 0.6, 0), steel(), Vector3.ZERO, 6)
	var dish = cyl(sp, 1.3, 0.3, 0.3, Vector3(0, 1.4, 0.2), steel(), Vector3(0.9, 0, 0))
	dish.scale = Vector3(1, 1, 1)
	out["spin"] = sp
	cyl(r, 0.05, 0.05, 4.0, Vector3(-w * 0.2 + 0.8, 8.3, -0.3), steel(), Vector3.ZERO, 6)
	sph(r, 0.12, Vector3(-w * 0.2 + 0.8, 10.3, -0.3), glow(Color(1, 0.15, 0.1), 8.0))
	box(r, Vector3(2.6, 2.0, 0.4), Vector3(0, 1.0, w * 0.37), dark())
	out["height"] = 6.4

static func _power(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	if faction == "west":
		box(r, Vector3(w, 1.0, w), Vector3(0, 0.5, 0), wl)
		sph(r, 2.0, Vector3(0, 1.0, 0), glass(), Vector3(1, 1, 1), true)
		cyl(r, 1.0, 1.0, 0.6, Vector3(0, 1.3, 0), glow(Color(0.3, 0.8, 1.0), 5.0))
		var sp = node(r, Vector3(0, 2.5, 0))
		var ring = cyl(sp, 2.4, 2.4, 0.15, Vector3.ZERO, glow(Color(0.3, 0.8, 1.0), 2.0), Vector3(0.3, 0, 0), 24)
		ring.scale = Vector3(1, 1, 1)
		out["spin"] = sp
		for sx in [-1, 1]:
			box(r, Vector3(0.4, 2.2, 0.4), Vector3(sx * (w * 0.5 - 0.3), 1.6, w * 0.5 - 0.3), pc)
		out["height"] = 3.6
	else:
		box(r, Vector3(w * 0.5, 2.0, w * 0.9), Vector3(-w * 0.22, 1.0, 0), wl)
		box(r, Vector3(w * 0.52, 0.2, w * 0.92), Vector3(-w * 0.22, 2.05, 0), pc)
		cyl(r, 1.0, 1.4, 4.6, Vector3(w * 0.22, 2.3, -w * 0.18), concrete(), Vector3.ZERO, 16)
		cyl(r, 0.25, 0.3, 5.5, Vector3(-w * 0.3, 2.75, w * 0.3), mat(Color(0.35, 0.25, 0.2), 0.0, 0.9), Vector3.ZERO, 8)
		box(r, Vector3(0.6, 0.2, 0.6), Vector3(-w * 0.3, 5.0, w * 0.3), pc)
		out["smoke"] = [Vector3(w * 0.22, 4.8, -w * 0.18), Vector3(-w * 0.3, 5.6, w * 0.3)]
		out["height"] = 5.0

static func _supply(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	box(r, Vector3(w * 0.75, 2.4, w * 0.6), Vector3(-w * 0.1, 1.2, -w * 0.15), wl)
	if faction == "shadow":
		_tarp(r, w * 0.8, w * 0.65, 2.7, pc)
	else:
		var roof = cyl(r, w * 0.3, w * 0.3, w * 0.6, Vector3(-w * 0.1, 2.4, -w * 0.15), pc, Vector3(PI / 2, 0, 0), 16)
		roof.scale = Vector3(1.25, 1, 0.45)
	box(r, Vector3(w * 0.3, 1.8, 0.1), Vector3(-w * 0.1, 0.9, w * 0.15 + 0.01), dark())
	for i in 5:
		box(r, Vector3(0.8, 0.8, 0.8), Vector3(w * 0.35, 0.4 + (i / 3) * 0.8, -w * 0.3 + (i % 3) * 0.95), mat(Color(0.48, 0.36, 0.2), 0.0, 0.9))
	box(r, Vector3(w * 0.9, 0.15, 1.2), Vector3(0, 0.1, w * 0.4), mat(Color(0.95, 0.75, 0.1), 0.0, 0.7))
	out["height"] = 3.5

static func _barracks(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	box(r, Vector3(w * 0.9, 2.2, w * 0.55), Vector3(0, 1.1, -w * 0.1), wl)
	if faction == "shadow":
		_tarp(r, w * 0.95, w * 0.6, 2.5, pc)
	else:
		box(r, Vector3(w * 0.52, 0.12, w * 0.6), Vector3(-w * 0.22, 2.55, -w * 0.1), pc, Vector3(0, 0, 0.35))
		box(r, Vector3(w * 0.52, 0.12, w * 0.6), Vector3(w * 0.22, 2.55, -w * 0.1), pc, Vector3(0, 0, -0.35))
	box(r, Vector3(1.2, 1.7, 0.1), Vector3(0, 0.85, w * 0.18 + 0.01), dark())
	_windows(r, w * 0.9, 1.5, w * 0.18 + 0.02, 4)
	_flag(r, Vector3(w * 0.42, 0, w * 0.4), pc)
	for i in 4:
		box(r, Vector3(0.9, 0.45, 0.45), Vector3(-w * 0.4 + i * 1.0, 0.22, w * 0.42), mat(Color(0.5, 0.46, 0.32), 0.0, 1.0))
	out["height"] = 3.2

static func _factory(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	box(r, Vector3(w * 0.9, 4.0, w * 0.7), Vector3(0, 2.0, -w * 0.12), wl)
	if faction == "shadow":
		_tarp(r, w * 0.95, w * 0.75, 4.4, pc)
		for i in 3:
			box(r, Vector3(1.4, 0.7, 1.0), Vector3(w * 0.38, 0.35 + i * 0.5, w * 0.35), mat(Color(0.3, 0.22, 0.15), 0.6, 0.8), Vector3(0, i * 0.6, 0.1 * i))
	else:
		for i in 4:
			box(r, Vector3(w * 0.9 / 4.0 - 0.1, 0.9, w * 0.7), Vector3(-w * 0.45 + w * 0.9 / 8.0 + i * w * 0.9 / 4.0, 4.3, -w * 0.12), pc, Vector3(0, 0, 0.35))
	box(r, Vector3(w * 0.5, 3.0, 0.1), Vector3(0, 1.5, w * 0.23 + 0.01), dark())
	box(r, Vector3(w * 0.52, 0.2, 0.15), Vector3(0, 3.1, w * 0.23 + 0.05), mat(Color(0.95, 0.75, 0.1), 0.0, 0.7))
	cyl(r, 0.45, 0.55, 6.0, Vector3(-w * 0.38, 3.0, -w * 0.38), mat(Color(0.3, 0.3, 0.3), 0.5, 0.6), Vector3.ZERO, 10)
	out["smoke"] = [Vector3(-w * 0.38, 6.1, -w * 0.38)]
	for sx in [-1, 1]:
		box(r, Vector3(0.3, 4.6, 0.3), Vector3(sx * w * 0.42, 2.3, w * 0.4), steel())
	box(r, Vector3(w * 0.9, 0.35, 0.35), Vector3(0, 4.6, w * 0.4), steel())
	out["height"] = 5.0

static func _airfield(r: Node3D, w: float, wl: Material, pc: Material, out: Dictionary) -> void:
	box(r, Vector3(w, 0.3, w), Vector3(0, 0.15, 0), mat(Color(0.16, 0.16, 0.17), 0.0, 0.85))
	var white = mat(Color(0.9, 0.9, 0.9), 0.0, 0.7)
	box(r, Vector3(0.5, 0.05, 3.4), Vector3(-1.0, 0.32, 0.4), white)
	box(r, Vector3(0.5, 0.05, 3.4), Vector3(1.0, 0.32, 0.4), white)
	box(r, Vector3(1.6, 0.05, 0.5), Vector3(0, 0.32, 0.4), white)
	for i in 8:
		var a = TAU * i / 8.0
		sph(r, 0.12, Vector3(cos(a) * 3.0, 0.35, 0.4 + sin(a) * 3.0), glow(Color(1, 0.7, 0.2), 6.0))
	box(r, Vector3(1.8, 3.5, 1.8), Vector3(w * 0.38, 1.75, -w * 0.38), wl)
	box(r, Vector3(2.4, 1.0, 2.4), Vector3(w * 0.38, 4.0, -w * 0.38), glass())
	box(r, Vector3(2.5, 0.2, 2.5), Vector3(w * 0.38, 4.6, -w * 0.38), pc)
	out["height"] = 4.8

static func _defense(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	if faction == "red":
		box(r, Vector3(w * 0.85, 1.6, w * 0.85), Vector3(0, 0.8, 0), concrete())
		box(r, Vector3(w * 0.7, 0.6, w * 0.7), Vector3(0, 1.9, 0), wl)
		var t = node(r, Vector3(0, 2.2, 0))
		cyl(t, 0.7, 0.8, 0.6, Vector3(0, 0.3, 0), pc)
		for i in 6:
			var a = TAU * i / 6.0
			cyl(t, 0.05, 0.05, 1.8, Vector3(cos(a) * 0.15, 0.6 + sin(a) * 0.15, 1.2), steel(), Vector3(PI / 2, 0, 0), 6)
		out["turret"] = t
		out["muzzle"] = Vector3(0, 0.6, 2.1)
		out["height"] = 3.2
		return
	if faction == "shadow":
		for i in 8:
			var a = TAU * i / 8.0
			box(r, Vector3(1.0, 0.5, 0.5), Vector3(cos(a) * 2.0, 0.25, sin(a) * 2.0), mat(Color(0.5, 0.46, 0.32), 0.0, 1.0), Vector3(0, -a, 0))
	else:
		box(r, Vector3(w * 0.8, 0.8, w * 0.8), Vector3(0, 0.4, 0), wl)
	var t2 = node(r, Vector3(0, 0.9, 0))
	cyl(t2, 0.5, 0.6, 0.8, Vector3(0, 0.4, 0), pc)
	var pod = node(t2, Vector3(0, 1.2, 0))
	pod.rotation.x = -0.35
	for sx in [-0.6, 0.6]:
		box(pod, Vector3(0.7, 0.7, 2.0), Vector3(sx, 0, 0.3), pc if faction == "west" else olive())
		for k in 4:
			cyl(pod, 0.1, 0.1, 0.05, Vector3(sx - 0.15 + (k % 2) * 0.3, -0.15 + (k / 2) * 0.3, 1.31), dark(), Vector3(PI / 2, 0, 0), 6)
	out["turret"] = t2
	out["muzzle"] = Vector3(0, 1.5, 1.4)
	out["height"] = 3.0

static func _tech(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	if faction == "shadow":
		box(r, Vector3(w * 0.85, 2.0, w * 0.7), Vector3(0, 1.0, -0.4), wl)
		_tarp(r, w * 0.9, w * 0.75, 2.4, pc)
		for i in 3:
			box(r, Vector3(0.7, 0.9, 0.5), Vector3(-1.5 + i * 1.5, 0.45, w * 0.38), mat(Color(0.3, 0.25, 0.2), 0.3, 0.8))
		sph(r, 0.1, Vector3(1.4, 1.0, w * 0.38), glow(Color(0.4, 1.0, 0.3), 6.0))
		out["height"] = 3.0
		return
	box(r, Vector3(w, 1.2, w), Vector3(0, 0.6, 0), wl)
	sph(r, 1.9, Vector3(0, 1.2, 0), pc, Vector3(1, 0.8, 1), true)
	box(r, Vector3(w * 1.0, 0.25, 0.3), Vector3(0, 1.0, w * 0.5), glow(Color(0.4, 0.9, 1.0), 2.5))
	for sx in [-1, 1]:
		cyl(r, 0.04, 0.04, 3.0, Vector3(sx * w * 0.38, 2.7, -w * 0.38), steel(), Vector3.ZERO, 6)
		sph(r, 0.1, Vector3(sx * w * 0.38, 4.2, -w * 0.38), glow(Color(1, 0.2, 0.15), 8.0))
	var sp = node(r, Vector3(0, 2.7, 0))
	cyl(sp, 0.9, 0.2, 0.2, Vector3(0, 0.3, 0.2), steel(), Vector3(0.8, 0, 0))
	out["spin"] = sp
	out["height"] = 3.8

static func _super(r: Node3D, w: float, wl: Material, pc: Material, faction: String, out: Dictionary) -> void:
	match faction:
		"west":
			box(r, Vector3(w, 1.4, w), Vector3(0, 0.7, 0), wl)
			for i in 4:
				var a = TAU * i / 4.0 + PI / 4
				box(r, Vector3(0.6, 4.5, 0.6), Vector3(cos(a) * w * 0.38, 2.6, sin(a) * w * 0.38), pc, Vector3(0, -a, 0.25 * (1 if i % 2 == 0 else -1)))
			var sp = node(r, Vector3(0, 4.0, 0))
			sph(sp, 1.0, Vector3.ZERO, glow(Color(0.3, 0.8, 1.0), 6.0))
			cyl(sp, 2.2, 2.2, 0.12, Vector3.ZERO, glow(Color(0.3, 0.8, 1.0), 2.0), Vector3(PI / 2, 0, 0), 28)
			cyl(sp, 1.8, 1.8, 0.12, Vector3.ZERO, glow(Color(0.3, 0.8, 1.0), 2.0), Vector3(0, 0, PI / 2), 28)
			out["spin"] = sp
			out["height"] = 6.0
		"red":
			box(r, Vector3(w, 1.0, w), Vector3(0, 0.5, 0), concrete())
			cyl(r, 2.6, 2.8, 1.2, Vector3(0, 1.4, 0), wl, Vector3.ZERO, 20)
			for sx in [-1, 1]:
				box(r, Vector3(2.5, 0.25, 5.0), Vector3(sx * 1.4, 2.1, 0), pc, Vector3(0, 0, sx * 0.25))
			for i in 4:
				var a = TAU * i / 4.0
				box(r, Vector3(0.8, 0.12, 0.8), Vector3(cos(a) * (w * 0.42), 1.06, sin(a) * (w * 0.42)), mat(Color(0.95, 0.8, 0.1), 0.0, 0.6))
			sph(r, 0.25, Vector3(0, 2.5, w * 0.35), glow(Color(1.0, 0.2, 0.1), 6.0))
			out["height"] = 3.0
		_:
			box(r, Vector3(w, 0.8, w), Vector3(0, 0.4, 0), wl)
			var rail = node(r, Vector3(0, 0.8, 0))
			rail.rotation.x = -1.2
			box(rail, Vector3(1.0, 0.3, 6.0), Vector3(0, 0, 2.5), steel())
			for i in 3:
				var rr = node(rail, Vector3(-1.2 + i * 1.2, 0.6, 2.5))
				cyl(rr, 0.35, 0.35, 4.0, Vector3.ZERO, mat(Color(0.65, 0.68, 0.6), 0.5, 0.4), Vector3(PI / 2, 0, 0))
				cyl(rr, 0.0, 0.35, 0.8, Vector3(0, 0, 2.4), glow(Color(0.4, 1.0, 0.2), 3.0), Vector3(PI / 2, 0, 0))
			_tarp(r, w * 0.6, w * 0.3, 1.8, pc)
			out["height"] = 6.0
