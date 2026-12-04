extends Node
## Gefechtsereignisse im freien Gefecht: Alle paar Minuten taucht auf der Karte etwas auf, um das sich ein Kampf lohnt.
## Die Ereignisse ziehen die Armeen aus den Basen und sorgen für Wendepunkte, auch wenn eine Partie festgefahren ist.
##   Nachschubabwurf   Ein Flugzeug wirft eine Kiste ab. Wer sie zuerst erreicht, bekommt 1500 Credits.
##   Prisma-Echo       Ein leuchtender Splitter. Wer 25 s lang allein danebensteht, bekommt einen Generalspunkt,
##                     sieht 40 s lang die ganze Karte, und seine Einheiten heilen sich um ein Drittel.
##   Söldnerlager      Wer 6 s lang allein im Lager steht, wirbt zwei Fahrzeuge der eigenen Fraktion an.
## Das erste Ereignis kommt nach 4 Minuten, danach alle 3 bis 5 Minuten, immer nur eines, und nach 150 s ist es vorbei.
## Die KI schickt einen Trupp hin (ai.gd, event_squad). Auf der Übersichtskarte blinkt der Ort (Game-Meta "event_marks").
## Abschalten: --noevents; Test: --eventsoon (erstes Ereignis nach 20 s, danach alle 60 s).

const FX = preload("res://scripts/fx.gd")
const KINDS := ["drop", "relic", "mercs"]

var next_t := 240.0
var gap := Vector2(180.0, 300.0)
var ev: Dictionary = {}          # aktuelles Ereignis: kind, pos, until, node, hold {pid: s}
var _rng := RandomNumberGenerator.new()
var _last_kind := ""

func _ready() -> void:
	_rng.seed = int(Game.time * 1000.0) + 4242
	if OS.get_cmdline_user_args().has("--eventsoon"):
		next_t = 20.0
		gap = Vector2(60.0, 60.0)

func _log(text: String) -> void:
	if OS.get_cmdline_user_args().has("--verbose") or OS.get_cmdline_user_args().has("--eventsoon"):
		print("EREIGNIS ", text, " (t=%d)" % int(Game.time))

func _physics_process(delta: float) -> void:
	if not Game.running or Game.game_over:
		return
	if ev.is_empty():
		if Game.time >= next_t:
			_spawn_event()
		return
	if OS.get_cmdline_user_args().has("--eventsoon") and int(Game.time) % 15 == 0 and int(Game.time - delta) % 15 != 0:
		var nd := {}
		for u in Game.units:
			if u.alive and not u.flying:
				var d := Game.flat_dist(u.position, ev["pos"])
				if d < float(nd.get(u.owner_id, 1e9)):
					nd[u.owner_id] = d
		_log("Abstand je Spieler %s, gelandet %s, Halter %s" % [str(nd), str(ev.get("landed", "-")), str(ev.get("holder"))])
	if Game.time > float(ev["until"]):
		_end("Das Ereignis ist vorbei, niemand hat es sich gesichert.", -1)
		return
	match String(ev["kind"]):
		"drop":
			if not ev.get("landed", false):
				return
			for u in Game.units_near(ev["pos"], 3.5):
				if u.alive and not u.flying and Game.players[u.owner_id]["alive"]:
					Game.players[u.owner_id]["credits"] += 1500.0
					Game.players[u.owner_id]["income"] += 1500.0
					FX.sparkle(ev["pos"] + Vector3(0, 1.5, 0), Color(1, 0.85, 0.3))
					_end("%s hat den Nachschubabwurf geborgen: +1500 Credits." % _who(u.owner_id), u.owner_id)
					return
		"relic":
			_hold(delta, 12.0, 25.0)
		"mercs":
			_hold(delta, 8.0, 6.0)

