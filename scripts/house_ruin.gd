extends RefCounted
## Bild der Kartenhäuser unter Beschuss: Ruß, kaputte Fenster, Brände, Einsturz und bleibender Schutt.
## Reine Darstellung. Lebenspunkte und freie Felder rechnet strongholds.gd.

const FX = preload("res://scripts/fx.gd")
const Wreck = preload("res://scripts/bld_wreck.gd")
const FALL_TIME := 1.7

## Ruß, zerbrochene Fenster und Brände nach Lebensanteil. Häuser werden nicht repariert: es kommt nur etwas dazu.
static func show_damage(s: Dictionary, frac: float) -> void:
	var hn = s["node"]
	if not is_instance_valid(hn):
		return
	Wreck.damage_look(hn, frac)
	for mi in hn.get_children():
		if mi is MeshInstance3D and mi.material_override is ShaderMaterial and mi.material_override.get_shader_parameter("win_fill") != null:
			var m: ShaderMaterial = mi.material_override
			m.set_shader_parameter("shot", 1.0 - frac)
	var fires: Array = s["fires"]
	var top: float = s["top"]
	while fires.size() < [0, 1, 2, 4][Wreck.stage(frac)]:
		var k := fires.size()
		var src := Node3D.new()
		hn.add_child(src)
		var at := Vector3(randf_range(-0.6, 0.6) * float(s["hx"]), top * [0.9, 0.35, 0.6, 0.85][k], float(s["hz"]) * [0.2, 0.95, -0.95, -0.2][k])
		if k == 0:
			FX.smoke_column(src, at, true)
		else:
			FX.fire_burn(src, at)
		fires.append(src)

## Einsturz mit Staub, oder sofort der Schutt (Spielstand geladen, niemand sieht hin).
static func collapse(s: Dictionary, instant: bool) -> void:
	var hn = s["node"]
	if not is_instance_valid(hn):
		return
	for f in s["fires"]:
		if is_instance_valid(f):
			f.queue_free()
	s["fires"] = []
	var ruin := _rubble(s, hn.get_parent())
	s["ruin"] = ruin
	if instant:
		hn.queue_free()
		return
	var half: float = maxf(s["hx"], s["hz"])
	var h: float = s["top"]
	var p: Vector3 = s["pos"]
	var body := Node3D.new()
	hn.add_child(body)
	var parts := Node3D.new()
	parts.name = "Structure"
	body.add_child(parts)
	for c in hn.get_children():
		if c is MeshInstance3D:
			c.reparent(parts, false)
	Wreck.damage_look(body, 0.0)
	var collapse_fx = load("res://scripts/building_collapse.gd").new()
	hn.add_child(collapse_fx)
	collapse_fx.faction = "red"
	collapse_fx.half = half
	collapse_fx.height = h
	collapse_fx.roof = h*0.68
	collapse_fx.duration = FALL_TIME
	collapse_fx.split(body)
	FX.explosion(p + Vector3(0, minf(2.0, h * 0.3), 0), 1.7,false,"",false)
	ruin.scale = Vector3(1, 0.05, 1)
	var tw := body.create_tween().set_parallel(true)
	tw.tween_property(body, "position:y", -h * 0.85, FALL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "rotation", Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)), FALL_TIME).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "scale:y", 0.55, FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 5:
		var at := p + Vector3(half * 0.8, 0.5, 0).rotated(Vector3.UP, TAU * i / 5.0)
		tw.tween_callback(func(): FX.dust(at, 3.5)).set_delay(FALL_TIME * (0.35 + 0.14 * i))
	var up := ruin.create_tween()
	up.tween_interval(FALL_TIME * 0.6)
	up.tween_property(ruin, "scale:y", 1.0, FALL_TIME * 0.4)
	var smoke := FX.smoke_column(ruin, Vector3(0, 0.6, 0), true)
	up.tween_callback(func():
		hn.queue_free()
		FX.dust(p + Vector3(0, 0.8, 0), 5.0)
		FX.scorch(p + Vector3(0, 0.5, 0), half * 2.4))
	up.tween_interval(25.0)
	up.tween_callback(func(): smoke.emitting = false)
	up.tween_interval(6.0)
	up.tween_callback(smoke.queue_free)

## Flacher Schutt, der liegen bleibt: Mauerstümpfe, Ziegel, Balken. Niedrig genug, dass Fahrzeuge darüberfahren.
static func _rubble(s: Dictionary, parent: Node3D) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(s["pos"].x) * 731.0 + absf(s["pos"].z) * 197.0)
	var mats := [Game.resource_material("bio_rubble", Color(1.0, 0.95, 0.9), 0.95, 0.25, 0.0, 0.0, false),
		Game.resource_material("bio_brick", Color(1.0, 0.86, 0.78), 0.95, 0.35, 0.0, 0.0, false),
		Game.resource_material("bio_concrete", Color(0.85, 0.82, 0.78), 0.95, 0.3, 0.0, 0.0, false),
		Game.fog_material(Color(0.13, 0.095, 0.07), 0.95, 0.0)]
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = s["pos"]
	root.rotation.y = s["yaw"]
	var hx: float = s["hx"]
	var hz: float = s["hz"]
	var put := func(x: float, z: float, size: Vector3, mat: Material, rot: Vector3, lift: float) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = Wreck._box_mesh()
		mi.material_override = mat
		mi.scale = size
		mi.rotation = rot
		root.add_child(mi)
		var w: Vector3 = root.global_transform * Vector3(x, 0, z)
		mi.position = Vector3(x, Game.terrain.height_at(w.x, w.z) - s["pos"].y + lift, z)
	# Schutthaufen in der Mitte, nach außen flacher
	for i in 46:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf())
		var k := rng.randf_range(0.35, 1.15)
		put.call(cos(a) * d * hx * 1.35, sin(a) * d * hz * 1.35, Vector3(k * rng.randf_range(0.9, 1.7), k * 0.5, k),
			mats[rng.randi() % 3], Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)), 0.12 + 0.45 * (1.0 - d))
	# Mauerstümpfe an den Kanten
	for i in 9:
		var along := rng.randf_range(-0.9, 0.9)
		var side := 1.0 if i % 2 == 0 else -1.0
		var long := rng.randf_range(0.8, 1.9)
		var hgt := rng.randf_range(0.35, 0.95)
		if i < 5:
			put.call(along * hx, side * hz, Vector3(long, hgt, 0.32), mats[1], Vector3.ZERO, hgt * 0.4)
		else:
			put.call(side * hx, along * hz, Vector3(0.32, hgt, long), mats[1], Vector3.ZERO, hgt * 0.4)
	# verkohlte Dachbalken
	for i in 7:
		put.call(rng.randf_range(-0.7, 0.7) * hx, rng.randf_range(-0.7, 0.7) * hz, Vector3(0.16, 0.16, rng.randf_range(1.8, 3.4)),
			mats[3], Vector3(rng.randf_range(-0.22, 0.22), rng.randf() * TAU, 0), 0.6)
	return root
