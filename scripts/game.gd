extends Node
const Strongholds = preload("res://scripts/strongholds.gd")
const FieldCover = preload("res://scripts/field_cover.gd")
const Squad = preload("res://scripts/squad_support.gd")
const FieldRescue = preload("res://scripts/field_rescue.gd")
var field_cover := FieldCover.new()
## Globaler Spielzustand: Spieler, Objekte, Raster, Wegfindung, Schaden, Nebel des Krieges.

signal message(text: String, col: Color)
signal match_ended(won: bool)

# Missionen: laufender Ausführer, nächste zu startende Mission (übersteht den Szenenwechsel), Fraktion für Tutorials
var mission = null
var pending_mission := ""
var pending_save := {}
var pending_replay_seek := {}
var pending_campaign_section := ""
var mission_faction := "west"
var strongholds: Array = []   # besetzbare Häuser, siehe strongholds.gd
var sites := {}
var rain := 0.0          # aktuelle Regenstaerke 0..1 (laeuft auf rain_target zu)
var rain_target := 0.0

# Lockstep/Mehrspieler: gemeinsamer Zufall der Spiellogik (geseedet je Partie), Objektnummern über alle Rechner
var rng := RandomNumberGenerator.new()
const Tactics = preload("res://scripts/tactics.gd")
const Transport = preload("res://scripts/transport.gd")
var lockstep: Node = null
var outposts: Node = null   # neutrale Anlagen (scripts/outposts.gd)
var _next_nid := 0
var _by_nid := {}

## Faktor fuer die Bodengeschwindigkeit: bei Regen langsamer, ausser auf Strassen.
func ground_speed_mult(pos: Vector3) -> float:
	if rain < 0.03:
		return 1.0
	if on_road(pos):
		return 1.0
	return 1.0 - 0.4 * rain

func on_road(pos: Vector3) -> bool:
	if terrain == null or terrain.road_cells.size() != GRID * GRID:
		return false
	var c: Vector2i = world_to_cell(pos)
	if c.x < 0 or c.y < 0 or c.x >= GRID or c.y >= GRID:
		return false
	return terrain.road_cells[c.y * GRID + c.x] == 1

## Regen setzen (0 = trocken); Wegsuche bevorzugt dann Strassen.
func set_rain(target: float) -> void:
	rain_target = clampf(target, 0.0, 1.0)
	if astar == null or terrain == null or terrain.road_cells.size() != GRID * GRID:
		return
	var w: float = 1.0 if rain_target < 0.25 else 0.55
	for z in GRID:
		for x in GRID:
			if terrain.road_cells[z * GRID + x] == 1:
				astar.set_point_weight_scale(Vector2i(x, z), w)
				if astar_heavy != null and not astar_heavy.is_point_solid(Vector2i(x, z)):
					astar_heavy.set_point_weight_scale(Vector2i(x, z), w)
   # benannte Orte der Karte (Name -> Weltposition), siehe settlement.gd

const CELL := 2.0
var GRID := 120        # Zellen je Seite (Weltgröße / CELL)
var HALF := 120.0      # halbe Weltgröße in Metern
var map_spec = {}
const BUCKET := 8.0

var UnitScript: GDScript
var BuildingScript: GDScript
var DepotScript: GDScript

var world: Node3D
var terrain
var cam
var hud
var ctrl
var powers
var units_root: Node3D
var fx_root: Node3D

var players: Array = []
var units: Array = []
var buildings: Array = []
var depots: Array = []
var human = 0
var spectator = false
var running = false
var game_over = false
var coastal_control = null
var faction_openings := false
var convoy_shields_enabled := true
var relay_route_placement := true
const BattleReview = preload("res://scripts/battle_review.gd")
var battle_review = BattleReview.new()
const SHIELD_RELAY_RADIUS := 24.0
const HARVEST_PLANS := {
	"balanced": ["supply", "wood", "iron", "oil", "supply", "gold"],
	"steel": ["supply", "iron", "oil", "iron", "oil", "wood"],
	"research": ["supply", "gold", "oil", "iron", "gold", "wood"],
}
var time = 0.0
var difficulty = 1
const UNIT_CAP_DEFAULT := 200
var unit_cap := UNIT_CAP_DEFAULT   # höchstens so viele Einheiten je Partei (lebend und in Ausbildung), 0 = ohne Grenze
var hour = 9.0           # Uhrzeit (0..24), vom Tag-Nacht-Wechsel gesetzt
var sight_mult = 1.0     # nachts kleiner
var daynight
var last_alert_pos = Vector3.ZERO
var _alert_t = -99.0
const ATTACK_ALERT_INTERVAL := 12.0

var astar: AStarGrid2D
var astar_sea: AStarGrid2D
## Schwere Bodenfahrzeuge: Baumfelder sind befahrbar (Bäume werden umgewalzt), kosten aber mehr
var astar_heavy: AStarGrid2D
const TREE_CRUSH_COST := 3.0
var buckets = {}
var _bucket_owners := {}
## Feinraster nur für den kurzen Abstandstest. Der normale Index bleibt
## maßgeblich für Zielwahl, Abfragereihenfolge und den maximalen Suchbereich.
const CLOSE_CELL := 2.0
const CLOSE_PAD := 0.4
var close_valid := false
var _close_cells := {}
var _indexed_units := []
var _renew_close := false
var _largest_radius := 0.0

var fog_vis := PackedByteArray()
var fog_exp := PackedByteArray()
var fog_img: Image
var fog_tex: ImageTexture
var _cinematic_view := false
var reveals: Array = []
var occ_img: Image
var occ_tex: ImageTexture

## Belegung durch Gebäude/Depots (lässt Gras darunter verschwinden).
func set_occ(cells: Array, on: bool) -> void:
	for c in cells:
		if in_grid(c):
			var px = occ_img.get_pixel(c.x, c.y)
			px.a = 1.0 if on else 0.0
			occ_img.set_pixel(c.x, c.y, px)
	occ_tex.update(occ_img)

## Basisboden der Fraktion malen (R = Westbund, G = Rote Allianz, B = Schattenfront).
func paint_base(pid: int, cells: Array) -> void:
	var ch = ["west", "red", "shadow"].find(faction_of(pid))
	for c in cells:
		if in_grid(c):
			var px = occ_img.get_pixel(c.x, c.y)
			px[ch] = 1.0
			occ_img.set_pixel(c.x, c.y, px)
	occ_tex.update(occ_img)

## Vorplatz um ein Gebäude und ein Weg zum nächsten eigenen Hauptquartier.
func pave_around(b) -> void:
	var s: int = b.def["size"]
	var margin = 2 if b.def["role"] == "hq" else 1
	var cells = footprint(b.center_cell, s + margin * 2)
	if b.def["role"] != "hq":
		var hq = null
		var bd = 1e9
		for o in buildings:
			if o.owner_id == b.owner_id and o.alive and o.def["role"] == "hq" and o != b:
				var d = flat_dist(o.position, b.position)
				if d < bd:
					bd = d
					hq = o
		if hq != null and bd < 70.0:
			var a: Vector2i = b.center_cell
			var e: Vector2i = hq.center_cell
			var steps = max(abs(e.x - a.x), abs(e.y - a.y))
			for i in steps + 1:
				var t = float(i) / max(steps, 1)
				var c = Vector2i(int(round(lerp(float(a.x), float(e.x), t))), int(round(lerp(float(a.y), float(e.y), t))))
				cells.append(c)
				cells.append(c + Vector2i(1, 0))
	paint_base(b.owner_id, cells)
var _fog_t = 0.0
var _vic_t = 0.0
var _fog_mats = {}

const PLAYER_COLORS := [Color(0.22, 0.5, 1.0), Color(0.95, 0.2, 0.15), Color(0.95, 0.75, 0.15), Color(0.3, 0.85, 0.4),
	Color(0.68, 0.34, 0.92), Color(0.15, 0.85, 0.92), Color(0.95, 0.94, 0.9), Color(0.98, 0.45, 0.72), Color(0.55, 0.36, 0.18)]

var native_search := Callable()
var native_motion := Callable()
var native_group := Callable()
# 0–12 Bewegung, 13–18 Fahrzeug, 19 Anzahl, 20–27 Nachbarn, 28 Rasterfolge, 29 Kontaktmaske.
const GROUP_STRIDE := 30
var vehicle_steps := 0
var dense_steps := 0
var contact_steps := 0
var group_contacts := true
var group_result := PackedFloat64Array()
var group_steps := 0
var group_calls := 0
var motion_cells := PackedByteArray()
var heavy_cells := PackedByteArray()   # wie motion_cells für das Netz der schweren Fahrzeuge (Bäume frei)
var native_smooth := Callable()
var native_tick := Callable()         # ganzer Takt einer Fußeinheit (native/tick.h)
var native_tick_begin := Callable()
var tick_ready := false               # in diesem Takt für die indizierten Einheiten vorbereitet
var native_index := Callable()        # Raster samt Gruppenrechnung (native/grid.h)
var native_near := Callable()
var native_buckets := Callable()
var native_run := Callable()          # alle Einheiten und Gebäude in einem Zug (native/run.h, scripts/troops.gd)
var native_crowd_step := Callable()   # alle Fernmodelle der Infanterie (native/crowd.h)
var grid_ready := false               # das Raster dieses Takts liegt in C++
var _grid_foreign := true             # zuletzt hat GDScript das Raster gebaut
var _buckets_stale := false
var _close_stale := false
var unit_ticks := 0
var shot_ticks := 0    # davon mit Schuss: Der läuft in GDScript, der Takt davor und danach in C++
var scan_ticks := 0    # ebenso mit Zielsuche
var fire_ticks := 0    # eine Salve ausgelöst
var rush_ticks := 0    # Salven aus dem Durchbruch, ohne anzuhalten
var rejoin_ticks := 0  # zurück auf den Marschweg, danach in C++ weiter
var point_ticks := 0   # Wegpunkte, die C++ selbst abgehakt hat
var failed_calls := 0  # Aufrufe aus C++, die GDScript abgewiesen hat: muss 0 bleiben
var rest_ticks := 0    # erst nach Schuss oder Zielsuche an GDScript abgegeben
const GROUP_PATHS := 8     # Wege je Takt bei Marschbefehlen an große Gruppen
var motion_steps := 0
var profile_steps := false
var step_us := PackedInt64Array([0,0,0,0,0,0,0,0,0,0,0])
var verify_motion := false
var motion_errors := 0
var _search_data := PackedFloat64Array()
var shortlist_hits := 0