## Wer allein im Umkreis steht, sammelt Zeit; sind mehrere Seiten da, steht die Uhr still.
func _hold(delta: float, r: float, need: float) -> void:
	var present := {}
	for u in Game.units_near(ev["pos"], r):
		if u.alive and not u.flying and u.def["role"] == "combat":
			present[u.owner_id] = true
	var hold: Dictionary = ev["hold"]
	if present.size() == 1:
		var pid: int = present.keys()[0]
		hold[pid] = float(hold.get(pid, 0.0)) + delta
		for k in hold.keys():
			if k != pid:
				hold[k] = maxf(0.0, float(hold[k]) - delta * 0.5)
		ev["holder"] = pid
		if float(hold[pid]) >= need:
			_reward(pid)
	else:
		ev["holder"] = -1 if present.is_empty() else -2   # -2: umkämpft
	_show_hold(need)

## Schrift über dem Ort: wer gerade hält und wie lange noch, in der Farbe des Spielers.
func _show_hold(need: float) -> void:
	var lb = ev.get("label")
	if lb == null or not is_instance_valid(lb):
		return
	var h: int = int(ev["holder"])
	if h == -2:
		lb.text = "UMKÄMPFT"
		lb.modulate = Color(1, 0.4, 0.3)
	elif h == -1:
		lb.text = "FREI"
		lb.modulate = Color(1, 1, 1, 0.85)
	else:
		lb.text = "%s  %d / %d s" % [_who(h).to_upper(), int(float(ev["hold"][h])), int(need)]
		lb.modulate = Game.players[h]["color"].lightened(0.35)

func _reward(pid: int) -> void:
	var p: Dictionary = Game.players[pid]
	match String(ev["kind"]):
		"relic":
			p["points"] += 1
			Game.reveals.append({"pos": Vector3.ZERO, "radius": Game.HALF * 1.6, "until": Game.time + 40.0, "pid": pid})
			for u in Game.units:
				if u.alive and u.owner_id == pid:
					u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.33)
			FX.sparkle(ev["pos"] + Vector3(0, 4, 0), Color(0.5, 0.95, 1.0))
			_end("%s hat das Prisma-Echo gehalten: ein Generalspunkt, 40 s freie Sicht, Einheiten geheilt." % _who(pid), pid)
		"mercs":
			var ids := _merc_ids(String(p["faction"]))
			for i in ids.size():
				var at: Vector3 = Game.cell_center(Game.nearest_free(Game.world_to_cell(ev["pos"] + Vector3(i * 4.0 - 2.0, 0, 3.0)), 8))
				var u = Game.spawn_unit(ids[i], pid, at)
				FX.sparkle(at + Vector3(0, 2, 0), Color(1, 0.85, 0.3))
				u.cmd_move(at + Vector3(0, 0, 4.0))
			_end("%s hat die Söldner angeworben." % _who(pid), pid)

## Zwei bezahlbare Fahrzeuge aus der Fabrik der eigenen Fraktion (die schnellsten bis 900 Credits).
func _merc_ids(fac: String) -> Array:
	var cand: Array = []
	for id in Defs.units:
		var d: Dictionary = Defs.units[id]
		if d["faction"] == fac and d["built_at"] == "factory" and d["armor"] != "inf" and not d["flying"] and not d["naval"] \
				and d["weapon"] != null and float(d["cost"]) <= 900.0 and not d["hero"]:
			cand.append(d)
	cand.sort_custom(func(a, b): return float(a["speed"]) > float(b["speed"]))
	var out: Array = []
	for d in cand.slice(0, 2):
		out.append(d["id"])
	while out.size() < 2 and not out.is_empty():
		out.append(out[0])
	return out

func _who(pid: int) -> String:
	if pid == Game.human and not Game.spectator:
		return "Wir"
	return "%s (Spieler %d)" % [Game.players[pid]["name"], pid + 1]

