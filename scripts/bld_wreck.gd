extends RefCounted
## Gebäudeschäden und Ruinen: Ruß- und Brandspuren je Schadensstufe (bei Reparatur verschwinden sie wieder).
## Beim Zerstören sackt der Bau in einer Staubwolke in sich zusammen und hinterlässt einen Trümmerhaufen mit
## Brandfleck und Restrauch, der nach einer Weile einsinkt. Die Felder sind sofort wieder frei.

const FX = preload("res://scripts/fx.gd")

const RUBBLE_LIFE := 75.0
const RUBBLE_SINK := 6.0

static var _c := {}

# ---------------------------------------------------------------- Ruß

static func _soot_tex() -> Texture2D:
	if _c.has("soot_tex"):
		return _c["soot_tex"]
	# sofort und kachelbar erzeugt (NoiseTexture2D rechnet verzögert und wäre beim ersten Treffer noch leer)
	var res := 192
	var n := FastNoiseLite.new()
	n.seed = 913
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.018
	n.fractal_octaves = 5
	n.fractal_gain = 0.55
	var fine := FastNoiseLite.new()
	fine.seed = 57
	fine.frequency = 0.09
	var big: Image = n.get_seamless_image(res, res, false, false, 0.15, true)
	var spl: Image = fine.get_seamless_image(res, res, false, false, 0.15, true)
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	for y in res:
		for x in res:
			var v := big.get_pixel(x, y).r
			var f := spl.get_pixel(x, y).r
			var al := clampf(1.0 - smoothstep(0.28, 0.66, v), 0.0, 1.0)   # große, weich auslaufende Rußflächen
			al = al * al * (3.0 - 2.0 * al)
			al = maxf(al, clampf((f - 0.7) * 2.2, 0.0, 1.0) * 0.55)       # Spritzer und Schlieren
			img.set_pixel(x, y, Color(1, 1, 1, al))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_c["soot_tex"] = t
	return t

static func _soot_mat(level: float) -> StandardMaterial3D:
	var key := "soot%d" % int(level * 100.0)
	if _c.has(key):
		return _c[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soot_tex()
	m.albedo_color = Color(0.02, 0.018, 0.016, level)
	m.roughness = 1.0
	m.metallic = 0.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.3, 0.3, 0.3)
	m.uv1_triplanar_sharpness = 2.0
	m.render_priority = 1
	_c[key] = m
	return m

## Rußstufe nach Lebensanteil: ab 70 % erste Spuren, unter 25 % stark verrußt. Zuverlässig auch bei Reparatur.
static func damage_look(body: Node3D, frac: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var lvl := 0.0
	if frac < 0.25:
		lvl = 0.97
	elif frac < 0.5:
		lvl = 0.82
	elif frac < 0.7:
		lvl = 0.55
	if is_equal_approx(float(body.get_meta("soot", 0.0)), lvl):
		return
	body.set_meta("soot", lvl)
	var mat: Material = null if lvl <= 0.0 else _soot_mat(lvl)
	_overlay(body, mat)

static func _overlay(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = mat
	for ch in n.get_children():
		_overlay(ch, mat)

# ---------------------------------------------------------------- Treffer, Brände, Lichter

## Schadensstufe 0..3 nach Lebensanteil (ab 70, 50 und 25 %).
static func stage(frac: float) -> int:
	return 3 if frac < 0.25 else (2 if frac < 0.5 else (1 if frac < 0.7 else 0))

## Was Schaden sichtbar macht, außer Ruß: Brände wachsen mit der Stufe und gehen bei Reparatur wieder aus, Lichter flackern
## und fallen aus, schwer Beschädigtes sackt schief ab. Reine Darstellung; nur der Winkel hängt an der Objektnummer.
static func update_stage(b: Node3D, st: int) -> void:
	var fires: Array = b.get_meta("dmg_fires", []).filter(func(f): return is_instance_valid(f))
	var want: int = [0, 1, 3, 5][st]
	while fires.size() > want:
		var f = fires.pop_back()
		f.emitting = false
		for l in f.find_children("*", "Light3D", true, false):
			(l as Light3D).visible = false
		b.get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(f):
				f.queue_free())
	while fires.size() < want:
		var k := fires.size()
		var at := Vector3(randf_range(-b.half, b.half) * 0.55, b.height * [0.6, 0.35, 0.75, 0.2, 0.5][k], randf_range(-b.half, b.half) * 0.55)
		fires.append(FX.smoke_column(b.body, Vector3(at.x, b.height * 0.9, at.z), true) if k in [0, 4] else FX.fire_burn(b.body, at))
	b.set_meta("dmg_fires", fires)
	for l in b.body.find_children("*", "Light3D", true, false):
		if fires.any(func(f): return f.is_ancestor_of(l)):
			continue
		(l as Light3D).visible = st < 3
	if b.weapon == null:
		var lean := deg_to_rad(2.2) if st == 3 else 0.0
		var dir := float(int(b.get_meta("nid", 0)) % 8) * TAU / 8.0
		var tw := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK)
		tw.tween_property(b.body, "rotation:x", cos(dir) * lean, 0.9)
		tw.tween_property(b.body, "rotation:z", sin(dir) * lean, 0.9)
		tw.tween_property(b.body, "position:y", -0.22 if st == 3 else 0.0, 0.9)