func invalidate_search() -> void:
	_search_data.clear()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	verify_motion = args.has("--verify-motion")
	group_contacts = not args.has("--single-contacts")
	if OS.has_feature("windows") and Engine.get_architecture_name() == "x86_64":
		var native_dir := "res://native" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("native")
		if FileAccess.file_exists(native_dir.path_join("search.dll")) and FileAccess.file_exists(native_dir.path_join("search.gdextension")):
			GDExtensionManager.load_extension(native_dir.path_join("search.gdextension"))
		if Engine.has_meta("stahlfront_motion_v1") and not args.has("--script-motion"):
			native_motion = Engine.get_meta("stahlfront_motion_v1")
			if Engine.has_meta("stahlfront_group_v3") and not args.has("--single-motion"):
				native_group = Engine.get_meta("stahlfront_group_v3")
		if Engine.has_meta("stahlfront_search_v1") and not args.has("--script-search"):
			native_search = Engine.get_meta("stahlfront_search_v1")
		if Engine.has_meta("stahlfront_smooth_v1") and not args.has("--script-smooth"):
			native_smooth = Engine.get_meta("stahlfront_smooth_v1")
		if Engine.has_meta("stahlfront_tick_v6") and native_group.is_valid() and not args.has("--script-tick") and not verify_motion:
			native_tick = Engine.get_meta("stahlfront_tick_v6")
			native_tick_begin = Engine.get_meta("stahlfront_tick_begin_v2")
			if Engine.has_meta("stahlfront_index_v2") and not args.has("--script-index"):
				native_index = Engine.get_meta("stahlfront_index_v2")
				native_near = Engine.get_meta("stahlfront_near_v1")
				native_buckets = Engine.get_meta("stahlfront_buckets_v1")
				if Engine.has_meta("stahlfront_run_v6") and not args.has("--script-run"):
					native_run = Engine.get_meta("stahlfront_run_v6")
		if Engine.has_meta("stahlfront_crowd_v1") and not args.has("--script-crowd"):
			native_crowd_step = Engine.get_meta("stahlfront_crowd_step_v1")
			preload("res://scripts/infantry_detail.gd").crowd = Engine.get_meta("stahlfront_crowd_v1")
		if args.has("--verbose"):
			print("NATIVE Suche=",native_search.is_valid()," Bewegung=",native_motion.is_valid())
	UnitScript = load("res://scripts/unit.gd")
	BuildingScript = load("res://scripts/building.gd")
	DepotScript = load("res://scripts/depot.gd")
	RenderingServer.global_shader_parameter_add("world_size", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 240.0)
	RenderingServer.global_shader_parameter_add("night", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("wetness", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	setup_world(240)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	lockstep = load("res://scripts/lockstep.gd").new()
	lockstep.name = "Lockstep"
	add_child(lockstep)

## Weltgröße (Meter) festlegen: Raster, Nebel- und Belegungstexturen neu anlegen.
func setup_world(size: int) -> void:
	motion_cells.clear()
	group_result.clear()
	GRID = int(size / CELL)
	HALF = size * 0.5
	RenderingServer.global_shader_parameter_set("world_size", float(size))
	fog_vis = PackedByteArray()
	fog_exp = PackedByteArray()
	fog_vis.resize(GRID * GRID)
	fog_exp.resize(GRID * GRID)
	_fog_sig = -1
	fog_img = Image.create(GRID, GRID, false, Image.FORMAT_RG8)
	fog_img.fill(Color(0, 0, 0))
	fog_tex = ImageTexture.create_from_image(fog_img)
	occ_img = Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)
	occ_img.fill(Color(0, 0, 0, 0))
	occ_tex = ImageTexture.create_from_image(occ_img)
	_fog_mats.clear()
	buckets.clear()
	_bucket_owners.clear()
	_close_cells.clear()
	_indexed_units.clear()
	invalidate_search()
	close_valid = false
	grid_ready = false
	tick_ready = false
	_grid_foreign = true
	_close_stale = false
	depots.clear()

func fog_material(tint: Color, rough: float, glow := 0.0) -> ShaderMaterial:
	var key = "%s_%s_%s" % [tint.to_html(), rough, glow]
	if _fog_mats.has(key):
		return _fog_mats[key]
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/fogged.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("fog_tex", fog_tex)
	_fog_mats[key] = m
	return m

## Material der Rohstoffvorkommen: Farbtextur aus models/resources, dreiseitig oder über die Mesh-UV projiziert, mit Nebel des Krieges.
func resource_material(tex_id: String, tint: Color, rough: float, tex_scale: float, vein: float, metal: float, use_uv: bool) -> ShaderMaterial:
	var key = "res_%s_%s_%s_%s_%s_%s_%s" % [tex_id, tint.to_html(), rough, tex_scale, vein, metal, use_uv]
	if _fog_mats.has(key):
		return _fog_mats[key]
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/resource.gdshader")
	var path = "res://models/resources/%s_albedo.png" % tex_id
	if ResourceLoader.exists(path):
		m.set_shader_parameter("albedo_tex", load(path))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("tex_scale", tex_scale)
	m.set_shader_parameter("vein_glow", vein)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("use_uv", use_uv)
	m.set_shader_parameter("fog_tex", fog_tex)
	_fog_mats[key] = m
	return m

# ---------------------------------------------------------------- Raster

func init_grid() -> void:
	field_cover.index_houses()
	group_result.clear()
	motion_cells = terrain.blocked.duplicate()
	heavy_cells = terrain.blocked.duplicate()
	for tc in terrain.tree_cells:
		heavy_cells[tc.y * GRID + tc.x] = 0
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID, GRID)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for z in GRID:
		for x in GRID:
			if terrain.blocked[z * GRID + x] == 1:
				astar.set_point_solid(Vector2i(x, z), true)
	astar_heavy = AStarGrid2D.new()
	astar_heavy.region = Rect2i(0, 0, GRID, GRID)
	astar_heavy.cell_size = Vector2(1, 1)
	astar_heavy.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar_heavy.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar_heavy.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar_heavy.update()
	var trees := {}
	for tc in terrain.tree_cells:
		trees[tc] = true
	for z in GRID:
		for x in GRID:
			var hc := Vector2i(x, z)
			if trees.has(hc):
				astar_heavy.set_point_weight_scale(hc, TREE_CRUSH_COST)
			elif terrain.blocked[z * GRID + x] == 1:
				astar_heavy.set_point_solid(hc, true)
	astar_sea = AStarGrid2D.new()
	astar_sea.region = Rect2i(0, 0, GRID, GRID)
	astar_sea.cell_size = Vector2(1, 1)
	astar_sea.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar_sea.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar_sea.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar_sea.update()
	for z in GRID:
		for x in GRID:
			if terrain.sea[z * GRID + x] == 0:
				astar_sea.set_point_solid(Vector2i(x, z), true)

func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + HALF) / CELL)), 0, GRID - 1), clampi(int(floor((p.z + HALF) / CELL)), 0, GRID - 1))

func cell_center(c: Vector2i) -> Vector3:
	var x = c.x * CELL - HALF + CELL * 0.5
	var z = c.y * CELL - HALF + CELL * 0.5
	return Vector3(x, terrain.ground_y(x, z), z)

func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GRID and c.y < GRID

## Befahrbar für schwere Bodenfahrzeuge (Bäume zählen nicht als Hindernis).
func crushable_free(c: Vector2i) -> bool:
	return in_grid(c) and not astar_heavy.is_point_solid(c)

func is_free(c: Vector2i, sea := false) -> bool:
	if sea:
		return in_grid(c) and terrain.sea[c.y * GRID + c.x] == 1
	return in_grid(c) and not astar.is_point_solid(c)

func nearest_free(c: Vector2i, max_r := 14, sea := false) -> Vector2i:
	if is_free(c, sea):
		return c
	for r in range(1, max_r + 1):
		var best = Vector2i(-1, -1)
		var bd = 1e9
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dz) != r:
					continue
				var n = c + Vector2i(dx, dz)
				if is_free(n, sea):
					var d = float(dx * dx + dz * dz)
					if d < bd:
						bd = d
						best = n
		if best.x >= 0:
			return best
	return c

func line_clear(a: Vector2i, b: Vector2i, sea := false, heavy := false) -> bool:
	if heavy:
		return _line_clear_heavy(a, b)
	# Gittergrenzen in der Reihenfolge durchlaufen, in der die Strecke sie schneidet.
	var span := (b - a).abs()
	var step_dir := (b - a).sign()
	var crossed := Vector2i.ZERO
	var c := a
	while c != b:
		var dx := (2 * crossed.x + 1) * span.y
		var dz := (2 * crossed.y + 1) * span.x
		if dx == dz:
			if not is_free(c + Vector2i(step_dir.x, 0), sea) or not is_free(c + Vector2i(0, step_dir.y), sea):
				return false
		if dx <= dz:
			c.x += step_dir.x
			crossed.x += 1
		if dz <= dx:
			c.y += step_dir.y
			crossed.y += 1
		if not is_free(c, sea):
			return false
	return true

## Wie line_clear, aber mit dem Wegnetz der schweren Fahrzeuge.
func _line_clear_heavy(a: Vector2i, b: Vector2i) -> bool:
	var span := (b - a).abs()
	var step_dir := (b - a).sign()
	var crossed := Vector2i.ZERO
	var c := a
	while c != b:
		var dx := (2 * crossed.x + 1) * span.y
		var dz := (2 * crossed.y + 1) * span.x
		if dx == dz:
			if not crushable_free(c + Vector2i(step_dir.x, 0)) or not crushable_free(c + Vector2i(0, step_dir.y)):
				return false
		if dx <= dz:
			c.x += step_dir.x
			crossed.x += 1
		if dz <= dx:
			c.y += step_dir.y
			crossed.y += 1
		if not crushable_free(c):
			return false
	return true

