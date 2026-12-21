extends Node3D
## Echte Kettenglieder für alle Kettenfahrzeuge ohne eigenes Gliedermodell (der Falke hat tracked_visual.gd).
## Ablauf:
##  1. Kettenoberfläche im Modell finden: GLB-Material "Rubber…", sonst Dreiecke der dunklen Rumpfoberfläche im untersten
##     Bereich und in den äußeren Bändern (abgetrennt), bei Code-Modellen die mit meta "track" markierten Kästen.
##  2. Daraus je Seite die Schleife bestimmen (Breite, Höhe = Raddurchmesser, Länge) und die starre Kette ausblenden.
##  3. Glieder (Platte mit Greifsteg und Führungszähnen) als MultiMesh entlang Oberlauf, vorderem Bogen, Unterlauf und
##     hinterem Bogen setzen; innen ein dunkler Kern. Die Glieder wandern mit der gefahrenen Strecke, in Kurven gegenläufig.

const PITCH := 0.2        # Gliedlänge in Metern (Modellmaßstab)
const Suspension = preload("res://scripts/track_suspension.gd")
var springs: Array[Suspension] = []

static var _link_mesh: ArrayMesh
static var _link_mat: StandardMaterial3D
static var _core_mat: StandardMaterial3D

var _sides: Array = []    # je Seite: {mm, n, L, R, zr, zf, yc, loop}
var _phase := [0.0, 0.0]
var half_w := 1.2
var belt_w := 0.5
var _last_yaw := 0.0
var _yaw_init := false
var _tick := 0.0
var damage_stage := 0
var damage_side := 1

func set_damage(stage: int,side: int) -> void:
	damage_stage = stage
	damage_side = side
	for i in _sides.size():
		_place(i)

func setup(root: Node3D,sprung := false) -> bool:
	var pts: Array = []   # Eckpunkte der Kettenoberfläche im Raum des Modells
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var hits: Array = []
		if mi.has_meta("track"):
			for si in mi.mesh.get_surface_count():
				hits.append(si)
		else:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(si)
				if m != null and String(m.resource_name).to_lower().begins_with("rubber"):
					hits.append(si)
			if hits.is_empty():
				var split := _split_dark(mi)
				if split >= 0:
					hits.append(split)
		if hits.is_empty():
			continue
		var xf := _to_root(mi, root)
		var drop: Array = hits.duplicate()
		for si in hits:
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				for i in idx:
					pts.append(xf * verts[i])
			else:
				for v in verts:
					pts.append(xf * v)
		# alte, starre Kette entfernen: Code-Kasten ausblenden, bei GLB die Oberflächen aus dem Netz nehmen
		if mi.has_meta("track"):
			mi.visible = false
		else:
			_drop_surfaces(mi, drop)

	if pts.size() < 12:
		return false
	var xmin := INF
	var xmax := -INF
	for p in pts:
		xmin = min(xmin, p.x)
		xmax = max(xmax, p.x)
	var xc := (xmin + xmax) * 0.5
	for side in 2:
		var b_min := Vector3(INF, INF, INF)
		var b_max := Vector3(-INF, -INF, -INF)
		for p in pts:
			if (p.x < xc) == (side == 0):
				b_min = b_min.min(p)
				b_max = b_max.max(p)
		if b_max.x - b_min.x < 0.1 or b_max.z - b_min.z < 1.0:
			return false
		_build_side(b_min, b_max, sprung)
	half_w = max(0.6, (xmax - xmin) * 0.5 - belt_w * 0.5)
	_extract_wheels(root)
	_add_hubs(sprung)
	return true

func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _drop_surfaces(mi: MeshInstance3D, drop: Array) -> void:
	var src: Mesh = mi.mesh
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		if si in drop:
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(si))
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
	mi.mesh = out

