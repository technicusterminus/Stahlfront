extends RefCounted
## Baut Bäume und Sträucher: gewachsenes Astwerk aus durchgehenden Röhren und Zweige aus dem Atlas
## models/vegetation/zweige_albedo.png (erzeugt von tools/blender/make_foliage.py).
## Eigener Zufall je Art, damit Standorte und Spielablauf unberührt bleiben.

const ATLAS := preload("res://models/vegetation/zweige_albedo.png")
const ATLAS_N := preload("res://models/vegetation/zweige_normal.png")
const CELLS := {"spruce": 0, "pine": 1, "oak": 2, "birch": 3, "willow": 4, "mangrove": 5, "palm": 6, "shrub": 7}
const SWAY := 5.5
const WIND := 0.13
## Rindenfarbe, Birkenanteil, Moos, Relief
const BARK := {
	"spruce": [Color(1.25, 1.05, 0.95), 0.0, 0.45, 1.0],
	"pine": [Color(2.3, 1.55, 1.05), 0.0, 0.15, 1.2],
	"oak": [Color(1.75, 1.6, 1.4), 0.0, 0.75, 1.3],
	"willow": [Color(1.8, 1.65, 1.35), 0.0, 0.7, 1.2],
	"birch": [Color(1.5, 1.4, 1.3), 1.0, 0.25, 0.5],
	"snag": [Color(2.5, 2.4, 2.2), 0.0, 0.2, 0.9],
	"mangrove": [Color(1.9, 1.75, 1.55), 0.0, 0.5, 0.8],
	"palm": [Color(2.2, 2.0, 1.7), 0.0, 0.1, 0.8],
}

## Endmaß (Breite, Höhe): Kronen dürfen nicht mehr Einheiten verdecken als nötig.
const FIT := {
	"spruce": Vector2(0.97, 0.92), "pine": Vector2(0.87, 0.81), "oak": Vector2(0.79, 0.74), "willow": Vector2(0.87, 0.88),
	"birch": Vector2(0.70, 0.88), "snag": Vector2(1.0, 0.96), "mangrove": Vector2(0.84, 0.69), "palm": Vector2(1.0, 0.91),
}

static var _bark := {}

var rng := RandomNumberGenerator.new()
# Holz: zuerst Stamm und Hauptäste, danach feine Zweige (fehlen im Fernbild)
var w_pos := PackedVector3Array()
var w_nrm := PackedVector3Array()
var w_tan := PackedFloat32Array()
var w_uv := PackedVector2Array()
var w_main := PackedInt32Array()
var w_fine := PackedInt32Array()
# Laub: full = alle Zweige, coarse = wenige große Zweige für die Ferne
var l_pos := PackedVector3Array()
var l_nrm := PackedVector3Array()
var l_tan := PackedFloat32Array()
var l_uv := PackedVector2Array()
var l_uv2 := PackedVector2Array()
var l_full := PackedInt32Array()
var l_far := PackedInt32Array()
var center := Vector3.ZERO
var extent := Vector3.ONE
var cell := 0