func find_path(from: Vector3, to: Vector3, sea := false, heavy := false) -> Array:
	heavy = heavy and not sea and astar_heavy != null
	var a = nearest_free(world_to_cell(from), 14, sea)
	var b = nearest_free(world_to_cell(to), 30 if sea else 14, sea)
	if not is_free(a, sea) or not is_free(b, sea):
		return []
	var grid: AStarGrid2D = astar_sea if sea else (astar_heavy if heavy else astar)
	var out: Array = []
	if native_smooth.is_valid():
		# Dieselbe Glättung wie unten, in C++ (native/smooth.h). Zellgröße 1: Punkte sind Zellkoordinaten.
		var points: PackedVector2Array = grid.get_point_path(a, b, true)
		if points.is_empty():
			return []
		var cells: PackedByteArray = terrain.sea if sea else (heavy_cells if heavy else motion_cells)
		for k in native_smooth.call(points, cells, GRID, 1 if sea else 0) as PackedFloat64Array:
			out.append(cell_center(Vector2i(points[int(k)])))
		return _finish_path(out, to, b, Vector2i(points[points.size() - 1]))
	var ids: Array = grid.get_id_path(a, b, true)
	if ids.is_empty():
		return []
	# Sichtlinien-Glaettung
	var anchor: Vector2i = ids[0]
	var i = 1
	while i < ids.size():
		var j = i
		# A* prüft bei jedem Diagonalschritt beide Seitenzellen. Auf geraden
		# Folgen ist damit die ganze Strecke bereits frei, auch für Schiffe.
		var step: Vector2i = ids[i] - anchor
		while j + 1 < ids.size() and ids[j + 1] - ids[j] == step:
			j += 1
		while j + 1 < ids.size() and line_clear(anchor, ids[j + 1], sea, heavy):
			j += 1
		anchor = ids[j]
		out.append(cell_center(anchor))
		i = j + 1
	return _finish_path(out, to, b, ids.back())

## Letzten Wegpunkt auf das genaue Ziel legen, wenn es erreichbar ist.
func _finish_path(out: Array, to: Vector3, b: Vector2i, last: Vector2i) -> Array:
	var goal_c = world_to_cell(to)
	if goal_c == b and last == b:
		if out.is_empty():
			out.append(to)
		else:
			out[out.size() - 1] = to
	elif out.is_empty():
		out.append(cell_center(last))
	return out

## Beim Festfahren Umwege um stehende Einheiten bevorzugen. Weiche Kosten lassen
## auch eine Einheit ausweichen, die bereits im Abstandsradius eines Nachbarn steht.
func path_around_units(unit, goal: Vector3) -> Array:
	var grid: AStarGrid2D = astar_heavy if unit.crusher() and astar_heavy != null else astar
	var previous_cost := {}
	var start := world_to_cell(unit.position)
	var end := world_to_cell(goal)
	if not in_grid(start) or not in_grid(end) or grid.is_point_solid(start) or grid.is_point_solid(end):
		return []
	for other in units_near(unit.position, 12.0):
		if other == unit or other.flying or other.naval or other.speed_now > 1.0:
			continue
		var cell := world_to_cell(other.position)
		var clearance: float = unit.radius + other.radius
		var spread := ceili((clearance + 1.0) / CELL)
		for z in range(-spread, spread + 1):
			for x in range(-spread, spread + 1):
				var c := cell + Vector2i(x, z)
				if c == start or c == end or not in_grid(c) or grid.is_point_solid(c):
					continue
				var gap := flat_dist(cell_center(c), other.position)
				if gap < clearance + 1.0:
					if not previous_cost.has(c):
						previous_cost[c] = grid.get_point_weight_scale(c)
					var cost := 2.0 + 12.0 * maxf(clearance + 1.0 - gap, 0.0)
					grid.set_point_weight_scale(c, maxf(cost, grid.get_point_weight_scale(c)))
	if previous_cost.is_empty():
		return []
	var ids := grid.get_id_path(start, end)
	for c in previous_cost:
		grid.set_point_weight_scale(c, previous_cost[c])
	if ids.is_empty():
		return []
	# Nur gerade Teilstrecken zusammenfassen, sonst würde die Glättung den Umweg abschneiden.
	var route: Array = []
	for i in range(1, ids.size() - 1):
		if ids[i] - ids[i - 1] != ids[i + 1] - ids[i]:
			route.append(cell_center(ids[i]))
	route.append(goal)
	return route

func footprint(center: Vector2i, size: int) -> Array:
	var out: Array = []
	var h = size / 2
	for z in range(center.y - h, center.y - h + size):
		for x in range(center.x - h, center.x - h + size):
			out.append(Vector2i(x, z))
	return out

func footprint_center(center: Vector2i, size: int) -> Vector3:
	var cells = footprint(center, size)
	var a: Vector3 = cell_center(cells[0])
	var b: Vector3 = cell_center(cells[cells.size() - 1])
	var p = (a + b) * 0.5
	p.y = 0.0
	return p

func set_land_solid(c: Vector2i, solid: bool) -> void:
	group_result.clear()
	astar.set_point_solid(c,solid)
	motion_cells[c.y*GRID+c.x] = int(solid)

func set_cells(cells: Array, solid: bool) -> void:
	for c in cells:
		if in_grid(c):
			if not solid and terrain.blocked[c.y * GRID + c.x] == 1:
				continue
			set_land_solid(c,solid)
			if astar_heavy != null:
				astar_heavy.set_point_solid(c, solid)
				heavy_cells[c.y * GRID + c.x] = int(solid)

func can_place(def_id: String, center: Vector2i, pid: int) -> String:
	var d: Dictionary = Defs.buildings[def_id]
	var cells = footprint(center, d["size"])
	var mn = 999.0
	var mx = -999.0
	for c in cells:
		if not in_grid(c):
			return "Außerhalb der Karte"
		if astar.is_point_solid(c):
			return "Platz ist belegt oder unwegsam"
		# Nebel nur für die Vorschau des Menschen; KI und Befehlsausführung prüfen ihn nicht (Lockstep: sonst je Rechner verschieden)
		if pid == human and not spectator and pid < players.size() and not players[pid]["ai"] and fog_exp[c.y * GRID + c.x] == 0:
			return "Gebiet ist noch unerforscht"
		var p = cell_center(c)
		mn = min(mn, p.y)
		mx = max(mx, p.y)
	if mx - mn > 2.6:
		return "Gelände ist zu steil"
	for dp in depots:
		if dp.position.distance_to(footprint_center(center, d["size"])) < 5.0 + d["size"]:
			return "Zu nah am Nachschubdepot"
	if d["role"] == "dock" and sea_dir(center, d["size"]) == null:
		return "Die Werft muss am Ufer des Meeres stehen"
	return ""

# ---------------------------------------------------------------- Spieler

func reset_match() -> void:
	field_cover = FieldCover.new()
	for u in units.duplicate():
		if is_instance_valid(u):
			u.queue_free()
	for b in buildings.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	units.clear()
	buildings.clear()
	players.clear()
	reveals.clear()
	game_over = false
	coastal_control = null
	faction_openings = false
	battle_review = BattleReview.new()
	running = false
	time = 0.0
	_alert_t = -99.0
	_next_nid = 0
	_by_nid.clear()
	rng.seed = 1
	_cinematic_view = false
	fog_vis.fill(0)
	fog_exp.fill(0)

func add_player(faction: String, is_ai: bool, start: Vector3) -> Dictionary:
	# Fraktionsfarbe, solange sie frei ist; sonst eine freie Ersatzfarbe
	var col: Color = Defs.factions[faction]["color"]
	var used: Array = players.map(func(q): return q["color"])
	if used.has(col):
		for c in PLAYER_COLORS:
			var clash = false
			for u in used:
				if (u as Color).is_equal_approx(c) or Vector3(u.r - c.r, u.g - c.g, u.b - c.b).length() < 0.35:
					clash = true
			if not clash:
				col = c
				break
	var p = {
		"id": players.size(), "faction": faction, "color": col, "team": 0,
		"name": Defs.factions[faction]["name"],
		"credits": 5000.0, "upgrades": {}, "ai": is_ai, "alive": true, "xp": 0.0, "rank": 1, "points": 1,
		"unlocked": {}, "ready_at": {}, "start": start, "power_prod": 0, "power_use": 0,
		"kills": 0, "losses": 0, "built": 0, "income": 0.0, "res": Defs.START_RES.duplicate(), "smelt_t": 0.0,
	}
	players.append(p)
	return p

## Einkommens- und Produktionsfaktor (KI-Schwierigkeit).
func income_mult(pid: int) -> float:
	if players[pid]["ai"] and not spectator:
		return [0.75, 1.0, 1.3][difficulty]
	return 1.0

## Prüft Credits und Rohstoffe; gibt den Grund zurück oder "".
func afford_why(pid: int, d: Dictionary) -> String:
	var p: Dictionary = players[pid]
	if p["credits"] < d["cost"]:
		return "Nicht genug Credits (%d fehlen)" % int(d["cost"] - p["credits"])
	var res: Dictionary = d.get("res", {})
	for k in res:
		if p["res"][k] < res[k]:
			return "Nicht genug %s (%d fehlen)" % [Defs.RES_NAMES[k], int(res[k] - p["res"][k])]
	return ""

func nearest_supply_depot(origin: Vector3):
	var depot = null
	var best := INF
	for dp in depots:
		if not dp.alive or dp.kind != "supply" or dp.supply <= 0.0:
			continue
		var distance := flat_dist(origin, dp.position)
		if distance < best:
			depot = dp
			best = distance
	return depot

## Empfiehlt einen gültigen, kurzen Sammlerweg auf der eigenen Seite des Depots.
func suggest_supply_site(def_id: String, pid: int, depot):
	var home: Vector3 = players[pid]["start"]
	var toward_home: Vector3 = home - depot.position
	var angle := atan2(toward_home.z, toward_home.x)
	var size: int = Defs.buildings[def_id]["size"]
	for distance in [7.0 + size, 10.0 + size, 13.0 + size, 16.0 + size]:
		for offset in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
			var a: float = angle + offset * TAU / 12.0
			var target: Vector3 = depot.position + Vector3(cos(a), 0.0, sin(a)) * distance
			var cell := world_to_cell(target)
			if can_place(def_id, cell, pid).is_empty():
				return cell
	return null

func pay(pid: int, d: Dictionary) -> void:
	players[pid]["credits"] -= d["cost"]
	var res: Dictionary = d.get("res", {})
	for k in res:
		players[pid]["res"][k] -= res[k]

func refund(pid: int, d: Dictionary, f := 1.0) -> void:
	players[pid]["credits"] += d["cost"] * f
	var res: Dictionary = d.get("res", {})
	for k in res:
		players[pid]["res"][k] += res[k] * f