## Ein Glied: Platte quer zur Fahrtrichtung, Greifsteg außen, zwei Führungszähne innen. Breite 1 (wird skaliert).
static func _link() -> ArrayMesh:
	if _link_mesh != null:
		return _link_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plate := BoxMesh.new()
	plate.size = Vector3(1.0, 0.045, PITCH * 0.86)
	st.append_from(plate, 0, Transform3D(Basis(), Vector3(0, 0.0, 0)))
	var grouser := BoxMesh.new()
	grouser.size = Vector3(0.96, 0.04, 0.045)
	st.append_from(grouser, 0, Transform3D(Basis(), Vector3(0, 0.04, -PITCH * 0.18)))
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.08, 0.06, PITCH * 0.4)
	st.append_from(tooth, 0, Transform3D(Basis(), Vector3(-0.18, -0.05, 0)))
	st.append_from(tooth, 0, Transform3D(Basis(), Vector3(0.18, -0.05, 0)))
	_link_mesh = st.commit()
	_link_mat = StandardMaterial3D.new()
	_link_mat.albedo_color = Color(0.2, 0.19, 0.18)
	_link_mat.metallic = 0.65
	_link_mat.roughness = 0.55
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.06, 0.06, 0.06)
	_core_mat.roughness = 0.9
	return _link_mesh

func _build_side(b_min: Vector3, b_max: Vector3, sprung: bool) -> void:
	var w := b_max.x - b_min.x
	belt_w = w
	var R := clampf((b_max.y - b_min.y) * 0.5, 0.18, 0.7)
	# Die Greifstege stehen 6 cm über die Gliedmitte hinaus.
	var yc := (0.06 if sprung else b_min.y) + R
	var zr := b_min.z + R
	var zf := b_max.z - R
	var L := maxf(zf - zr, 0.2)
	var loop := 2.0 * L + 2.0 * PI * R
	var n := int(round(loop / PITCH))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _link()
	mm.instance_count = n
	var view := MultiMeshInstance3D.new()
	view.multimesh = mm
	view.material_override = _link_mat
	view.position = Vector3((b_min.x + b_max.x) * 0.5, 0, 0)
	view.scale = Vector3(w, 1, 1)
	add_child(view)
	# dunkler Kern innerhalb der Schleife, schmaler als die Kette (Laufrollen bleiben sichtbar)
	var core := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(w * 0.55, 2.0 * R * 0.82, L + R * 1.2)
	if sprung:
		cb.size.y -= Suspension.COMPRESSION
	core.mesh = cb
	core.material_override = _core_mat
	core.position = Vector3((b_min.x + b_max.x) * 0.5, yc, (zr + zf) * 0.5)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	_sides.append({"mm": mm, "n": n, "L": L, "R": R, "zr": zr, "zf": zf, "yc": yc, "loop": loop, "x0": b_min.x, "x1": b_max.x})
	_place(_sides.size() - 1)

## Lage eines Punktes auf der Schleife: Oberlauf hinten→vorn, vorderer Bogen abwärts, Unterlauf vorn→hinten, hinterer Bogen.
func _at(sd: Dictionary, s: float) -> Transform3D:
	var L: float = sd["L"]
	var R: float = sd["R"]
	var yc: float = sd["yc"]
	var zr: float = sd["zr"]
	var zf: float = sd["zf"]
	s = fposmod(s, sd["loop"])
	var pos: Vector3
	var up: Vector3
	var tg: Vector3
	if s < L:
		pos = Vector3(0, yc + R, zr + s)
		up = Vector3.UP
		tg = Vector3(0, 0, 1)
	elif s < L + PI * R:
		var a := (s - L) / R
		pos = Vector3(0, yc + R * cos(a), zf + R * sin(a))
		up = Vector3(0, cos(a), sin(a))
		tg = Vector3(0, -sin(a), cos(a))
	elif s < 2.0 * L + PI * R:
		var t := s - L - PI * R
		pos = Vector3(0, yc - R, zf - t)
		up = Vector3.DOWN
		tg = Vector3(0, 0, -1)
	else:
		var a2 := (s - 2.0 * L - PI * R) / R
		pos = Vector3(0, yc - R * cos(a2), zr - R * sin(a2))
		up = Vector3(0, -cos(a2), -sin(a2))
		tg = Vector3(0, sin(a2), -cos(a2))
	return Transform3D(Basis(up.cross(tg), up, tg), pos)

func _place(i: int) -> void:
	var sd: Dictionary = _sides[i]
	var mm: MultiMesh = sd["mm"]
	var step: float = float(sd["loop"]) / float(sd["n"])
	for k in sd["n"]:
		var link := _at(sd,_phase[i]+k*step)
		var z := link.origin.z
		var upper: bool = link.origin.y>sd.yc
		if damage_stage>0 and damage_side==i:
			link = preload("res://scripts/track_wear.gd").displaced(link,i,damage_stage,sd.zf,sd.yc+sd.R,belt_w,belt_w)
		if not springs.is_empty():
			link = springs[i].bend(link,z,upper)
		mm.set_instance_transform(k,link)