static func leaf_material(occ := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tree_leaf.gdshader")
	m.set_shader_parameter("atlas", ATLAS)
	m.set_shader_parameter("atlas_n", ATLAS_N)
	m.set_shader_parameter("fog_tex", Game.fog_tex)
	m.set_shader_parameter("occ_tex", Game.occ_tex)
	m.set_shader_parameter("use_occ", occ)
	m.set_shader_parameter("sway_h", 1.6 if occ else SWAY)
	m.set_shader_parameter("wind", 0.06 if occ else WIND)
	return m

static func bark_material(family: String) -> ShaderMaterial:
	if _bark.has(family):
		_bark[family].set_shader_parameter("fog_tex", Game.fog_tex)
		return _bark[family]
	var look: Array = BARK[family]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tree_bark.gdshader")
	m.set_shader_parameter("bark", load("res://models/resources/bio_bark_albedo.png"))
	m.set_shader_parameter("bark_n", load("res://models/resources/bio_bark_normal.png"))
	m.set_shader_parameter("fog_tex", Game.fog_tex)
	m.set_shader_parameter("tint", Vector3(look[0].r, look[0].g, look[0].b))
	m.set_shader_parameter("birch", look[1])
	m.set_shader_parameter("moss", look[2])
	m.set_shader_parameter("relief", look[3])
	m.set_shader_parameter("wind", WIND)
	m.set_shader_parameter("sway_h", SWAY)
	_bark[family] = m
	return m

## [Holz, Laub]; Laub ist null bei toten Bäumen.
static func tree(family: String, variant := 0) -> Array:
	var b = new()
	b.rng.seed = family.hash() + variant * 7919
	b.cell = CELLS.get(family, 0)
	b.call("_grow_" + family)
	var fit := Vector3(FIT[family].x, FIT[family].y, FIT[family].x)
	for i in b.w_pos.size():
		b.w_pos[i] *= fit
	for i in b.l_pos.size():
		b.l_pos[i] *= fit
	return [b._wood_mesh(), b._leaf_mesh()]

static func shrub(variant := 0) -> ArrayMesh:
	var b = new()
	b.rng.seed = 5501 + variant
	b.cell = CELLS.shrub
	b.center = Vector3(0, 0.25, 0)
	b.extent = Vector3(0.8, 0.95, 0.8)
	for i in 20:
		var yaw: float = i * 2.39996 + b.rng.randf_range(-0.3, 0.3)
		var tilt: float = 0.25 + 0.95 * float(i % 4) / 3.0
		var dir := Vector3(cos(yaw) * tilt, 1.0, sin(yaw) * tilt).normalized()
		var root := Vector3(cos(yaw), 0, sin(yaw)) * 0.10 - Vector3(0, 0.08, 0)
		var size: float = b.rng.randf_range(0.85, 1.15)
		b._card(root, dir, size, size * 0.95, b.rng.randf_range(-0.6, 0.6), 0.10, i % 3 != 2)
	return b._leaf_mesh()

# ---------------------------------------------------------------- Arten

func _grow_spruce() -> void:
	var h := rng.randf_range(6.9, 7.7)
	var trunk := _path(Vector3(0, -0.45, 0), Vector3.UP, h + 0.45, 7, 0.025, 0.0)
	_tube(trunk, 0.21, 0.015, 8, true)
	_roots(0.21, 5)
	center = Vector3(0, h * 0.42, 0)
	extent = Vector3(1.7, h * 0.6, 1.7)
	var y := 0.75
	var turn := 0.0
	while y < h - 0.3:
		var t := (y - 0.75) / (h - 0.75)
		var count := 6 if t < 0.6 else 5
		for j in count:
			var yaw := turn + j * TAU / count + rng.randf_range(-0.22, 0.22)
			var length := lerpf(1.85, 0.34, pow(t, 0.85)) * rng.randf_range(0.66, 1.16)
			var out := Vector3(cos(yaw), 0, sin(yaw))
			var root := _on(trunk, (y + 0.45) / (h + 0.45)) + Vector3(0, rng.randf_range(-0.22, 0.22), 0)
			# Untere Äste hängen, obere streben nach oben.
			var dir := (out + Vector3.UP * (lerpf(-0.36, 0.55, t) + rng.randf_range(-0.14, 0.14))).normalized()
			if t < 0.75:
				_tube(_path(root, dir, length * 0.7, 2, 0.02, 0.05), 0.030 * (1.1 - t), 0.008, 3, false)
			_card(root, dir, length, maxf(length * 0.74, 0.40), rng.randf_range(-0.55, 0.55), -0.12, j % 2 == 0, 1.7)
			if t < 0.7:
				for s in [-1.0, 1.0]:
					var side := out.rotated(Vector3.UP, s * 0.62) + Vector3.UP * rng.randf_range(-0.42, 0.02)
					_card(root + dir * length * 0.30, side.normalized(), length * 0.62, length * 0.50, s * 0.5, -0.08, false)
		turn += 0.83
		y += lerpf(0.42, 0.17, t)
	for j in 3:
		var yaw := j * TAU / 3.0
		_card(Vector3(trunk[-1].x, h - 0.62, trunk[-1].z), (Vector3.UP * 3.0 + Vector3(cos(yaw), 0, sin(yaw))).normalized(), 0.62, 0.30, yaw, 0.0, true)

func _grow_pine() -> void:
	var h := rng.randf_range(6.2, 7.0)
	var trunk := _path(Vector3(0, -0.45, 0), Vector3(0.05, 1, -0.03).normalized(), h + 0.3, 7, 0.09, 0.0)
	_tube(trunk, 0.22, 0.05, 8, true)
	_roots(0.22, 4)
	center = Vector3(trunk[-2].x, h * 0.74, trunk[-2].z)
	extent = Vector3(1.9, h * 0.34, 1.9)
	# Ungleichmäßige Astquirle mit breiterem Schirm und schmalen Totästen unten.
	for j in 16:
		var t := 0.42 + 0.55 * j / 15.0
		var yaw := j * 2.39996 + rng.randf_range(-0.3, 0.3)
		var length := rng.randf_range(1.18, 1.92) * (1.0 - 0.55 * pow((t - 0.42) / 0.55, 2.0)) * (0.55 if j < 2 else 1.0)
		var out := Vector3(cos(yaw), rng.randf_range(0.05, 0.35), sin(yaw)).normalized()
		var limb := _path(_on(trunk, t), out, length, 4, 0.10, 0.30)
		_tube(limb, 0.065 * (1.25 - t * 0.6), 0.018, 5, true)
		if j<2:
			continue
		for q in [0.42, 0.72, 1.0]:
			var at := _on(limb, q)
			var side := rng.randf_range(-0.9, 0.9)
			var along := (limb[-1] - limb[0]).normalized()
			_tuft(at, (along.rotated(Vector3.UP, side) + Vector3.UP * 0.42).normalized(), 0.94, 3, 1.05)
	_tuft(trunk[-1] - Vector3(0, 0.1, 0), Vector3.UP, 0.96, 7, 1.16)

func _grow_oak() -> void:
	center = Vector3(0, 3.55, 0)
	extent = Vector3(2.25, 1.55, 2.15)
	_broadleaf(1.45, 0.36, 7, 62, 6, 0.92, 0.0)

func _grow_birch() -> void:
	center = Vector3(0.05, 4.25, 0)
	extent = Vector3(1.22, 2.05, 1.18)
	_broadleaf(2.1, 0.14, 8, 52, 5, 0.78, -0.35, 6.1)

func _grow_mangrove() -> void:
	center = Vector3(0, 2.95, 0)
	extent = Vector3(2.15, 0.95, 2.05)
	_broadleaf(1.5, 0.20, 6, 50, 6, 0.88, 0.0)
	for j in 9:
		var yaw := j * 2.39996
		var v := Vector3(cos(yaw), 0, sin(yaw))
		var reach := rng.randf_range(0.75, 1.35)
		_tube(PackedVector3Array([Vector3(0, rng.randf_range(0.85, 1.45), 0), v * reach * 0.45 + Vector3(0, 0.82, 0),
			v * reach * 0.82 + Vector3(0, 0.32, 0), v * reach - Vector3(0, 0.3, 0)]), 0.062, 0.034, 5, true)

func _grow_willow() -> void:
	center = Vector3(0, 3.5, 0)
	extent = Vector3(2.05, 1.25, 2.0)
	var ends := _broadleaf(1.55, 0.33, 6, 34, 4, 0.66, -0.9)
	# Herabhängende Ruten rings um die Krone
	for e in ends:
		var out := Vector3(e.x, 0, e.z)
		if out.length() < 0.55:
			continue
		for k in 4:
			var length: float = minf(rng.randf_range(1.5, 2.5), e.y - 0.45)
			var dir := (out.normalized().rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * 0.16 + Vector3.DOWN).normalized()
			_card(e + Vector3(rng.randf_range(-0.2, 0.2), 0.12, rng.randf_range(-0.2, 0.2)), dir, length, 0.46, rng.randf() * PI, 0.05, k < 2, 1.35)

func _grow_palm() -> void:
	var trunk := _path(Vector3(0, -0.4, 0), Vector3(0.12, 1, 0.05).normalized(), 6.0, 9, 0.03, 0.10)
	_tube(trunk, 0.20, 0.115, 8, true)
	var top: Vector3 = trunk[-1]
	center = top - Vector3(0, 0.9, 0)
	extent = Vector3(2.4, 1.7, 2.4)
	for j in 17:
		var yaw := j * 2.39996
		var lift := lerpf(-0.35, 1.5, float(j) / 16.0)
		var dir := (Vector3(cos(yaw), lift, sin(yaw))).normalized()
		_card(top, dir, rng.randf_range(2.1, 2.7), 0.88, rng.randf_range(-0.2, 0.2), -0.30, true, 1.0, 6)

func _grow_snag() -> void:
	var trunk := _path(Vector3(0, -0.45, 0), Vector3(0.06, 1, 0.04).normalized(), 5.3, 6, 0.12, 0.0)
	_tube(trunk, 0.25, 0.055, 8, true)
	_roots(0.25, 5)
	for j in 8:
		var yaw := j * 2.39996
		var t := 0.42 + j * 0.068
		var limb := _path(_on(trunk, t), Vector3(cos(yaw), rng.randf_range(0.3, 0.8), sin(yaw)).normalized(), rng.randf_range(0.5, 1.6), 4, 0.22, 0.15)
		_tube(limb, 0.075, 0.016, 5, true)
		for q in [0.5, 0.75]:
			var dir := (limb[-1] - limb[0]).normalized().rotated(Vector3.UP, rng.randf_range(-1.1, 1.1))
			_tube(_path(_on(limb, q), (dir + Vector3.UP * 0.4).normalized(), rng.randf_range(0.3, 0.75), 3, 0.2, 0.1), 0.024, 0.005, 3, false)

## Laubbaum: Stamm, Hauptäste in die Krone, Zweige zu verteilten Punkten der Kronenhülle.
func _broadleaf(split: float, thick: float, limbs: int, points: int, per_point: int, size: float, droop: float, leader := 0.0) -> PackedVector3Array:
	var top := leader if leader > 0.0 else split + extent.y * 1.35
	var trunk := _path(Vector3(0, -0.45, 0), Vector3(rng.randf_range(-0.08, 0.08), 1, rng.randf_range(-0.08, 0.08)).normalized(), top + 0.45, 6, 0.07, 0.0)
	_tube(trunk, thick, 0.03 if leader > 0.0 else thick * 0.28, 9, true)
	_roots(thick, 6)
	var paths: Array[PackedVector3Array] = [trunk]
	for j in limbs:
		var yaw := j * 2.39996 + rng.randf_range(-0.3, 0.3)
		var start := (split + 0.45) / (top + 0.45)
		start = lerpf(start, 0.86, float(j) / limbs)
		var from := _on(trunk, start)
		var lift := rng.randf_range(-0.10, 0.75)
		var goal := center + Vector3(cos(yaw) * extent.x, lift * extent.y, sin(yaw) * extent.z) * 0.72
		var limb := _path(from, (goal - from + Vector3.UP * 0.4).normalized(), from.distance_to(goal), 4, 0.13, 0.0, goal)
		_tube(limb, thick * 0.46 * (1.1 - 0.4 * float(j) / limbs), 0.022, 6, true)
		paths.append(limb)
	var ends := PackedVector3Array()
	var lobe := rng.randf() * TAU
	for i in points:
		var y := 1.0 - 1.62 * (i + 0.5) / points   # unten offen, der Stamm bleibt sichtbar
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var yaw := i * 2.39996
		var hull := rng.randf_range(0.70, 1.0) if i % 4 else rng.randf_range(0.35, 0.6)
		# Buckel und Buchten statt einer glatten Kugel
		hull *= 0.90 + 0.17 * sin(yaw * 3.0 + lobe + y * 2.5) + 0.11 * sin(yaw * 5.0 - lobe * 2.0 - y * 6.0)
		var p := center + Vector3(cos(yaw) * r * extent.x, y * extent.y, sin(yaw) * r * extent.z) * hull
		p += Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
		var near := paths[0][-1]
		var best := INF
		for path in paths:
			for q in [0.45, 0.7, 1.0]:
				var c := _on(path, q)
				# Zweige wachsen nach außen und oben, nicht zurück zum Stamm.
				var d := c.distance_to(p) + maxf(0.0, c.y - p.y)
				if d < best and c.y > split * 0.8:
					best = d
					near = c
		_tube(_path(near, (p - near).normalized(), near.distance_to(p), 2, 0.08, 0.0, p), 0.026, 0.008, 3, false)
		ends.append(p)
		var outward := ((p - center) / extent).normalized()
		_tuft(p - outward * size * 0.28, (outward + Vector3.UP * (0.25 + droop)).normalized(), size, per_point, 0.95)
	return ends

## Büschel: mehrere Zweige aus einem Punkt, gefächert um die Richtung.
func _tuft(at: Vector3, dir: Vector3, size: float, count: int, fan: float) -> void:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var turn := rng.randf() * TAU
	for k in count:
		var d := dir
		if k > 0:
			d = dir.rotated(side, fan * rng.randf_range(0.55, 1.1)).rotated(dir, turn + k * TAU / (count - 1))
		var s := size * rng.randf_range(0.78, 1.12)
		_card(at, d.normalized(), s, s, rng.randf_range(-0.9, 0.9), -0.06, k == 0, 1.75)

# ---------------------------------------------------------------- Bausteine

func _path(from: Vector3, dir: Vector3, length: float, parts: int, wobble: float, lift: float, goal := Vector3.INF) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var p := from
	var d := dir
	for i in parts:
		d = (d + Vector3(rng.randf_range(-wobble, wobble), lift / parts, rng.randf_range(-wobble, wobble))).normalized()
		if goal.is_finite():
			d = d.lerp((goal - p).normalized(), float(i + 1) / parts).normalized()
		p += d * length / parts
		out.append(p)
	if goal.is_finite():
		out[-1] = goal
	return out

func _on(path: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (path.size() - 1)
	var i := mini(int(f), path.size() - 2)
	return path[i].lerp(path[i + 1], f - i)

func _roots(thick: float, count: int) -> void:
	for k in count:
		var yaw := k * TAU / count + rng.randf_range(-0.3, 0.3)
		var v := Vector3(cos(yaw), 0, sin(yaw))
		var reach := thick * rng.randf_range(1.45, 2.0)
		_tube(PackedVector3Array([v * thick * 0.25 + Vector3(0, thick * 2.3, 0), v * thick * 0.80 + Vector3(0, thick * 0.95, 0),
			v * reach * 0.85 + Vector3(0, thick * 0.18, 0), v * reach * 1.35 - Vector3(0, 0.25, 0)]), thick * 0.55, thick * 0.20, 5, true)

func _tube(path: PackedVector3Array, r0: float, r1: float, sides: int, main: bool) -> void:
	var base := w_pos.size()
	var wraps := maxf(1.0, roundf(TAU * r0 / 0.55))
	var travelled := rng.randf()
	var dir := (path[1] - path[0]).normalized()
	var right := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	for i in path.size():
		var d := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		right = (right - d * right.dot(d)).normalized()
		var up := d.cross(right)
		var r := lerpf(r0, r1, pow(float(i) / (path.size() - 1), 0.85))
		if i > 0:
			travelled += path[i].distance_to(path[i - 1]) / 0.9
		for k in sides + 1:
			var a := TAU * k / sides
			var n := right * cos(a) + up * sin(a)
			var tangent := up * cos(a) - right * sin(a)
			w_pos.append(path[i] + n * r)
			w_nrm.append(n)
			w_tan.append_array([tangent.x, tangent.y, tangent.z, -1.0])
			w_uv.append(Vector2(wraps * k / sides, -travelled))
	var target := w_main if main else w_fine
	for i in path.size() - 1:
		for k in sides:
			var a := base + i * (sides + 1) + k
			var b := a + sides + 1
			target.append_array([a, b, a + 1, a + 1, b, b + 1])
	if main:
		w_main = target
	else:
		w_fine = target

## Ein gebogener Zweig aus dem Atlas. far = Maßstab, mit dem er allein das Fernbild trägt.
func _card(root: Vector3, dir: Vector3, length: float, width: float, roll: float, bend: float, far: bool, far_scale := 1.5, rows := 2) -> void:
	var own := rng.randf()
	_card_at(l_full, root, dir, length, width, roll, bend, own, rows)
	if far:
		_card_at(l_far, root, dir, length * lerpf(1.0, far_scale, 0.3), width * far_scale, roll, bend, own, maxi(1, rows / 2))

func _card_at(target: PackedInt32Array, root: Vector3, dir: Vector3, length: float, width: float, roll: float, bend: float, own: float, rows: int) -> void:
	var base := l_pos.size()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized().rotated(dir, roll)
	var face := side.cross(dir).normalized()
	var u0 := (cell % 4) * 0.25
	var v0 := 1.0 - (cell / 4) * 0.5
	for i in rows + 1:
		var t := float(i) / rows
		var mid := root + dir * length * t + Vector3.UP * bend * length * t * t * (1.0 if absf(dir.y) < 0.95 else 0.0)
		for s in [-1.0, 1.0]:
			var p: Vector3 = mid + side * s * width * 0.5 - face * width * 0.10
			var rel := (p - center) / extent
			l_pos.append(p)
			# Die Krone wird wie ein runder Körper beleuchtet, einzelne Zweige bleiben erkennbar.
			l_nrm.append((rel.normalized() * 0.82 + face * signf(face.dot(rel) + 0.001) * 0.18).normalized())
			l_tan.append_array([side.x, side.y, side.z, 1.0])
			l_uv.append(Vector2(u0 + 0.25 * (0.5 + s * 0.494), v0 - 0.5 * (0.006 + t * 0.988)))
			l_uv2.append(Vector2(clampf(rel.length(), 0.0, 1.0), own))
	for i in rows:
		var a := base + i * 2
		target.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])

func _wood_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = w_pos
	arrays[Mesh.ARRAY_NORMAL] = w_nrm
	arrays[Mesh.ARRAY_TANGENT] = w_tan
	arrays[Mesh.ARRAY_TEX_UV] = w_uv
	arrays[Mesh.ARRAY_INDEX] = w_main + w_fine
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.09: w_main} if not w_fine.is_empty() else {})
	return mesh

func _leaf_mesh() -> ArrayMesh:
	if l_full.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = l_pos
	arrays[Mesh.ARRAY_NORMAL] = l_nrm
	arrays[Mesh.ARRAY_TANGENT] = l_tan
	arrays[Mesh.ARRAY_TEX_UV] = l_uv
	arrays[Mesh.ARRAY_TEX_UV2] = l_uv2
	arrays[Mesh.ARRAY_INDEX] = l_full
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.19: l_far})
	return mesh