## Brocken, die bei schweren Treffern abplatzen und am Boden liegen bleiben (verschwinden nach einer Weile).
static func chunks(b: Node3D, n: int) -> void:
	if Game.fx_root == null or not b.visible:
		return
	var pal := _palette(String(b.def["faction"]))
	for i in n:
		var a := randf() * TAU
		var mi := MeshInstance3D.new()
		mi.mesh = _box_mesh()
		mi.material_override = pal[randi() % pal.size()]
		var s := randf_range(0.18, 0.5)
		mi.scale = Vector3(s * randf_range(0.8, 1.6), s * randf_range(0.4, 0.8), s)
		Game.fx_root.add_child(mi)
		var from: Vector3 = b.global_position + Vector3(cos(a) * b.half * 0.7, b.height * randf_range(0.4, 0.9), sin(a) * b.half * 0.7)
		var to: Vector3 = b.global_position + Vector3(cos(a), 0, sin(a)) * (b.half + randf_range(0.6, 3.0))
		to.y = Game.terrain.ground_y(to.x, to.z) + s * 0.15
		mi.global_position = from
		var dur := randf_range(0.55, 0.95)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position:x", to.x, dur)
		tw.tween_property(mi, "global_position:z", to.z, dur)
		tw.tween_property(mi, "global_position:y", to.y, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mi, "rotation", Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), dur)
		tw.chain().tween_interval(25.0)
		tw.chain().tween_property(mi, "scale", Vector3.ZERO, 2.0)
		tw.chain().tween_callback(mi.queue_free)
	FX.dust(b.global_position + Vector3(0, b.height * 0.5, 0), 0.8 + b.half * 0.15)

# ---------------------------------------------------------------- Einsturz

