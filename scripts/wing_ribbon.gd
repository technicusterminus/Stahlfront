extends MeshInstance3D
## Wirbelfaden hinter einer Flügelspitze: dünnes weisses Band durch die letzten Positionen, das in der Luft
## stehen bleibt und verweht. Unabhängig von der Bildrate (anders als Partikel). Nur Optik.

const LIFE := 1.1
const STEP := 0.45        # Mindestabstand zweier Stützpunkte in Metern

var emitting := false
var tip: Node3D           # Marke an der Flügelspitze, hängt am Rumpf
var _pts: Array = []      # je Punkt [Ort, Alter, Beginn eines neuen Fadens]
var _im := ImmediateMesh.new()
var _fresh := true
static var _mat: StandardMaterial3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.vertex_color_use_as_albedo = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.disable_receive_shadows = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	for p in _pts:
		p[1] += delta
	while not _pts.is_empty() and _pts[0][1] > LIFE:
		_pts.pop_front()
	var alive: bool = is_instance_valid(tip) and tip.is_inside_tree()
	if alive and emitting:
		var at: Vector3 = tip.global_position
		if _fresh or _pts.is_empty() or at.distance_to(_pts[-1][0]) > STEP:
			_pts.append([at, 0.0, _fresh])
			_fresh = false
	else:
		_fresh = true
		if _pts.is_empty() and not alive:
			queue_free()
			return
	_draw_band(alive)

func _draw_band(alive: bool) -> void:
	_im.clear_surfaces()
	var eye: Camera3D = get_viewport().get_camera_3d()
	if _pts.is_empty() or eye == null:
		return
	var line: Array = _pts.duplicate()
	if alive and emitting:
		line.append([tip.global_position, 0.0, false])   # bis an die Flügelspitze
	var verts: Array = []
	for i in range(1, line.size()):
		if line[i][2] or line[i][0].distance_to(line[i - 1][0]) < 0.01:
			continue
		var dir: Vector3 = line[i][0] - line[i - 1][0]
		var quad: Array = []
		for p in [line[i - 1], line[i]]:
			var t: float = p[1] / LIFE
			var side: Vector3 = dir.cross(eye.global_position - p[0]).normalized() * lerpf(0.05, 0.16, t)
			var col := Color(0.96, 0.98, 1.0, 0.6 * (1.0 - t))
			quad.append([p[0] - side, col])
			quad.append([p[0] + side, col])
		for k in [0, 1, 2, 1, 3, 2]:
			verts.append(quad[k])
	if verts.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for v in verts:
		_im.surface_set_color(v[1])
		_im.surface_add_vertex(v[0])
	_im.surface_end()
