extends RefCounted
## Sichtbare Upgrades: kleine Anbauteile am Modell. Reine Anzeige, die Spiellogik merkt davon nichts.
## unit.gd ruft show_on auf, sobald sich die Zahl der Upgrades geändert hat (auch nach dem Laden eines Spielstands).
##   mehr Leben (Fahrzeug)  Panzerschürzen, bei der Roten Allianz einzelne Ziegel
##   mehr Leben (Infanterie) Brustplatte        mehr Schaden  farbiger Mündungsring, bei Infanterie Munitionspack
##   stärkerer Schild       leuchtender Kopf     mehr Tempo    zwei Auspuffrohre mit Glut

const COLORS := {
	"red_up_ammo": Color(0.95, 0.75, 0.2), "red_up_shell": Color(0.95, 0.8, 0.35), "red_up_napalm": Color(1.0, 0.45, 0.1),
	"shadow_up_ap": Color(0.9, 0.7, 0.3), "shadow_up_rocket": Color(0.95, 0.25, 0.15), "shadow_up_toxin": Color(0.4, 1.0, 0.25),
	"west_up_laser": Color(0.3, 0.95, 1.0), "shadow_up_wing": Color(0.85, 0.5, 0.2),
}
const GLOW := ["red_up_napalm", "shadow_up_toxin", "west_up_laser", "shadow_up_rocket"]

static var _mats := {}
static var _meshes := {}

static func show_on(u) -> void:
	var mount: Node3D = u.model.get("hull_motion",u.body)
	for id in u.upgrades:
		var holder := "Up_" + String(id)
		if mount.has_node(holder):
			continue
		var n := Node3D.new()
		n.name = holder
		mount.add_child(n)
		var up: Dictionary = u.Upgrades.LIST[id]
		if u.is_vehicle:
			if up.has("hp") and not u.flying:
				_plates(u, n, String(up["faction"]) == "red")
			if up.has("shield"):
				_emitter(u, n)
			if up.has("speed"):
				_pipes(u, n)
			if up.has("dmg"):
				_collar(u, id)
		elif up.has("hp"):
			_on_bone(u, "chest", id, Vector3(0.36, 0.34, 0.3), Vector3(0, 0.12, 0.02), _mat(Color(0.2, 0.23, 0.28), 0.0, 0.5))
		elif up.has("dmg"):
			_on_bone(u, "chest", id, Vector3(0.24, 0.2, 0.14), Vector3(0, 0.02, -0.22), _mat(COLORS.get(id, Color(0.9, 0.7, 0.3)), 0.35))

# ---------------------------------------------------------------- Teile

static func _mat(col: Color, glow := 0.0, metal := 0.3) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [col.to_html(), glow, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.6
		m.metallic = metal
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]

static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := str(size.snapped(Vector3.ONE * 0.01))
	if not _meshes.has(key):
		var b := BoxMesh.new()
		b.size = size
		_meshes[key] = b
	return _meshes[key]

static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Ausmaße des Rumpfs ohne Turm (sonst zählt das Rohr mit), in den Maßen des Modells.
static func _hull(u) -> AABB:
	var mount: Node3D = u.model.get("hull_motion",u.body)
	var box := AABB()
	var first := true
	for mi in mount.find_children("*", "MeshInstance3D", true, false):
		if u.turret != null and (mi == u.turret or u.turret.is_ancestor_of(mi)):
			continue
		if String(mi.get_parent().name).begins_with("Up_"):
			continue
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != mount and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = t * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

static func _plates(u, n: Node3D, bricks: bool) -> void:
	var h := _hull(u)
	var count := 6 if bricks else 3
	var span: float = h.size.z * 0.72
	# Höhen nach der Breite, nicht nach der Höhe: Antennen machen das Modell rechnerisch zu hoch
	var tall: float = h.size.x * 0.17
	var at_y: float = h.position.y + h.size.x * 0.27
	var col := _mat(Color(0.34, 0.31, 0.24) if bricks else Color(0.36, 0.41, 0.47), 0.0, 0.5)
	var len: float = span / count - 0.08
	var mid: Vector3 = h.get_center()
	for side in [-1.0, 1.0]:
		for i in count:
			var z: float = mid.z - span * 0.5 + (i + 0.5) * span / count
			_part(n, _box_mesh(Vector3(0.16, tall, len)), col, Vector3(mid.x + side * (h.size.x * 0.5 - 0.02), at_y, z))
	# Bugplatten
	for i in count / 2 + 1:
		var w: float = h.size.x * 0.75 / (count / 2 + 1)
		_part(n, _box_mesh(Vector3(w - 0.08, tall * 0.7, 0.12)), col,
			Vector3(mid.x - h.size.x * 0.375 + (i + 0.5) * w, at_y - tall * 0.1, h.end.z - 0.06), Vector3(-0.35, 0, 0))