static func _mat(col: Color, rough := 0.92, metal := 0.0) -> StandardMaterial3D:
	var key := "rub%s%s" % [col.to_html(), metal]
	if _c.has(key):
		return _c[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_c[key] = m
	return m

static func _palette(faction: String) -> Array:
	match faction:
		"west":
			return [_mat(Color(0.72, 0.74, 0.77)), _mat(Color(0.45, 0.47, 0.5)), _mat(Color(0.3, 0.31, 0.33), 0.5, 0.7), _mat(Color(0.58, 0.6, 0.62))]
		"red":
			return [_mat(Color(0.5, 0.47, 0.43)), _mat(Color(0.5, 0.27, 0.2)), _mat(Color(0.36, 0.34, 0.31)), _mat(Color(0.22, 0.22, 0.23), 0.55, 0.7)]
		_:
			return [_mat(Color(0.4, 0.28, 0.16)), _mat(Color(0.55, 0.52, 0.47), 0.6, 0.5), _mat(Color(0.4, 0.2, 0.09), 0.75, 0.4), _mat(Color(0.5, 0.45, 0.3))]

static func _box_mesh() -> BoxMesh:
	if not _c.has("box"):
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		_c["box"] = b
	return _c["box"]

static func _mound_mesh() -> SphereMesh:
	if not _c.has("mound"):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.0
		s.radial_segments = 14
		s.rings = 6
		s.is_hemisphere = true
		_c["mound"] = s
	return _c["mound"]

## Zerstörung: der Bau löst sich vom Gebäude-Knoten, sackt ein und kippt leicht, Staub quillt auf,
## dann bleibt ein Trümmerhaufen in den Materialfarben der Fraktion.
static func collapse(b: Node3D) -> void:
	var body: Node3D = b.body
	if body == null or not is_instance_valid(body) or Game.fx_root == null:
		return
	var half: float = b.half
	var h: float = max(b.height, 2.0)
	var faction: String = b.def["faction"]
	var wreck := Node3D.new()
	wreck.name = "Ruine"
	Game.fx_root.add_child(wreck)
	wreck.global_transform = b.global_transform
	body.reparent(wreck, true)
	damage_look(body, 0.0)
	var dur := 1.5 + half * 0.12
	var tilt := Vector3(randf_range(-0.09, 0.09), randf_range(-0.05, 0.05), randf_range(-0.09, 0.09))
	var tw := body.create_tween().set_parallel(true)
	tw.tween_property(body, "position:y", body.position.y - h * 0.8, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "rotation", body.rotation + tilt, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "scale:y", body.scale.y * 0.55, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var p0: Vector3 = b.global_position
	for i in 4:
		var tm := wreck.get_tree().create_timer(dur * (0.15 + 0.25 * i), false)
		tm.timeout.connect(func():
			if is_instance_valid(wreck):
				FX.dust(p0 + Vector3(randf_range(-half, half) * 0.7, 0.6, randf_range(-half, half) * 0.7), half * 0.9))
	var fin := wreck.get_tree().create_timer(dur, false)
	fin.timeout.connect(func():
		if not is_instance_valid(wreck):
			return
		if is_instance_valid(body):
			body.queue_free()
		_rubble(wreck, half, h, faction)
		FX.dust(p0 + Vector3(0, 0.5, 0), half * 1.4)
		FX.scorch(p0 + Vector3(0, 0.5, 0), half * 2.7))

static func _rubble(wreck: Node3D, half: float, h: float, faction: String) -> void:
	var pal := _palette(faction)
	var soot := _soot_mat(0.6)
	var r := half * 1.0
	var mh: float = clampf(h * 0.26, 0.6, 1.8)
	var mound := MeshInstance3D.new()
	mound.mesh = _mound_mesh()
	mound.material_override = pal[0] if faction != "shadow" else pal[3]
	mound.material_overlay = soot
	mound.scale = Vector3(r, mh, r * randf_range(0.8, 1.0))
	mound.rotation.y = randf() * TAU
	wreck.add_child(mound)
	var n := 16 + int(half * 7.0)
	for i in n:
		var a := randf() * TAU
		var d := sqrt(randf()) * r
		var y := mh * (1.0 - (d / r) * (d / r))   # auf der Kuppel des Schuttkegels
		var mi := MeshInstance3D.new()
		mi.mesh = _box_mesh()
		var s := randf_range(0.25, 0.9) * clampf(half * 0.32, 0.6, 1.4)
		var long := randf() < 0.22
		mi.scale = Vector3(s * (3.2 if long else randf_range(0.8, 1.5)), s * randf_range(0.25, 0.6), s * randf_range(0.6, 1.2))
		mi.position = Vector3(cos(a) * d, y + mi.scale.y * 0.2, sin(a) * d)
		mi.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
		mi.material_override = pal[2] if long else pal[randi() % pal.size()]
		if randf() < 0.5:
			mi.material_overlay = soot
		wreck.add_child(mi)
	# verbogene Träger, die schräg aus dem Haufen ragen
	for i in 2 + int(half * 0.6):
		var a := randf() * TAU
		var d := randf_range(0.2, 0.6) * r
		var beam := MeshInstance3D.new()
		beam.mesh = _box_mesh()
		var L := randf_range(1.2, 2.4) * clampf(half * 0.35, 0.7, 1.5)
		beam.scale = Vector3(0.12, L, 0.12)
		beam.position = Vector3(cos(a) * d, mh * 0.6 + L * 0.3, sin(a) * d)
		beam.rotation = Vector3(randf_range(0.4, 0.9) * (1 if randf() < 0.5 else -1), randf() * TAU, randf_range(-0.3, 0.3))
		beam.material_override = _mat(Color(0.2, 0.2, 0.21), 0.6, 0.75)
		wreck.add_child(beam)
	FX.smoke_column(wreck, Vector3(randf_range(-0.3, 0.3) * r, mh * 0.8, randf_range(-0.3, 0.3) * r), true)
	var tw := wreck.create_tween()
	tw.tween_interval(RUBBLE_LIFE)
	tw.tween_property(wreck, "position:y", wreck.position.y - mh - 0.6, RUBBLE_SINK).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(wreck.queue_free)