func faction_of(pid: int) -> String:
	return players[pid]["faction"]

func recalc_power(pid: int) -> void:
	var prod = 0
	var use = 0
	for b in buildings:
		if b.owner_id == pid and b.alive and b.complete:
			var pw: int = b.def["power"]
			if pw > 0:
				prod += pw
			else:
				use -= pw
	players[pid]["power_prod"] = prod
	players[pid]["power_use"] = use

func has_power(pid: int) -> bool:
	var p: Dictionary = players[pid]
	if not Defs.factions[p["faction"]]["uses_power"]:
		return true
	return p["power_prod"] >= p["power_use"]

func roles(pid: int) -> Dictionary:
	var r = {}
	for b in buildings:
		if b.owner_id == pid and b.alive and b.complete:
			r[b.def["role"]] = r.get(b.def["role"], 0) + 1
	return r

func production_options(building_def: Dictionary) -> Array:
	var options: Array = building_def["produces"]
	if faction_openings and building_def["id"] == "west_hq":
		return options + ["west_drone"]
	return options

func has_field_support(pid: int, role: String, position: Vector3) -> bool:
	if not faction_openings:
		return false
	for b in buildings:
		if b.owner_id != pid or not b.alive or not b.complete or b.def["role"] != role:
			continue
		if b.def["power"] < 0 and not has_power(pid):
			continue
		if flat_dist(position, b.position) <= float(b.def["support_radius"]):
			return true
	return false

func missing_prereq(def: Dictionary, pid: int) -> String:
	if def.has("support_radius") and not faction_openings:
		return "Verfügbar im freien Gefecht."
	var r = roles(pid)
	var requirements: Array = def["prereq"]
	if faction_openings:
		match def["id"]:
			"west_factory":
				requirements = ["supply", "power"]
			"red_barracks":
				requirements = []
			"shadow_factory":
				requirements = ["supply"]
		if def["faction"] == "shadow" and def.get("built_at", "") == "factory" and def["id"] != "shadow_bike":
			requirements = requirements + ["barracks"]
	var miss: Array = []
	for pre in requirements:
		if not r.has(pre):
			var bid: String = faction_of(pid) + "_" + pre
			miss.append(Defs.buildings[bid]["name"] if Defs.buildings.has(bid) else pre)
	if miss.is_empty():
		return hero_taken(def, pid)
	return "Benötigt: " + ", ".join(miss)

## Helden gibt es je Spieler nur einmal: im Feld oder in einer Bauschlange.
func hero_taken(def: Dictionary, pid: int) -> String:
	if not bool(def.get("hero", false)):
		return ""
	for u in units:
		if is_instance_valid(u) and u.alive and u.owner_id == pid and u.def["id"] == def["id"]:
			return "Ist bereits im Einsatz"
	for b in buildings:
		if is_instance_valid(b) and b.alive and b.owner_id == pid and b.queue.has(def["id"]):
			return "Wird bereits ausgebildet"
	return ""