## Zerlegt die dunkle Rumpfoberfläche eines GLB: Dreiecke im untersten Bereich und in den äußeren Bändern bilden eine
## eigene Oberfläche (die Kette). Gibt deren Index zurück oder -1.
func _split_dark(mi: MeshInstance3D) -> int:
	var src: Mesh = mi.mesh
	var dark := -1
	for si in src.get_surface_count():
		var m: Material = src.surface_get_material(si)
		if m != null:
			var nm := String(m.resource_name).to_lower()
			if nm.begins_with("dark") and nm.ends_with("_hull"):
				dark = si
				break
	if dark < 0:
		return -1
	var arr: Array = src.surface_get_arrays(dark)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		idx = arr[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		for i in verts.size():
			idx.append(i)
	var all_min := Vector3(INF, INF, INF)
	var all_max := Vector3(-INF, -INF, -INF)
	for si in src.get_surface_count():
		for v in src.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
			all_min = all_min.min(v)
			all_max = all_max.max(v)
	var xc := (all_min.x + all_max.x) * 0.5
	var hw := (all_max.x - all_min.x) * 0.5
	var band := clampf(hw * 0.38, 0.3, 0.8)
	var ylim := all_min.y + clampf((all_max.y - all_min.y) * 0.42, 0.5, 1.05)
	var keep := PackedInt32Array()
	var track := PackedInt32Array()
	for t in range(0, idx.size() - 2, 3):
		var c: Vector3 = (verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0
		if c.y < ylim and abs(c.x - xc) > hw - band:
			track.append_array([idx[t], idx[t + 1], idx[t + 2]])
		else:
			keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
	if track.size() < 36:
		return -1
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var a: Array = src.surface_get_arrays(si)
		if si == dark:
			a = a.duplicate()
			a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
	var a2: Array = src.surface_get_arrays(dark).duplicate()
	a2[Mesh.ARRAY_INDEX] = track
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	var ti := out.get_surface_count() - 1
	out.surface_set_material(ti, src.surface_get_material(dark))
	mi.mesh = out
	return ti

## metres: Weg dieses Bildes im Modellmaßstab, yaw: Fahrtrichtung. Glieder nur nahe der Kamera neu setzen.
func advance(metres: float, yaw: float, delta := 0.016, near_camera := true, terrain = null) -> void:
	if not _yaw_init:
		_last_yaw = yaw
		_yaw_init = true
	var dyaw := wrapf(yaw - _last_yaw, -PI, PI)
	_last_yaw = yaw
	var turn := dyaw * half_w
	if damage_stage!=2 or damage_side!=0:
		_phase[0] += metres + turn
	if damage_stage!=2 or damage_side!=1:
		_phase[1] += metres - turn
	_tick += delta
	if not near_camera or _tick<1.0/30.0:
		return
	var moved := absf(metres)>0.0001 or absf(turn)>0.0001
	var redraw := false
	for i in _sides.size():
		if damage_stage==2 and damage_side==i:
			continue
		var flex := false
		if terrain!=null and not springs.is_empty():
			flex = springs[i].step(global_transform,terrain,_tick)
		if moved or flex:
			_place(i)
			redraw = true
	_tick = 0.0
	if redraw:
		_spin_wheels()

# ---------------------------------------------------------------- Laufrollen

var _wheels: Array = []   # [Node3D, Seite, Radius]

## Rollen im Kettenbereich aus dem Rumpf lösen: zusammenhängende, runde Teile (Breite ≈ Höhe in der Seitenansicht)
## werden zu eigenen Knoten mit Drehpunkt in ihrer Mitte und drehen sich dann mit der Kette.
func _extract_wheels(root: Node3D) -> void:
	if _sides.size() < 2:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.get_parent() == self or self.is_ancestor_of(mi):
			continue
		var xf := _to_root(mi, root)
		var src: Mesh = mi.mesh
		var changed := false
		var out := ArrayMesh.new()
		for si in src.get_surface_count():
			var arr: Array = src.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx := PackedInt32Array()
			if arr[Mesh.ARRAY_INDEX] != null:
				idx = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				for i in verts.size():
					idx.append(i)
			# Dreiecke im Kettenbereich einer Seite
			var cand: Array = []
			for t in range(0, idx.size() - 2, 3):
				var c: Vector3 = xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
				for sd in _sides:
					if c.x >= sd["x0"] - 0.12 and c.x <= sd["x1"] + 0.12 and c.y < sd["yc"] + sd["R"] * 1.05 and c.z > sd["zr"] - sd["R"] * 1.1 and c.z < sd["zf"] + sd["R"] * 1.1:
						cand.append(t)
						break
			if cand.is_empty():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
				continue
			# zusammenhängende Teile über gemeinsame Eckpunkte (gerundete Lage)
			var parent := {}
			var key_of := func(v: Vector3) -> String:
				return "%d_%d_%d" % [roundi(v.x * 200.0), roundi(v.y * 200.0), roundi(v.z * 200.0)]
			var find := func(k: String) -> String:
				var r: String = k
				while parent.get(r, r) != r:
					r = parent[r]
				return r
			for t in cand:
				var k0: String = key_of.call(verts[idx[t]])
				var k1: String = key_of.call(verts[idx[t + 1]])
				var k2: String = key_of.call(verts[idx[t + 2]])
				for k in [k0, k1, k2]:
					if not parent.has(k):
						parent[k] = k
				var r0: String = find.call(k0)
				parent[find.call(k1)] = r0
				parent[find.call(k2)] = r0
			var groups := {}
			for t in cand:
				var g: String = find.call(key_of.call(verts[idx[t]]))
				if not groups.has(g):
					groups[g] = []
				groups[g].append(t)
			var taken := {}
			for g in groups:
				var tris: Array = groups[g]
				var bmin := Vector3(INF, INF, INF)
				var bmax := Vector3(-INF, -INF, -INF)
				for t in tris:
					for j in 3:
						var p: Vector3 = xf * verts[idx[t + j]]
						bmin = bmin.min(p)
						bmax = bmax.max(p)
				var sz := bmax - bmin
				var dia: float = max(sz.y, sz.z)
				if tris.size() < 8 or dia < 0.2 or dia > 1.6 or abs(sz.y - sz.z) > dia * 0.3 or sz.x > dia * 1.2:
					continue
				# eigene Rolle: Eckpunkte relativ zur Mitte
				var ctr := (bmin + bmax) * 0.5
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var nrm = arr[Mesh.ARRAY_NORMAL]
				for t in tris:
					for j in 3:
						var vi: int = idx[t + j]
						if nrm != null and (nrm as PackedVector3Array).size() > vi:
							st.set_normal((xf.basis * (nrm as PackedVector3Array)[vi]).normalized())
						st.add_vertex(xf * verts[vi] - ctr)
					taken[t] = true
				var wm := st.commit()
				wm.surface_set_material(0, src.surface_get_material(si))
				var pivot := Node3D.new()
				pivot.position = ctr
				add_child(pivot)
				var wmi := MeshInstance3D.new()
				wmi.mesh = wm
				pivot.add_child(wmi)
				_wheels.append([pivot, 0 if ctr.x < (_sides[0]["x1"] + _sides[1]["x0"]) * 0.5 else 1, max(dia * 0.5, 0.1)])
			if taken.is_empty():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
				continue
			changed = true
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				if not taken.has(t):
					keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			if keep.size() > 0:
				var a2 := arr.duplicate()
				a2[Mesh.ARRAY_INDEX] = keep
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
				out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(si))
		if changed:
			mi.mesh = out

func _spin_wheels() -> void:
	for w in _wheels:
		var pv: Node3D = w[0]
		if is_instance_valid(pv):
			pv.rotation.x = _phase[w[1]] / float(w[2])
			if not springs.is_empty():
				pv.position.y = w[3]+springs[w[1]].travel[w[4]]
	for hub in _hubs:
		var mm: MultiMesh = hub[0]
		var angle: float = _phase[hub[1]] / hub[2]
		var rot := Basis(Vector3.RIGHT, angle).scaled(Vector3.ONE * hub[2])
		for i in mm.instance_count:
			var pos: Vector3 = hub[3][i]
			if not springs.is_empty():
				pos.y += springs[hub[1]].travel[hub[4][i]]
			mm.set_instance_transform(i,Transform3D(rot,pos))

# Gemeinsames Netz für die äußeren Radflächen. Modelle ohne eigene Rollen
# erhalten gleichmäßig verteilte Räder zwischen den beiden Kettenbögen.
var _hubs := []
static var _hub_mesh: ArrayMesh

static func hub_mesh() -> ArrayMesh:
	if _hub_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer in [[1.0,0.22,"242629"],[0.84,0.29,"77776d"],[0.78,0.32,"515249"],
				[0.64,0.35,"383a35"],[0.4,0.40,"69695d"],[0.29,0.52,"353732"],[0.19,0.59,"706e61"]]:
			_disc(st,Vector3.ZERO,layer[0],layer[1],Color(layer[2]),24)
		for i in 8:
			var p := Vector3.UP.rotated(Vector3.RIGHT,i*TAU/8.0)
			_disc(st,p*0.505,0.056,0.46,Color("#a69d88"),6)
			_disc(st,p*0.71,0.054,0.34,Color("#292c2a"),8)
		_hub_mesh = st.commit()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.metallic = 0.22
		material.roughness = 0.69
		_hub_mesh.surface_set_material(0, material)
	return _hub_mesh

func _add_hubs(sprung: bool) -> void:
	var mesh := hub_mesh()
	for i in _sides.size():
		var sd: Dictionary = _sides[i]
		var radius: float = sd.R * 0.81
		var count := maxi(2, ceili(sd.L / (2.0 * radius)) + 1)
		radius = minf(radius, 0.49 * sd.L / (count - 1))
		var centers: Array[Vector3] = []
		for wheel in _wheels:
			if wheel[1] == i and wheel[2] >= sd.R * 0.6:
				var pt: Vector3 = wheel[0].position
				if not centers.any(func(c): return absf(c.z - pt.z) < sd.R * 0.7):
					centers.append(pt)
		if centers.size() >= 3:
			count = centers.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = count
		var hubs := PackedVector3Array()
		var axles := PackedFloat32Array()
		var rise := 0.0
		if sprung and centers.size()==count:
			# Unterkante der importierten Laufrollen auf die Gliedinnenseite setzen.
			for pt in centers:
				rise = maxf(rise,sd.yc-sd.R+radius+0.022-pt.y)
		for j in count:
			var x: float = sd.x0 if i == 0 else sd.x1
			var pos := Vector3(x, sd.yc - sd.R * 0.11, lerpf(sd.zr, sd.zf, float(j) / (count - 1)))
			if centers.size() == count:
				pos = Vector3(x, centers[j].y+rise, centers[j].z)
			elif sprung:
				pos.y = sd.yc-sd.R+radius+0.026
			hubs.append(pos)
			# Hochgesetzte Leit- und Antriebsräder sind keine Bodenkontakte.
			if pos.y<=sd.yc+sd.R*0.18:
				axles.append(pos.z)
			mm.set_instance_transform(j, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * radius), pos))
		var indices := PackedInt32Array()
		if sprung:
			if axles.size()<2:
				axles = PackedFloat32Array([sd.zr,sd.zf])
			var spring := Suspension.new((sd.x0+sd.x1)*0.5,axles)
			springs.append(spring)
			for pt in hubs:
				indices.append(spring.axle_at(pt.z))
			for wheel in _wheels:
				if wheel[1]==i:
					wheel[0].position.y += rise
					wheel.append(wheel[0].position.y)
					wheel.append(spring.axle_at(wheel[0].position.z))
		var view := MultiMeshInstance3D.new()
		view.multimesh = mm
		view.visibility_range_end = 62
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view)
		_hubs.append([mm, i, radius, hubs, indices])

static func _disc(st: SurfaceTool, offset: Vector3, radius: float, depth: float, tint: Color, sides: int) -> void:
	var disk := CylinderMesh.new()
	disk.radial_segments = sides
	disk.rings = 0
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = depth
	var arrays := disk.surface_get_arrays(0)
	var rot := Basis(Vector3.FORWARD, PI / 2)
	for index in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(tint)
		st.set_normal(rot * arrays[Mesh.ARRAY_NORMAL][index])
		st.add_vertex(offset + rot * arrays[Mesh.ARRAY_VERTEX][index])