static func _emitter(u, n: Node3D) -> void:
	var h := _hull(u)
	var base := Vector3(h.get_center().x + h.size.x * 0.28, h.position.y + h.size.x * 0.36, h.position.z + h.size.z * 0.12)
	_part(n, _box_mesh(Vector3(0.1, 0.8, 0.1)), _mat(Color(0.3, 0.33, 0.38), 0.0, 0.6), base + Vector3(0, 0.25, 0))
	if not _meshes.has("orb"):
		var s := SphereMesh.new()
		s.radius = 0.15
		s.height = 0.3
		s.radial_segments = 12
		s.rings = 6
		_meshes["orb"] = s
	_part(n, _meshes["orb"], _mat(Color(0.25, 0.65, 0.9), 0.9), base + Vector3(0, 0.72, 0))

static func _pipes(u, n: Node3D) -> void:
	var h := _hull(u)
	if not _meshes.has("pipe"):
		var c := CylinderMesh.new()
		c.top_radius = 0.13
		c.bottom_radius = 0.13
		c.height = 0.9
		c.radial_segments = 8
		_meshes["pipe"] = c
		var t := CylinderMesh.new()
		t.top_radius = 0.11
		t.bottom_radius = 0.11
		t.height = 0.06
		t.radial_segments = 8
		_meshes["pipe_tip"] = t
	for side in [-1.0, 1.0]:
		var p := Vector3(h.get_center().x + side * h.size.x * 0.3, h.position.y + h.size.x * 0.36, h.position.z + 0.1)
		var mi := _part(n, _meshes["pipe"], _mat(Color(0.28, 0.26, 0.24), 0.0, 0.8), p, Vector3(-0.5, 0, 0))
		_part(mi, _meshes["pipe_tip"], _mat(Color(1.0, 0.5, 0.15), 1.0), Vector3(0, 0.45, 0))

## Farbiger Ring hinter der Mündung; er dreht mit dem Turm. Mehrere Upgrades sitzen hintereinander.
static func _collar(u, id: String) -> void:
	var root: Node3D = u.turret if u.turret != null else u.body
	if not _meshes.has("collar"):
		var c := CylinderMesh.new()
		c.top_radius = 0.16
		c.bottom_radius = 0.16
		c.height = 0.3
		c.radial_segments = 10
		_meshes["collar"] = c
	var count := 0
	for ch in root.get_children():
		if String(ch.name).begins_with("Ring_"):
			count += 1
	var mi := _part(root, _meshes["collar"], _mat(COLORS.get(id, Color(0.9, 0.8, 0.4)), 0.7 if GLOW.has(id) else 0.15, 0.6),
		u.muzzle_local - Vector3(0, 0, 0.3 + 0.4 * count), Vector3(PI * 0.5, 0, 0))
	mi.name = "Ring_" + id

## Teil an einem Knochen, damit es mit der Figur läuft; ohne Skelett fest am Körper.
static func _on_bone(u, bone: String, id: String, size: Vector3, off: Vector3, mat: Material) -> void:
	var sk: Skeleton3D = null
	for s in u.body.find_children("*", "Skeleton3D", true, false):
		if s.find_bone(bone) >= 0:
			sk = s
			break
	if sk == null:
		_part(u.body.get_node("Up_" + id), _box_mesh(size), mat, Vector3(0, 1.3, 0) + off)
		return
	var at := BoneAttachment3D.new()
	at.name = "Bone_" + id
	sk.add_child(at)
	at.bone_name = bone
	_part(at, _box_mesh(size), mat, off)