func _end(text: String, winner: int) -> void:
	var col := Color(0.7, 1.0, 0.6) if winner == Game.human and not Game.spectator else Color(1.0, 0.8, 0.45)
	Game.notify(text, col)
	_log("ENDE " + text)
	if ev.has("node") and is_instance_valid(ev["node"]):
		ev["node"].queue_free()
	ev = {}
	Game.set_meta("event_marks", [])
	next_t = Game.time + _rng.randf_range(gap.x, gap.y)

func _spawn_event() -> void:
	var kinds: Array = KINDS.filter(func(k): return k != _last_kind)
	var kind: String = kinds[_rng.randi() % kinds.size()]
	_last_kind = kind
	var pos := _site()
	ev = {"kind": kind, "pos": pos, "until": Game.time + 180.0, "hold": {}, "holder": -1}
	Game.set_meta("event_marks", [pos])
	Audio.sfx("siren", -6.0)
	match kind:
		"drop":
			Game.notify("Nachschubabwurf! Ein Flugzeug wirft eine Kiste ab. Wer sie zuerst erreicht, bekommt 1500 Credits.", Color(1.0, 0.85, 0.4))
			ev["landed"] = false
			Game.powers._fly_plane(Color(0.75, 0.75, 0.7), pos, 0.0, &"supply_drop", [])
		"relic":
			Game.notify("Prisma-Echo! Ein Splitter leuchtet auf. Wer 25 s lang allein danebensteht, gewinnt Sicht, Heilung und einen Generalspunkt.", Color(0.55, 0.95, 1.0))
			ev["node"] = _relic(pos)
		"mercs":
			Game.notify("Söldnerlager entdeckt! Wer 6 s lang allein im Lager steht, wirbt zwei Fahrzeuge an.", Color(1.0, 0.75, 0.4))
			ev["node"] = _camp(pos)
	_log("START %s bei %s" % [kind, str(Vector2(pos.x, pos.z).round())])

func land_drop(pos: Vector3) -> void:
	if ev.is_empty() or ev.kind != "drop":
		return
	ev.landed = true
	ev.node = _crate(pos)
	FX.explosion(pos + Vector3(0, 0.5, 0), 0.4)

func restore_event(state: Dictionary) -> void:
	ev = state
	if ev.is_empty():
		return
	Game.set_meta("event_marks", [ev.pos])
	match ev.kind:
		"drop":
			if ev.landed:
				ev.node = _crate(ev.pos)
		"relic":
			ev.node = _relic(ev.pos)
		"mercs":
			ev.node = _camp(ev.pos)

## Ort: von jedem Hauptquartier aus erreichbar (die Kartenmitte ist oft ein See), möglichst gleich weit
## von allen Basen entfernt und nicht direkt neben einem Gebäude.
func _site() -> Vector3:
	var hqs: Array = []
	for b in Game.buildings:
		if b.alive and b.def["role"] == "hq":
			hqs.append(b.position)
	var cands: Array = []
	for i in 60:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(Game.HALF * 0.1, Game.HALF * 0.55)
		var c: Vector2i = Game.nearest_free(Game.world_to_cell(Vector3(cos(a) * r, 0, sin(a) * r)), 10)
		var p: Vector3 = Game.cell_center(c)
		var s := -p.length() * 0.1
		for b in Game.buildings:
			if b.alive and Game.flat_dist(b.position, p) < 30.0:
				s -= 50.0
		var ds: Array = []
		for h in hqs:
			ds.append(Game.flat_dist(h, p))
		if ds.size() >= 2:
			s -= (ds.max() - ds.min()) * 0.6
		cands.append([s, c, p])
	cands.sort_custom(func(x, y): return x[0] > y[0])
	# unter den vier fairsten erreichbaren Orten zufällig wählen, damit sich die Orte abwechseln
	var good: Array = []
	for k in cands:
		if _reachable(hqs, k[1]):
			good.append(k[2])
			if good.size() >= 4:
				break
	if not good.is_empty():
		var best: Vector3 = good[_rng.randi() % good.size()]
		best.y = Game.terrain.ground_y(best.x, best.z)
		return best
	var fb: Vector3 = cands[0][2]
	fb.y = Game.terrain.ground_y(fb.x, fb.z)
	return fb