## Team 0 bedeutet Einzelspielerplatz. Nur positive, übereinstimmende Teamnummern verbinden zwei Plätze.
func allied(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= players.size() or b >= players.size():
		return false
	return a == b or (players[a].team > 0 and players[a].team == players[b].team)

func enemies(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= players.size() or b >= players.size():
		return false
	# Pro Zielprüfung die aktuellen Spielerdaten nur einmal lesen.
	var left: Dictionary = players[a]
	var right: Dictionary = players[b]
	var team: int = left.team
	return (team <= 0 or team != right.team) and not left.get("neutral", false) and not right.get("neutral", false)

func selection_color(pid: int) -> Color:
	if pid == human:
		return Color(0.4, 1.0, 0.5)
	return Color.SKY_BLUE if allied(human, pid) else Color(1.0, 0.38, 0.32)

# ---------------------------------------------------------------- Objekte

func spawn_unit(def_id: String, pid: int, pos: Vector3, story_tag := ""):
	var u = UnitScript.new()
	u.setup(Defs.units[def_id], pid, story_tag)
	units_root.add_child(u)
	u.place_at(pos)
	units.append(u)
	register(u)
	return u

func spawn_building(def_id: String, pid: int, center: Vector2i, complete: bool):
	var b = BuildingScript.new()
	var d: Dictionary = Defs.buildings[def_id]
	b.setup(d, pid, center, footprint(center, d["size"]))
	units_root.add_child(b)
	register(b)
	b.position = footprint_center(center, d["size"])
	b.position.y = terrain.height_at(b.position.x, b.position.z)
	buildings.append(b)
	for c in b.cells:
		field_cover.walls[c] = b
	if d["role"] == "dock":
		var sd = sea_dir(center, d["size"])
		if sd != null:
			b.rotation.y = atan2(sd.x, sd.z)
	set_cells(b.cells, true)
	set_occ(b.cells, true)
	pave_around(b)
	if complete:
		b.finish(true)
	return b

## Richtung (Weltvektor) vom Fundament zum nächsten Seewasser innerhalb von 4 Zellen, sonst null.
func sea_dir(center: Vector2i, size: int):
	var best = null
	var bd = 1e9
	for dz in range(-size / 2 - 4, size / 2 + 5):
		for dx in range(-size / 2 - 4, size / 2 + 5):
			var c = center + Vector2i(dx, dz)
			if is_free(c, true):
				var dd = float(dx * dx + dz * dz)
				if dd < bd:
					bd = dd
					best = Vector3(dx, 0, dz)
	return best

## Gebiet als erkundet markieren (Startbuchten).
func explore_circle(p: Vector3, r: float) -> void:
	var c = world_to_cell(p)
	var rc = int(r / CELL) + 1
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var n = c + Vector2i(dx, dz)
			if in_grid(n) and Vector2(dx, dz).length() * CELL <= r:
				fog_exp[n.y * GRID + n.x] = 1

func spawn_depot(pos: Vector3, amount: float, kind := "supply"):
	var dp = DepotScript.new()
	dp.kind = kind
	dp.supply = amount
	dp.max_supply = amount
	units_root.add_child(dp)
	dp.position = Vector3(pos.x, terrain.height_at(pos.x, pos.z), pos.z)
	dp.build()
	depots.append(dp)
	register(dp)
	var c = world_to_cell(dp.position)
	set_cells(footprint(c, 2), true)
	set_occ(footprint(c, 3), true)
	return dp

func remove_object(o) -> void:
	if o.is_building:
		for c in o.cells:
			if field_cover.walls.get(c)==o:
				field_cover.walls.erase(c)
	units.erase(o)
	buildings.erase(o)

# ---------------------------------------------------------------- Raeumliche Suche

func _process(delta: float) -> void:
	if native_crowd_step.is_valid():
		var view := get_viewport().get_camera_3d()
		native_crowd_step.call(delta,view.global_position if view != null else Vector3.INF)

func _physics_process(delta: float) -> void:
	if not running:
		return
	var last_half_second := floori(time*2.0)
	time += delta
	# Bodendruck, Füllstand und Tempo hängen von der Spieluhr ab.
	rain = move_toward(rain,rain_target,0.12*delta)
	field_cover.expire(time)
	if daynight != null and daynight.has_method("sight_at"):
		sight_mult = daynight.sight_at(time)   # je Takt aus der Spielzeit, nicht je Bild (Lockstep)
	var begin := Time.get_ticks_usec() if profile_steps else 0
	refresh_unit_index(delta)
	if floori(time*2.0) != last_half_second:
		Squad.treat()
	var indexed := Time.get_ticks_usec() if profile_steps else 0
	_fog_t -= delta
	if _fog_t <= 0.0:
		_fog_t = 0.2
		update_fog()
		terrain.craters.reveal(terrain)
	_vic_t -= delta
	if _vic_t <= 0.0:
		_vic_t = 2.0
		check_victory()
	_smelt(delta)
	if mission == null and not game_over:
		sample_battle_review()
	if profile_steps:
		step_us[0] += indexed-begin
		step_us[1] += Time.get_ticks_usec()-indexed

func sample_battle_review(force := false) -> void:
	var scores: Array = coastal_control.scores if coastal_control != null else []
	battle_review.sample(time, players, units, buildings, scores, force)

# Regel steht auch in native/grid.h. Prüfen: tools/tick_compare.gd -- --raster
func refresh_unit_index(delta := 0.0) -> void:
	if terrain!=null:
		terrain.craters.flush(terrain)
		terrain.furrows.advance(time,rain)
	group_result.clear()
	tick_ready = false
	grid_ready = false
	buckets.clear()
	_bucket_owners.clear()
	if native_index.is_valid() and delta > 0.0 and units.size() >= 80 and _native_index(delta):
		return
	_grid_foreign = true
	# Nur das Feinraster darf über mehrere Schritte bestehen bleiben.
	# Das grobe Raster bestimmt weiterhin die exakte Reihenfolge jedes Takts.
	var reuse := close_valid and not _renew_close and units == _indexed_units
	close_valid = units.size() >= 80
	if not reuse:
		_close_cells.clear()
		_close_stale = false
		_indexed_units = units.duplicate() if close_valid else []
		invalidate_search()
		_largest_radius = 0.0
		_renew_close = false
	var batch := close_valid and native_group.is_valid() and native_motion.is_valid() and delta > 0.0 and HALF == GRID and not motion_cells.is_empty()
	var rows := PackedFloat64Array()
	if batch:
		rows.resize(10+GROUP_STRIDE*units.size())
		rows[0] = delta
		rows[1] = CLOSE_PAD
		rows[2] = int(group_contacts)
		rows[6] = GRID
		rows[8] = terrain.WATER_Y
	var index := 0
	for u in units:
		var pos: Vector3 = u.position
		var k := Vector2i(floori(pos.x/BUCKET),floori(pos.z/BUCKET))
		if buckets.has(k):
			buckets[k].append(u)
		else:
			buckets[k] = [u]
		if u.owner_id >= 0:
			_bucket_owners[k] = int(_bucket_owners.get(k,0)) | (1 << u.owner_id)
		if close_valid:
			if not reuse:
				var cell := Vector2i(floori(pos.x/CLOSE_CELL),floori(pos.z/CLOSE_CELL))
				_close_cells.get_or_add(cell,[]).append(u)
				u.index_position = pos
				u.close_candidates = null
				_largest_radius = maxf(_largest_radius,u.radius)
			# Reihenfolge entspricht verschachtelten Schleifen über z, x, Einheit.
			u.index_order = (k.y*GRID + k.x)*units.size()+index
			if batch:
				var offset := 10+index*GROUP_STRIDE
				u.group_slot = offset
				var anchor: Vector3 = u.index_position
				rows[offset] = pos.x
				rows[offset+1] = pos.z
				rows[offset+2] = anchor.x
				rows[offset+3] = anchor.z
				rows[offset+4] = u.radius
				rows[offset+28] = u.index_order
				rows[offset+13] = int(u.is_vehicle)
				if u.flying or u.naval:
					rows[offset+7] = -2.0
				else:
					var intent: Vector3 = u.group_goal if u.group_speed >= 0.0 else u.want
					rows[offset+5] = intent.x
					rows[offset+6] = intent.z
					rows[offset+7] = u.group_speed
					if u.is_vehicle:
						rows[offset+14] = u.heading
						rows[offset+15] = u.turn_rate()
						rows[offset+16] = int(u.crusher())
			index += 1
	if batch:
		group_result = native_group.call(rows,terrain.heights,motion_cells)
		group_calls += 1
		if native_tick.is_valid() and group_contacts and players.size() <= 50:
			var settings := PackedFloat64Array([time,delta,rain,int(faction_openings),int(Tactics.off),int(field_cover.enabled)])
			settings.append_array(_hostile_masks())
			native_tick_begin.call(_indexed_units,group_result,settings)
			tick_ready = true

func _hostile_masks() -> PackedFloat64Array:
	var masks := PackedFloat64Array()
	for a in players.size():
		var mask := 0
		for b in players.size():
			if enemies(a,b):
				mask |= 1 << b
		masks.append(mask)
	return masks

## Dasselbe Raster in C++. Die Wörterbücher für Schleifen in GDScript entstehen erst bei Bedarf.
func _native_index(delta: float) -> bool:
	if HALF != GRID or motion_cells.is_empty() or not group_contacts or players.size() > 50 \
			or not native_group.is_valid() or not native_motion.is_valid() or not native_tick.is_valid():
		return false
	var keep := close_valid and not _renew_close and (not _grid_foreign or units == _indexed_units)
	var settings := PackedFloat64Array([time,delta,rain,int(faction_openings),int(Tactics.off),GRID,terrain.WATER_Y,CLOSE_PAD,int(field_cover.enabled)])
	settings.append_array(_hostile_masks())
	var rows = native_index.call(units,int(keep)+2*int(_grid_foreign),settings,terrain.heights,motion_cells)
	if not rows is PackedFloat64Array:
		return false
	close_valid = true
	if rows[3] != 0.0:
		_indexed_units = units.duplicate()
		invalidate_search()
		_largest_radius = rows[4]
		_renew_close = false
		_close_cells.clear()
		_close_stale = true
	group_result = rows
	group_calls += 1
	_grid_foreign = false
	_buckets_stale = true
	grid_ready = true
	tick_ready = true
	return true

func _ensure_buckets() -> void:
	if grid_ready and _buckets_stale:
		_buckets_stale = false
		native_buckets.call(buckets,_bucket_owners)

func _ensure_close_cells() -> void:
	if not _close_stale:
		return
	_close_stale = false
	for u in _indexed_units:
		if is_instance_valid(u):
			var p: Vector3 = u.index_position
			_close_cells.get_or_add(Vector2i(floori(p.x/CLOSE_CELL),floori(p.z/CLOSE_CELL)),[]).append(u)

func contacts(unit) -> Array:
	# Beide Einheiten können je Achse um CLOSE_PAD vom Rasterpunkt abweichen.
	# Die erweiterte Box enthält alle möglichen Kontakte bis zum Neuaufbau.
	var pos: Vector3 = unit.position
	var radius: float = unit.radius
	var factor := 1.2 if unit.flying else (1.0 if unit.is_vehicle else 0.85)
	var bound := (radius+_largest_radius)*factor+0.001+2.0*CLOSE_PAD
	if not close_valid or bound >= radius+3.5:
		return separation_neighbours(pos,radius)
	if unit.close_candidates == null:
		_ensure_close_cells()
		var candidates := []
		var anchor: Vector3 = unit.index_position
		for z in range(floori((anchor.z-bound)/CLOSE_CELL),floori((anchor.z+bound)/CLOSE_CELL)+1):
			for x in range(floori((anchor.x-bound)/CLOSE_CELL),floori((anchor.x+bound)/CLOSE_CELL)+1):
				var group = _close_cells.get(Vector2i(x,z))
				if group == null:
					continue
				for other in group:
					if other == unit or not is_instance_valid(other):
						continue
					var p: Vector3 = other.index_position
					var limit: float = (radius+other.radius)*factor+0.001+2.0*CLOSE_PAD
					if absf(p.x-anchor.x) <= limit and absf(p.z-anchor.z) <= limit:
						candidates.append(other)
		unit.close_candidates = candidates
	var result: Array = unit.close_candidates
	if result.size() > 1:
		result.sort_custom(_earlier_neighbour)
	return result

func separation_neighbours(pos: Vector3, radius: float) -> Array:
	var reach := radius+3.5
	var bound := (radius+_largest_radius)*1.2+0.001+CLOSE_PAD
	if not close_valid or bound >= reach:
		return units_near(pos,reach,radius)
	_ensure_close_cells()
	var out := []
	for z in range(floori((pos.z-bound)/CLOSE_CELL),floori((pos.z+bound)/CLOSE_CELL)+1):
		for x in range(floori((pos.x-bound)/CLOSE_CELL),floori((pos.x+bound)/CLOSE_CELL)+1):
			var group = _close_cells.get(Vector2i(x,z))
			if group == null:
				continue
			for other in group:
				if not is_instance_valid(other) or not other.alive:
					continue
				var p: Vector3 = other.position
				var dx := p.x-pos.x
				var dz := p.z-pos.z
				var limit: float = (radius+other.radius)*1.2+0.001
				if dx*dx+dz*dz <= limit*limit:
					out.append(other)
	if out.size() > 1:
		out.sort_custom(_earlier_neighbour)
	return out

func _earlier_neighbour(a,b) -> bool:
	return a.index_order < b.index_order

## Stahlwerk: jedes fertige Nachschubgebäude schmilzt jede Sekunde aus 2 Eisen und 1 Öl einen Stahl.
func _smelt(delta: float) -> void:
	# Ein Durchgang über alle Gebäude genügt auch im Achtspieler-Gefecht.
	var supplies := {}
	for b in buildings:
		if b.alive and b.complete and b.def["role"] == "supply":
			supplies[b.owner_id] = supplies.get(b.owner_id, 0) + 1
	for p in players:
		if not p["alive"]:
			continue
		var n: int = supplies.get(p.id, 0)
		if n == 0:
			continue
		p["smelt_t"] += delta * n
		while p["smelt_t"] >= 1.0:
			p["smelt_t"] -= 1.0
			var r: Dictionary = p["res"]
			if r["iron"] >= 2.0 and r["oil"] >= 1.0 and r["steel"] < 400.0:
				r["iron"] -= 2.0
				r["oil"] -= 1.0
				r["steel"] += 1.0

# Dieselben Rastergrenzen wie units_near, aber ohne die gesamte Trefferliste.
func has_horde_support(unit) -> bool:
	var pos: Vector3 = unit.position
	var pid: int = unit.owner_id
	var count := 0
	if grid_ready:
		for other in comrades_near(pos,7.0,pid):
			if other != unit and other.def.horde:
				count += 1
		return count >= 4
	for z in range(floori((pos.z-7.0)/BUCKET),floori((pos.z+7.0)/BUCKET)+1):
		for x in range(floori((pos.x-7.0)/BUCKET),floori((pos.x+7.0)/BUCKET)+1):
			var cell := Vector2i(x,z)
			if (int(_bucket_owners.get(cell,0)) & (1 << pid)) == 0:
				continue
			for other in buckets[cell]:
				if other == unit or not is_instance_valid(other) or not other.alive or other.owner_id != pid or not other.def.horde:
					continue
				var p: Vector3 = other.position
				var dx := p.x-pos.x
				var dz := p.z-pos.z
				if dx*dx+dz*dz <= 49.0:
					count += 1
					if count == 4:
						return true
	return false

## Wie units_near, aber nur Einheiten eines Spielers. Gleiche Reihenfolge, fremde Zellen entfallen.
func comrades_near(pos: Vector3, r: float, pid: int) -> Array:
	var out: Array = []
	if pid < 0:
		return out
	if grid_ready:
		return native_near.call(pos,r,pid,-1.0)
	var r2 := r*r
	for z in range(floori((pos.z-r)/BUCKET),floori((pos.z+r)/BUCKET)+1):
		for x in range(floori((pos.x-r)/BUCKET),floori((pos.x+r)/BUCKET)+1):
			var cell := Vector2i(x,z)
			if (int(_bucket_owners.get(cell,0)) & (1 << pid)) == 0:
				continue
			for u in buckets[cell]:
				if not is_instance_valid(u) or u.owner_id != pid or not u.alive:
					continue
				var p: Vector3 = u.position
				var dx := p.x-pos.x
				var dz := p.z-pos.z
				if dx*dx+dz*dz <= r2:
					out.append(u)
	return out

func units_near(pos: Vector3, r: float, separation_radius := -1.0) -> Array:
	if grid_ready:
		return native_near.call(pos,r,-1,separation_radius)
	var out: Array = []
	var k0 := Vector2i(floori((pos.x - r) / BUCKET), floori((pos.z - r) / BUCKET))
	var k1 := Vector2i(floori((pos.x + r) / BUCKET), floori((pos.z + r) / BUCKET))
	var r2 := r * r
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var arr = buckets.get(Vector2i(kx, kz))
			if arr == null:
				continue
			for u in arr:
				if not is_instance_valid(u) or not u.alive:
					continue
				var p: Vector3 = u.position
				var dx := p.x - pos.x
				var dz := p.z - pos.z
				var d2 := dx * dx + dz * dz
				if d2 > r2:
					continue
				if separation_radius >= 0.0:
					# Der größte Abstandsfaktor in Unit._integrate ist 1,2.
					# Kleine Reserve wegen der Rundung der Vector3-Länge.
					var limit: float = (separation_radius + u.radius) * 1.2 + 0.001
					if d2 > limit * limit:
						continue
				out.append(u)
	return out

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Vorauswahl auf dem unveränderten Feinraster. Die Diagonale der
# Bewegungsreserve begrenzt den Fehler jeder geschätzten Entfernung.
const SEARCH_MARGIN := CLOSE_PAD*1.415+0.001

func _shortlist(pid: int, pos: Vector3, r: float, air: bool, ground: bool, min_r: float, hostile: int) -> Array:
	if _search_data.is_empty():
		_search_data.resize(_indexed_units.size()*4)
		var i := 0
		for u in _indexed_units:
			var p: Vector3 = u.index_position
			_search_data[i] = p.x
			_search_data[i+1] = p.z
			_search_data[i+2] = u.owner_id
			_search_data[i+3] = u.radius+(4.0 if u.def.weapon != null else 0.0)+(7.0 if not u.target_marks.is_empty() else 0.0)
			i += 4
	var reach := r+2.0
	var candidates: PackedFloat64Array = native_search.call(_search_data,pos.x,pos.z,reach+SEARCH_MARGIN,hostile)
	var best = null
	var bd := 1e9
	for j in int(candidates[0]):
		if candidates[j*2+3]-SEARCH_MARGIN > bd:
			break
		var u = _indexed_units[int(candidates[j*2+2])]
		if not u.alive or (u.flying and not air) or (not u.flying and not ground):
			continue
		if (u.stealthed and not u.detectable_from(pos)) or u.has_meta("truce"):
			continue
		var p: Vector3 = u.position
		var dx := p.x-pos.x
		var dz := p.z-pos.z
		if dx*dx+dz*dz > reach*reach:
			continue
		var d: float = Vector2(dx,dz).length()-u.radius
		if d > r or d < min_r:
			continue
		var score := d-(4.0 if u.def.weapon != null else 0.0)
		if not u.target_marks.is_empty() and u.marked_for(pid):
			score -= 7.0
		if score < bd or (score == bd and best != null and u.index_order < best.index_order):
			best = u
			bd = score
	# Auch ein Gleichstand außerhalb der acht Kandidaten erfordert die volle Suche.
	if bd >= candidates[1]-SEARCH_MARGIN:
		return []
	shortlist_hits += 1
	return [best,bd]

## Nächstes feindliches Ziel in Reichweite.
func find_target(pid: int, pos: Vector3, r: float, air: bool, ground: bool, min_r := 0.0):
	var best = null
	var bd := 1e9
	# Bündnisse pro Anfrage nur einmal je Spieler auswerten. Die Reihenfolge
	# gleichwertiger Ziele bleibt durch dieselbe Suche im Raster erhalten.
	var hostile := 0
	for i in players.size():
		if enemies(pid,i):
			hostile |= 1 << i
	var result := []
	if close_valid and native_search.is_valid() and _indexed_units.size() <= 1000000:
		result = _shortlist(pid,pos,r,air,ground,min_r,hostile)
	if not result.is_empty():
		best = result[0]
		bd = result[1]
	else:
		# Leere und rein verbündete Zellen überspringen. Der Besitzer einer
		# Einheit steht ab setup fest, die Bündnisse werden laufend ausgewertet.
		_ensure_buckets()
		var reach := r+2.0
		var r2 := reach*reach
		for z in range(floori((pos.z-reach)/BUCKET),floori((pos.z+reach)/BUCKET)+1):
			for x in range(floori((pos.x-reach)/BUCKET),floori((pos.x+reach)/BUCKET)+1):
				var cell := Vector2i(x,z)
				if (int(_bucket_owners.get(cell,0)) & hostile) == 0:
					continue
				for u in buckets[cell]:
					if not is_instance_valid(u) or not u.alive or u.owner_id < 0 or (hostile & (1 << u.owner_id)) == 0:
						continue
					var p: Vector3 = u.position
					var dx := p.x-pos.x
					var dz := p.z-pos.z
					var d2 := dx*dx+dz*dz
					if d2 > r2:
						continue
					var marked: bool = not u.target_marks.is_empty()
					# Selbst mit dem größtmöglichen Bonus kein besserer Kandidat.
					var limit: float = bd+u.radius+(11.0 if marked else 4.0)+0.001
					if limit <= 0.0 or d2 > limit*limit:
						continue
					if (u.flying and not air) or (not u.flying and not ground):
						continue
					if (u.stealthed and not u.detectable_from(pos)) or u.has_meta("truce"):
						continue
					var d: float = Vector2(dx,dz).length()-u.radius
					if d > r or d < min_r:
						continue
					var score := d-(4.0 if u.def["weapon"] != null else 0.0)
					if marked and u.marked_for(pid):
						score -= 7.0
					if score < bd:
						bd = score
						best = u
	if ground:
		for b in buildings:
			if not b.alive or b.owner_id < 0 or (hostile & (1 << b.owner_id)) == 0:
				continue
			var d = flat_dist(pos, b.position) - b.radius
			if d > r or d < min_r:
				continue
			var score = d + (6.0 if b.def["weapon"] == null else -3.0)
			if score < bd:
				bd = score
				best = b
	return best

# ---------------------------------------------------------------- Schaden

func apply_damage(t, dmg: float, wtype: String, attacker_pid: int, attacker = null) -> void:
	if t == null or not is_instance_valid(t) or not t.alive or Transport.aboard(t):
		return
	var armor: String = "bldg" if t.is_building else t.def["armor"]
	var mod: float = Defs.DMG_MOD[wtype].get(armor, 1.0)
	if mod <= 0.0:
		return
	if t.is_unit and t.garrison >= 0:
		mod *= Strongholds.cover(wtype)
	var position_mod := Tactics.position_mod(t, attacker, wtype)
	mod *= position_mod
	if t.is_unit:
		t.last_position_mod = position_mod
		t.last_position_hit = time
		t.last_hit_type = wtype   # nur für die Todesdarstellung (verbrannt, vergiftet)
		var seek := false
		if not Tactics.off and t.garrison<0 and t.def.get("model","") in ["inf","inf_at"] and not t.def.hero \
				and wtype in ["bullet","gatling"] and is_instance_valid(attacker) and attacker.is_unit \
				and attacker.alive and not attacker.flying and enemies(attacker_pid,t.owner_id):
			if field_cover.report.has(t.owner_id):
				field_cover.report[t.owner_id].hits += 1
			var wall: bool = field_cover.enabled and field_cover.protected_from(t.position,attacker.position)
			var screened: bool = field_cover.enabled and not wall and Squad.screened(t,attacker.position)
			if wall or screened:
				if screened:
					t.screened_until = time + 1.0
				if field_cover.report.has(t.owner_id):
					field_cover.report[t.owner_id].protected += 1
					field_cover.report[t.owner_id].saved += dmg*mod*(1.0-FieldCover.FACTOR)
				# Der Schutz bleibt, aber Dauerfeuer darf die kurze Pause vor
				# dem Aufschließen zum Gegner nicht bei jedem Treffer erneuern.
				t.cover_goal = Vector3.INF
				mod *= FieldCover.FACTOR
			else:
				seek = field_cover.enabled
		var was_pinned: bool = t.pinned
		Tactics.press(t, dmg * mod, wtype)
		var was_seeking: bool = t.cover_goal.is_finite()
		if seek and dmg*mod<t.hp and t.rescue==null:
			if t.hp-dmg*mod<=t.max_hp*0.35 and t.rescue_retry<=time:
				FieldRescue.new().begin(t,attacker.position)
			if t.rescue==null:
				field_cover.on_hit(t,attacker.position)
		if dmg*mod<t.hp and ((not was_pinned and t.pinned) or (not was_seeking and t.cover_goal.is_finite())) \
				and is_instance_valid(attacker) and attacker.is_unit and not attacker.flying and enemies(t.owner_id,attacker_pid):
			Squad.cover_fire(t,attacker)
	t.take_damage(dmg * mod, attacker_pid, attacker)

func damage_area(pos: Vector3, r: float, dmg: float, wtype: String, attacker_pid: int, attacker = null, hit_air := false) -> void:
	for u in units_near(pos, r + 1.5):
		if not enemies(attacker_pid, u.owner_id):
			continue
		if u.flying and not hit_air:
			continue
		var d = flat_dist(pos, u.position)
		var f: float = clamp(1.0 - d / (r + 0.01) * 0.6, 0.4, 1.0)
		apply_damage(u, dmg * f, wtype, attacker_pid, attacker)
	for b in buildings.duplicate():
		if not b.alive or not enemies(attacker_pid, b.owner_id):
			continue
		var d = flat_dist(pos, b.position) - b.radius
		if d <= r:
			apply_damage(b, dmg * clamp(1.0 - max(d, 0.0) / (r + 0.01) * 0.6, 0.4, 1.0), wtype, attacker_pid, attacker)
	Strongholds.hit_area(pos, r, dmg, wtype, attacker_pid)

var last_combat_pos := Vector3.ZERO
var last_combat_t := -99.0

func on_damaged(victim, attacker_pid: int) -> void:
	var p: Dictionary = players[victim.owner_id]
	var hostile := attacker_pid >= 0 and enemies(victim.owner_id, attacker_pid)
	var role: String = victim.def["role"]
	var logistics := role == "harvester" or role == "supply"
	var new_supply_attack := logistics and time - float(p.get("logistics_hit_at", -99.0)) > ATTACK_ALERT_INTERVAL
	if hostile:
		last_combat_pos = victim.position
		last_combat_t = time
		if victim.visible and terrain != null and terrain.battle != null:
			terrain.battle.hit(victim.position)
		if logistics:
			p["logistics_hit_at"] = time
			p["logistics_hit_pos"] = victim.position
	if victim.owner_id == human and not spectator and hostile and (new_supply_attack or time - _alert_t > ATTACK_ALERT_INTERVAL):
		_alert_t = time
		last_alert_pos = victim.position
		var alert := "Wir werden angegriffen!"
		if logistics:
			alert = "%s unter Beschuss!" % victim.def["name"]
		notify(alert + " (Leertaste springt hin)", Color(1, 0.4, 0.3))
	p["attacked_at"] = time
	p["attacked_pos"] = victim.position

func on_killed(victim, killer_pid: int, killer) -> void:
	var cost: float = victim.def.get("cost", 500)
	players[victim.owner_id]["losses"] += 1
	if victim.is_building and victim.def.role == "relay":
		players[victim.owner_id]["relay_loss"] = {"time": time, "position": victim.position}
	if mission == null and not game_over:
		battle_review.record_loss(time, victim.owner_id, victim.def["name"], victim.def["role"], victim.is_building, killer_pid, killer)
	if killer_pid >= 0 and killer_pid != victim.owner_id:
		if battle_review.count_combat and enemies(victim.owner_id, killer_pid):
			battle_review.count_loss(victim)
		players[killer_pid]["kills"] += 1
		add_xp(killer_pid, cost * (1.5 if victim.is_building else 1.0))
		if killer != null and is_instance_valid(killer) and killer.is_unit and killer.alive:
			killer.gain_xp(cost)
			# Schattenfront: Schrottbergung bei zerstoerten Fahrzeugen
			if victim.is_unit and victim.is_vehicle and not victim.flying:
				killer.add_salvage()
		# Schattenfront: Kopfgeld
		if faction_of(killer_pid) == "shadow":
			var bounty = cost * float(powers.passive(killer_pid, "bounty", 0.2))
			players[killer_pid]["credits"] += bounty
			players[killer_pid]["income"] += bounty
			var salvageable: bool = victim.is_unit and victim.is_vehicle and not victim.flying and not victim.naval and cost >= 350.0
			if salvageable and has_field_support(killer_pid, "reclaim", victim.position):
				var resources: Dictionary = players[killer_pid]["res"]
				resources["steel"] = minf(400.0, resources["steel"] + 12.0)
			if killer_pid == human and not spectator and is_visible_cell(victim.position):
				load("res://scripts/fx.gd").sparkle(victim.position + Vector3(0, 2, 0), Color(1, 0.85, 0.3))
	if victim.is_building:
		recalc_power(victim.owner_id)
		if victim.owner_id == human and not spectator:
			notify("%s wurde zerstört." % victim.def["name"], Color(1, 0.45, 0.35))

const RANK_XP := [0.0, 2500.0, 7000.0, 15000.0, 28000.0]

func add_xp(pid: int, amount: float) -> void:
	var p: Dictionary = players[pid]
	p["xp"] += amount
	while p["rank"] < RANK_XP.size() and p["xp"] >= RANK_XP[p["rank"]]:
		p["rank"] += 1
		p["points"] += 1
		if pid == human and not spectator:
			notify("Beförderung! Generalsrang %d – ein neuer Generalspunkt ist verfügbar." % p["rank"], Color(1, 0.85, 0.3))

func notify(text: String, col := Color(0.85, 0.92, 1.0)) -> void:
	message.emit(text, col)

func notify_player(pid: int, text: String, col := Color(0.85, 0.92, 1.0)) -> void:
	if pid == human and not spectator:
		notify(text, col)

# ---------------------------------------------------------------- Nebel des Krieges

var fog_version := 0
var _fog_sig := -1

func _fog_signature() -> int:
	var h := 17
	for u in units:
		if allied(u.owner_id, human) and u.alive:
			var c = world_to_cell(u.position)
			h = (h * 31 + c.y * GRID + c.x) & 0x7fffffff
			h = (h * 31 + int(u.def["sight"])) & 0x7fffffff
	for b in buildings:
		if allied(b.owner_id, human) and b.alive:
			var c2 = world_to_cell(b.position)
			h = (h * 31 + c2.y * GRID + c2.x + 7) & 0x7fffffff
	for r in reveals:
		if allied(int(r.get("pid", human)), human):
			var cell := world_to_cell(r.pos)
			h = (h * 31 + cell.y * GRID + cell.x) & 0x7fffffff
			h = (h * 31 + int(r["radius"])) & 0x7fffffff
	return h ^ int(sight_mult * 100.0)

func update_fog() -> void:
	if spectator or lockstep.replaying:
		if _fog_sig != -2:
			_fog_sig = -2
			fog_vis.fill(1)
			fog_exp.fill(1)
			_upload_fog()
	else:
		for r in reveals.duplicate():
			if time > r["until"]:
				reveals.erase(r)
		var sig := _fog_signature()
		if sig != _fog_sig:
			_fog_sig = sig
			fog_vis.fill(0)
			for u in units:
				if allied(u.owner_id, human) and u.alive and not u.has_meta("cine_actor"):
					_mark(u.position, u.def["sight"] * sight_mult)
			for b in buildings:
				if allied(b.owner_id, human) and b.alive:
					_mark(b.position, b.def["sight"] * sight_mult)
			for r in reveals:
				if allied(int(r.get("pid", human)), human):
					_mark(r["pos"], r["radius"])
			_upload_fog()
	update_fog_objects()


## Die Filmkamera zeigt das Gelände, ohne die Erkundungskarte des Spielers zu verändern.
func set_cinematic_view(enabled: bool) -> void:
	_cinematic_view = enabled
	if enabled:
		fog_img.fill(Color(1, 1, 0))
		fog_tex.update(fog_img)
		fog_version += 1
	else:
		_upload_fog()
	update_fog_objects()

func _upload_fog() -> void:
	if _cinematic_view:
		return
	var data = PackedByteArray()
	data.resize(GRID * GRID * 2)
	for i in GRID * GRID:
		data[i * 2] = 255 if fog_vis[i] == 1 else 0
		data[i * 2 + 1] = 255 if fog_exp[i] == 1 else 0
	fog_img.set_data(GRID, GRID, false, Image.FORMAT_RG8, data)
	fog_tex.update(fog_img)
	fog_version += 1

func update_fog_objects() -> void:
	# Sichtbarkeit fremder Objekte
	for u in units:
		if u.owner_id != human:
			if _cinematic_view and u.has_meta("cine_actor"):
				u.visible = true
				continue
			var vis = spectator or is_visible_cell(u.position)
			if vis and u.stealthed and not allied(u.owner_id, human) and not spectator and not lockstep.replaying:
				vis = false
				for o in units_near(u.position, 10.0 if u.def["submerged"] else 7.0):
					if allied(o.owner_id, human):
						vis = true
						break
			u.visible = vis
	for b in buildings:
		if b.owner_id != human:
			var c = world_to_cell(b.position)
			b.visible = _cinematic_view or spectator or fog_exp[c.y * GRID + c.x] == 1

func _mark(pos: Vector3, sight: float) -> void:
	var c := world_to_cell(pos)
	var r := floori(sight / CELL)
	var r2 := (sight / CELL) * (sight / CELL)
	# Pro Zeile nur das innerhalb des Sichtkreises liegende Intervall besuchen.
	for z in range(maxi(0,c.y-r),mini(GRID,c.y+r+1)):
		var dz := z-c.y
		var width := floori(sqrt(r2-dz*dz))
		# Rundung direkt unter einer ganzzahligen Kreisgrenze abfangen.
		if width*width + dz*dz > r2:
			width -= 1
		var offset := z*GRID
		var first := offset+maxi(0,c.x-width)
		var end := offset+mini(GRID,c.x+width+1)
		# Acht Zellen pro Schreibvorgang. Der letzte Block darf sich mit
		# dem vorherigen überlappen, aber nie über den Kreis hinausragen.
		const EIGHT_VISIBLE := 0x0101010101010101
		if end-first >= 8:
			for i in range(first,end-8,8):
				fog_vis.encode_u64(i,EIGHT_VISIBLE)
				fog_exp.encode_u64(i,EIGHT_VISIBLE)
			fog_vis.encode_u64(end-8,EIGHT_VISIBLE)
			fog_exp.encode_u64(end-8,EIGHT_VISIBLE)
			continue
		for i in range(first,end):
			fog_vis[i] = 1
			fog_exp[i] = 1

## Gebiet als erkundet markieren (z. B. Umgebung der Startbasis).
func explore(pos: Vector3, r: float) -> void:
	_fog_sig = -1
	var c = world_to_cell(pos)
	var rc = int(ceil(r / CELL))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var n = c + Vector2i(dx, dz)
			if in_grid(n) and dx * dx + dz * dz <= rc * rc:
				fog_exp[n.y * GRID + n.x] = 1

func is_visible_cell(pos: Vector3) -> bool:
	if spectator:
		return true
	var c = world_to_cell(pos)
	return fog_vis[c.y * GRID + c.x] == 1

func is_explored(pos: Vector3) -> bool:
	if spectator:
		return true
	var c = world_to_cell(pos)
	return fog_exp[c.y * GRID + c.x] == 1

# ---------------------------------------------------------------- Sieg

func player_strength(pid: int) -> int:
	var n = 0
	for b in buildings:
		if b.owner_id == pid and b.alive:
			n += 1
	for u in units:
		if u.owner_id == pid and u.alive:
			n += 1
	return n

func check_victory() -> void:
	if game_over:
		return
	for p in players:
		if not p.get("neutral", false) and p["alive"] and player_strength(p["id"]) == 0:
			p["alive"] = false
			print("BESIEGT P%d %s nach %d s" % [p["id"], p["faction"], int(time)])
			notify("%s (Spieler %d) wurde besiegt." % [p["name"], p["id"] + 1], Color(1, 0.8, 0.4))
	var alive_ids: Array = []
	for p in players:
		if p["alive"] and not p.get("neutral", false):
			alive_ids.append(p["id"])
	if mission != null:
		# Im Missionsmodus entscheiden die Ziele über den Sieg; hier zählt nur die eigene Niederlage
		if not players[human]["alive"]:
			game_over = true
			match_ended.emit(false)
		return
	var sole_side := alive_ids.is_empty() or alive_ids.all(func(pid): return allied(pid, alive_ids[0]))
	var own_side_alive := alive_ids.any(func(pid): return allied(pid, human))
	game_over = sole_side or (not lockstep.online and not lockstep.replaying and not spectator and not own_side_alive)
	if lockstep.replaying or players[human].get("told", false):
		return
	if game_over or (not spectator and not own_side_alive):
		players[human]["told"] = true
		match_ended.emit(spectator or own_side_alive)

# ---------------------------------------------------------------- Lockstep: Objektnummern und Befehle

## Jedes Spielobjekt bekommt eine fortlaufende Nummer; die Reihenfolge des Entstehens ist auf allen Rechnern gleich.
func register(o) -> void:
	_next_nid += 1
	o.set_meta("nid", _next_nid)
	_by_nid[_next_nid] = o

## Einheiten einer Partei für das Einheitenlimit: lebende Einheiten und Aufträge in den Warteschlangen.
## Gepaarte Infanterie zählt doppelt, weil sie zu zweit aus der Kaserne kommt.
func unit_count(pid: int) -> int:
	var n := 0
	for u in units:
		if u.alive and u.owner_id == pid:
			n += 1 + u.passengers.size()
	for b in buildings:
		if b.alive and b.owner_id == pid:
			for uid in b.queue:
				n += 2 if Defs.units[uid]["pair"] else 1
	return n

func nid(o) -> int:
	return int(o.get_meta("nid", 0)) if o != null and is_instance_valid(o) else 0

func obj(id: int):
	var o = _by_nid.get(id)
	if o == null or not is_instance_valid(o):
		return null
	return o

func nids(arr: Array) -> Array:
	var out: Array = []
	for o in arr:
		var i := nid(o)
		if i > 0:
			out.append(i)
	return out

## Spielerbefehl absetzen: Einzelspieler sofort, Mehrspieler über den Lockstep mit Vorlauf.
func issue(cmd: Array) -> void:
	if human < 0 or human >= players.size() or not players[human].alive:
		return
	lockstep.issue(cmd)

func _own_units(pid: int, ids: Array) -> Array:
	var out: Array = []
	for i in ids:
		var u = obj(int(i))
		if u != null and u.is_unit and u.alive and u.owner_id == pid and u.carrier == null:
			out.append(u)
	return out

func _own_building(pid: int, id: int):
	var b = obj(id)
	if b != null and b.is_building and b.alive and b.owner_id == pid:
		return b
	return null

func _apply_harvest_plan(pid: int, plan_id: String) -> void:
	if not HARVEST_PLANS.has(plan_id) or game_over:
		return
	var available := {}
	for depot in depots:
		if depot.alive and depot.supply > 0.0:
			available[depot.kind] = true
	var plan: Array = HARVEST_PLANS[plan_id].filter(func(kind): return available.has(kind))
	if plan.is_empty():
		return
	var collectors: Array = units.filter(func(u):
		return u.alive and u.owner_id == pid and u.def["role"] == "harvester" and u.order in ["idle", "harvest"])
	for i in collectors.size():
		var unit = collectors[i]
		var kind: String = plan[i % plan.size()]
		if unit.order != "harvest" or unit.h_kind != kind:
			unit.cmd_harvest(null, kind)
	if pid == human and not spectator:
		var message := "Nachschubplan auf %d Sammler angewandt." % collectors.size() if not collectors.is_empty() else "Keine freien oder sammelnden Fahrzeuge verfügbar."
		notify(message, Color(0.75, 0.9, 1.0))

## Befehl ausführen – auf allen Rechnern im selben Takt. Prüft Besitz und Gültigkeit selbst.
func exec_cmd(pid: int, cmd: Array) -> void:
	if cmd.is_empty() or pid < 0 or pid >= players.size() or not players[pid].alive:
		return
	match String(cmd[0]):
		"harvest_plan":
			if cmd.size() == 2:
				_apply_harvest_plan(pid, String(cmd[1]))
		"move", "guard":       # [Befehl, IDs, Ziele, Angriff, optional anhängen, Marschtempo]
			var us := _own_units(pid, cmd[1])
			var goals: Array = cmd[2]
			if goals.is_empty():
				return
			# Jede Wegsuche kostet 2 bis 4 ms. Große Gruppen rechnen deshalb gestaffelt, GROUP_PATHS je Takt:
			# Das Spiel friert beim Befehl nicht ein. Die Reihenfolge ist fest, alle Rechner bleiben gleich.
			var ground := 0
			for k in us.size():
				var u = us[k]
				u.ability_state = ""
				var idx: int = (cmd[1] as Array).find(nid(u))
				var goal: Vector3 = goals[idx] if idx >= 0 and idx < goals.size() else goals[0]
				if cmd[0] == "guard":
					u.cmd_guard(goal)
				else:
					var wait := 0
					if not u.flying:
						wait = ground / GROUP_PATHS
						ground += 1
					if cmd.size()>6 and cmd[6] is Array and idx>=0 and idx<cmd[6].size():
						wait += clampi(int(cmd[6][idx]),0,120)
					u.march_to(goal, bool(cmd[3]), cmd.size() > 4 and bool(cmd[4]), float(cmd[5]) if cmd.size() > 5 else 0.0, wait)
		"attack":     # [attack, ids, ziel]
			var t = obj(int(cmd[2]))
			if t == null or not t.alive or Transport.aboard(t):
				return
			var chasing := 0
			for u in _own_units(pid, cmd[1]):
				u.ability_state = ""
				if u.can_target(t):
					u.cmd_attack(t)
					if not u.flying:
						u.path_wait = chasing / GROUP_PATHS
						chasing += 1
				else:
					u.cmd_move(t.position)
		"face":
			if cmd.size() in [3, 4] and cmd[2] is Vector3 and cmd[2].is_finite():
				var parallel: bool = cmd.size() == 4 and cmd[3] == true
				for u in _own_units(pid, cmd[1]):
					u.cmd_face(u.position + cmd[2] if parallel else cmd[2])
		"harvest":    # [harvest, ids, depot (0 = selbst suchen), art]
			var dp = obj(int(cmd[2])) if int(cmd[2]) > 0 else null
			for u in _own_units(pid, cmd[1]):
				u.ability_state = ""
				u.cmd_harvest(dp, String(cmd[3]))
		"build":      # [build, ids, gebäude]
			var b = _own_building(pid, int(cmd[2]))
			if b == null:
				return
			for u in _own_units(pid, cmd[1]):
				u.ability_state = ""
				u.cmd_build(b)
		"home":       # [home, ids, nachschubgebäude]
			var hb = _own_building(pid, int(cmd[2]))
			if hb == null:
				return
			for u in _own_units(pid, cmd[1]):
				if u.can_unload_at(hb):
					u.h_home = hb
					u.cmd_harvest()
		"garrison":   # [garrison, ids, haus]
			for u in _own_units(pid, cmd[1]):
				u.cmd_garrison(int(cmd[2]))
		"capture":    # [capture, ids, gebäude]
			for u in _own_units(pid, cmd[1]):
				u.cmd_capture(obj(int(cmd[2])))
		"raze":       # [raze, ids, haus]
			for u in _own_units(pid, cmd[1]):
				u.cmd_raze(int(cmd[2]))
		"load":       # [load, ids, transporter]
			var carriers := _own_units(pid, [cmd[2]])
			if not carriers.is_empty():
				var no: String = Transport.why_not(carriers[0], pid)
				if no != "":
					if pid == human:
						notify(no, Color(1, 0.6, 0.4))
					return
				Transport.load_units(carriers[0], _own_units(pid, cmd[1]))
		"unload":     # [unload, ids, ort oder null = hier]
			for u in _own_units(pid, cmd[1]):
				u.cmd_unload(cmd[2] if cmd[2] is Vector3 and cmd[2].is_finite() else u.position)
		"stop":
			for u in _own_units(pid, cmd[1]):
				u.cmd_stop()
		"place":      # [place, gebäude-id, zelle, bauarbeiter]
			var did := String(cmd[1])
			var d: Dictionary = Defs.buildings.get(did, {})
			if d.is_empty() or faction_of(pid) != String(d["faction"]):
				return
			var c: Vector2i = cmd[2]
			if afford_why(pid, d) != "" or can_place(did, c, -1) != "":
				if pid == human:
					notify("Bau nicht möglich: Platz belegt oder Mittel fehlen.", Color(1, 0.6, 0.4))
				return
			pay(pid, d)
			var nb = spawn_building(did, pid, c, false)
			for u in _own_units(pid, cmd[3]):
				if u.def["role"] == "dozer":
					u.cmd_build(nb)
		"rally":
			var rb = _own_building(pid, int(cmd[1]))
			if rb != null and not rb.def.produces.is_empty():
				rb.has_rally = cmd[2] != null
				rb.rally = cmd[2] if rb.has_rally else Vector3.ZERO
		"train":
			var tb = _own_building(pid, int(cmd[1]))
			if tb != null:
				var why: String = tb.queue_unit(String(cmd[2]))
				if why != "" and pid == human:
					notify(why, Color(1, 0.6, 0.4))
		"research":   # [research, gebäude, upgrade]
			var rb = _own_building(pid, int(cmd[1]))
			if rb != null:
				var rwhy: String = rb.start_research(String(cmd[2]))
				if rwhy != "" and pid == human:
					notify(rwhy, Color(1, 0.6, 0.4))
		"cancel_research":
			var xb = _own_building(pid, int(cmd[1]))
			if xb != null:
				xb.cancel_research()
		"cancel":
			var cb = _own_building(pid, int(cmd[1]))
			if cb != null:
				cb.cancel_unit(int(cmd[2]))
		"sell":
			var sb = _own_building(pid, int(cmd[1]))
			if sb != null:
				sb.sell()
		"power":      # [power, kraft-id, ort]
			var pw: Dictionary = powers.by_id(pid, String(cmd[1]))
			if not pw.is_empty() and powers.why_not(pid, pw) == "":
				powers.use(pid, pw, cmd[2])
		"unlock":
			var pw2: Dictionary = powers.by_id(pid, String(cmd[1]))
			if not pw2.is_empty():
				powers.unlock(pid, pw2)
		"super":      # [super, gebäude, ort]
			var sw = _own_building(pid, int(cmd[1]))
			if sw != null:
				powers.fire_super(sw, cmd[2])
		"ability":    # [ability, held, ziel, optional: Fähigkeitskennung]
			if cmd.size() not in [3, 4] or (cmd.size() == 4 and not cmd[3] is String):
				return
			var hs := _own_units(pid, [cmd[1]])
			var ht = obj(int(cmd[2]))
			if not hs.is_empty() and ht != null:
				var why2: String = load("res://scripts/heroes.gd").order(hs[0], ht, cmd[3] if cmd.size() == 4 else "")
				if why2 != "" and pid == human:
					notify(why2, Color(1, 0.6, 0.4))
		"surrender":
			for o in buildings.duplicate():
				if is_instance_valid(o) and o.owner_id == pid and o.alive:
					o._remove(true)
			for o in units.duplicate():
				if is_instance_valid(o) and o.owner_id == pid and o.alive:
					for rider in o.passengers.duplicate():
						rider.die(-1, null)
					o.die(-1, null)