func _reachable(hqs: Array, c: Vector2i) -> bool:
	for h in hqs:
		var a: Vector2i = Game.nearest_free(Game.world_to_cell(h), 14)
		var ids: Array = Game.astar.get_id_path(a, c, true)
		if ids.is_empty() or ids[-1] != c:
			return false
	return true

# ---------------------------------------------------------------- Darstellung

func _beacon(root: Node3D, col: Color, h := 26.0) -> void:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.35
	cy.bottom_radius = 0.6
	cy.height = h
	mi.mesh = cy
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.28)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = h * 0.5
	root.add_child(mi)
	var tw := mi.create_tween().set_loops()
	tw.tween_property(m, "albedo_color:a", 0.1, 0.9)
	tw.tween_property(m, "albedo_color:a", 0.32, 0.9)

func _mat(col: Color, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m

func _box(root: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	root.add_child(mi)

func _crate(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	Game.fx_root.add_child(n)
	n.position = pos
	_box(n, Vector3(1.6, 1.1, 1.6), Vector3(0, 0.55, 0), _mat(Color(0.42, 0.36, 0.22)))
	_box(n, Vector3(1.7, 0.18, 0.3), Vector3(0, 0.6, 0), _mat(Color(1.0, 0.75, 0.2), 1.5))
	_box(n, Vector3(0.3, 0.18, 1.7), Vector3(0, 0.6, 0), _mat(Color(1.0, 0.75, 0.2), 1.5))
	_beacon(n, Color(1.0, 0.8, 0.3))
	return n

func _relic(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	Game.fx_root.add_child(n)
	n.position = pos
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.2, 3.2, 1.2)
	mi.mesh = pm
	mi.material_override = _mat(Color(0.45, 0.9, 1.0), 3.0)
	mi.position.y = 2.2
	n.add_child(mi)
	var tw := mi.create_tween().set_loops()
	tw.tween_property(mi, "rotation:y", TAU, 5.0).from(0.0)
	_box(n, Vector3(3.0, 0.4, 3.0), Vector3(0, 0.2, 0), _mat(Color(0.3, 0.32, 0.35)))
	var ring = SelRing.make(12.0, Color(0.5, 0.95, 1.0))
	ring.visible = true
	n.add_child(ring)
	_beacon(n, Color(0.5, 0.95, 1.0), 34.0)
	ev["label"] = _label(n, 7.0)
	return n

func _label(root: Node3D, h: float) -> Label3D:
	var lb := Label3D.new()
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.font_size = 64
	lb.outline_size = 14
	lb.pixel_size = 0.012
	lb.position.y = h
	lb.text = "FREI"
	root.add_child(lb)
	return lb

func _camp(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	Game.fx_root.add_child(n)
	n.position = pos
	var cloth := _mat(Color(0.55, 0.45, 0.3))
	_box(n, Vector3(3.2, 1.6, 2.4), Vector3(-2.5, 0.8, 0), cloth)
	_box(n, Vector3(2.4, 1.3, 2.0), Vector3(2.6, 0.65, 1.0), cloth)
	_box(n, Vector3(0.12, 4.0, 0.12), Vector3(0, 2.0, -2.0), _mat(Color(0.3, 0.25, 0.2)))
	_box(n, Vector3(1.4, 0.8, 0.05), Vector3(0.7, 3.5, -2.0), _mat(Color(0.9, 0.7, 0.2), 0.8))
	var ring = SelRing.make(8.0, Color(1.0, 0.75, 0.35))
	ring.visible = true
	n.add_child(ring)
	_beacon(n, Color(1.0, 0.75, 0.35))
	ev["label"] = _label(n, 6.0)
	return n
