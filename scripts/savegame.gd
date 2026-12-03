extends RefCounted
## Spielstände für freie Gefechte gegen die KI. F5 speichert schnell, F9 lädt den letzten Schnellstand.
## Gespeichert werden Einstellungen, Spieler, Einheiten, Gebäude, Vorkommen, KI, Ereignisse, Nebel und Zufall.
## Einfache Werte aller Skriptvariablen wandern von selbst mit; Verweise auf Spielobjekte werden als Nummer abgelegt.
## Nicht gespeichert: fliegende Geschosse, laufende Zünder und ein gerade offenes Kartenereignis.
## Nicht möglich in Missionen, im Mehrspieler, in Wiederholungen und bei Küstenkontrolle.
## Laden baut die Partie neu auf (Szene neu, Karte erzeugen) und setzt dann den Zustand ein.

const DIR := "user://spielstaende"
const FORMAT := 1
const QUICK := "schnell"
const Upgrades = preload("res://scripts/upgrades.gd")

# Darstellung oder aus Defs: entsteht beim Aufbau neu
const SKIP_UNIT := ["def", "model", "body", "turret", "ring", "muzzle_local", "radius", "ring_r", "ring_rz", "selected",
	"_recoil_tw", "_turret_rest", "_stealth_shown", "position", "is_unit", "is_building", "is_depot"]
const SKIP_BUILDING := ["def", "model", "body", "turret", "spin", "ring", "muzzle_local", "radius", "half", "height", "cells",
	"center_cell", "scaffold", "selected", "_service_state", "is_unit", "is_building", "is_depot"]
const GAME_VARS := ["time", "rain", "rain_target", "last_alert_pos", "_alert_t", "last_combat_pos", "last_combat_t",
	"_fog_t", "_vic_t", "difficulty", "sight_mult"]

static func why_not() -> String:
	if not Game.running or Game.game_over:
		return "Gerade läuft keine Partie."
	if Game.mission != null:
		return "In Missionen lässt sich noch nicht speichern."
	if Game.lockstep.online or Game.lockstep.replaying:
		return "Im Mehrspieler und in Wiederholungen lässt sich nicht speichern."
	if Game.coastal_control != null:
		return "Bei Küstenkontrolle lässt sich noch nicht speichern."
	return ""

# ---------------------------------------------------------------- Werte verpacken

## Objekte werden zu Nummern, Zufallsgeneratoren zu Startwert und Stand. Nicht Speicherbares liefert [false, null].
static func _pack(v) -> Array:
	match typeof(v):
		TYPE_OBJECT:
			if v == null:
				return [true, null]
			if not is_instance_valid(v):
				return [true, null]
			if v is RandomNumberGenerator:
				return [true, {"@rng": [v.seed, v.state]}]
			if v is Node and v.has_meta("nid"):
				return [true, {"@nid": int(v.get_meta("nid"))}]
			return [false, null]
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return [false, null]
		TYPE_ARRAY:
			var out: Array = []
			for x in v:
				var p := _pack(x)
				if not p[0]:
					return [false, null]
				out.append(p[1])
			return [true, out]
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				var p := _pack(v[k])
				if not p[0]:
					return [false, null]
				d[k] = p[1]
			return [true, d]
	return [true, v]

static func _unpack(v):
	if v is Dictionary:
		if v.has("@nid"):
			return Game.obj(int(v["@nid"]))
		if v.has("@rng"):
			var r := RandomNumberGenerator.new()
			r.seed = v["@rng"][0]
			r.state = v["@rng"][1]
			return r
		var d := {}
		for k in v:
			d[k] = _unpack(v[k])
		return d
	if v is Array:
		var out: Array = []
		for x in v:
			var y = _unpack(x)
			# ein Verweis auf ein inzwischen verschwundenes Objekt fällt aus Listen heraus
			if y == null and x != null:
				continue
			out.append(y)
		return out
	return v

static func _vars(o: Object, skip: Array) -> Dictionary:
	var out := {}
	for p in o.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or skip.has(p["name"]):
			continue
		var q := _pack(o.get(p["name"]))
		if q[0]:
			out[p["name"]] = q[1]
	return out

static func _apply(o: Object, d: Dictionary) -> void:
	for k in d:
		var v = _unpack(d[k])
		var cur = o.get(k)
		if cur is Array and v is Array:
			cur.assign(v)   # behält typisierte Listen
		else:
			o.set(k, v)

static func _metas(o: Object) -> Dictionary:
	var out := {}
	for m in o.get_meta_list():
		var q := _pack(o.get_meta(m))
		if m != "nid" and not String(m).begins_with("_") and q[0]:
			out[String(m)] = q[1]
	return out

# ---------------------------------------------------------------- Speichern

static func snapshot(main) -> Dictionary:
	var us: Array = []
	for u in Game.units:
		if is_instance_valid(u) and u.alive:
			us.append({"id": u.def["id"], "pid": u.owner_id, "nid": Game.nid(u), "pos": u.position, "vars": _vars(u, SKIP_UNIT), "meta": _metas(u)})
	var bs: Array = []
	for b in Game.buildings:
		if is_instance_valid(b) and b.alive:
			bs.append({"id": b.def["id"], "pid": b.owner_id, "nid": Game.nid(b), "cell": b.center_cell, "complete": b.complete,
				"vars": _vars(b, SKIP_BUILDING)})
	var ds: Array = []
	for dp in Game.depots:
		ds.append({"nid": Game.nid(dp), "supply": dp.supply, "alive": dp.alive})
	var g := {}
	for k in GAME_VARS:
		g[k] = Game.get(k)
	var ais := {}
	for n in main.get_children():
		if String(n.name).begins_with("AI_"):
			ais[String(n.name)] = _vars(n, [])
	var events := {}
	var ev = main.get_node_or_null("SkirmishEvents")
	if ev != null:
		events = _vars(ev, ["ev"])
	var posts := {}
	if Game.outposts != null and is_instance_valid(Game.outposts):
		posts = {"tick": Game.outposts._tick, "sites": Game.outposts.sites.map(func(s): return [s["kind"], s["owner"], s["by"], s["t"]])}
	var players: Array = _pack(Game.players)[1]
	return {"format": FORMAT, "cfg": main.match_cfg, "map": Game.map_spec, "date": Time.get_datetime_string_from_system().replace("T", " ").substr(0, 16),
		"game": g, "rng": [Game.rng.seed, Game.rng.state], "next_nid": Game._next_nid, "players": players, "reveals": _pack(Game.reveals)[1],
		"fog": Game.fog_exp, "units": us, "buildings": bs, "depots": ds, "ai": ais, "events": events, "posts": posts,
		"review": [Game.battle_review.snapshots, Game.battle_review.events, Game.battle_review._next_sample],
		"cam": [Game.cam.position, Game.cam.yaw, Game.cam.dist_target], "sum": Game.lockstep.checksum()}

## Liefert den Grund, wenn es nicht ging, sonst leeren Text.
static func save(main, slot := "") -> String:
	var why := why_not()
	if why != "":
		return why
	DirAccess.make_dir_recursive_absolute(DIR)
	var name := slot if slot != "" else Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	# erst fertig schreiben, dann umbenennen: ein Abbruch zerstört keinen alten Stand
	var tmp := "%s/%s.tmp" % [DIR, name]
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return "Der Spielstand ließ sich nicht schreiben."
	f.store_var(snapshot(main))
	f.close()
	if DirAccess.rename_absolute(tmp, path_of(name)) != OK:
		return "Der Spielstand ließ sich nicht schreiben."
	return ""

static func path_of(name: String) -> String:
	return "%s/%s.sfs" % [DIR, name]

## Neueste zuerst.
static func files() -> Array:
	if not DirAccess.dir_exists_absolute(DIR):
		return []
	var out: Array = []
	for n in DirAccess.get_files_at(DIR):
		if n.ends_with(".sfs"):
			out.append(DIR + "/" + n)
	out.sort_custom(func(a, b): return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return out

# ---------------------------------------------------------------- Laden

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d = f.get_var(false)
	if not d is Dictionary or int(d.get("format", 0)) != FORMAT:
		return {}
	for u in d["units"]:
		if not Defs.units.has(u["id"]):
			return {}
	for b in d["buildings"]:
		if not Defs.buildings.has(b["id"]):
			return {}
	return d

## Laden von überall: Szene neu, main.gd ruft danach restore auf.
static func request(path: String) -> String:
	if load_file(path).is_empty():
		return "Der Spielstand fehlt oder passt nicht zu dieser Version."
	Game.pending_load = path
	var tree: SceneTree = Game.get_tree()
	tree.paused = false
	tree.reload_current_scene()
	return ""

## Nach start_match: Startaufstellung räumen und den gespeicherten Zustand einsetzen.
static func restore(main, d: Dictionary) -> void:
	for u in Game.units.duplicate():
		Game.remove_object(u)
		u.alive = false
		u.queue_free()
	for b in Game.buildings.duplicate():
		Game.set_cells(b.cells, false)
		Game.set_occ(b.cells, false)
		Game.remove_object(b)
		b.alive = false
		b.queue_free()
	Game._by_nid.clear()
	for i in Game.players.size():
		var sp: Dictionary = d["players"][i]
		for k in sp:
			Game.players[i][k] = sp[k]
	for i in mini(Game.depots.size(), d["depots"].size()):
		var dp = Game.depots[i]
		var s: Dictionary = d["depots"][i]
		dp.supply = float(s["supply"])
		dp.alive = bool(s["alive"])
		dp.take(0.0)   # sichtbare Kisten anpassen
		_bind(dp, int(s["nid"]))
	var made: Array = []
	for s in d["buildings"]:
		var b = Game.spawn_building(s["id"], int(s["pid"]), s["cell"], bool(s["complete"]))
		_bind(b, int(s["nid"]))
		made.append([b, s])
	for s in d["units"]:
		var u = Game.spawn_unit(s["id"], int(s["pid"]), s["pos"])
		_bind(u, int(s["nid"]))
		made.append([u, s])
	# erst wenn alle Objekte stehen, lassen sich die Verweise auflösen
	for m in made:
		var o = m[0]
		_apply(o, m[1]["vars"])
		for k in m[1].get("meta", {}):
			o.set_meta(k, _unpack(m[1]["meta"][k]))
		if o.is_unit:
			o.position = m[1]["pos"]
			o.body.visible = o.garrison < 0
			o.transform.basis = Basis(Vector3.UP, o.heading)
			if o.stealthed:
				o.stealthed = false
				o._set_stealth(true)
		else:
			if not o.complete:
				o.body.scale = Vector3(1, lerpf(0.05, 1.0, o.progress), 1)
			elif o.hp < o.max_hp:
				load("res://scripts/bld_wreck.gd").damage_look(o.body, o.hp / o.max_hp)
	for k in d["game"]:
		Game.set(k, d["game"][k])
	Game._next_nid = int(d["next_nid"])
	Game.reveals.assign(_unpack(d["reveals"]))
	Game.fog_exp = d["fog"]
	Game.battle_review.snapshots.assign(d["review"][0])
	Game.battle_review.events.assign(d["review"][1])
	Game.battle_review._next_sample = d["review"][2]
	for n in d["ai"]:
		var ai = main.get_node_or_null(n)
		if ai != null:
			_apply(ai, d["ai"][n])
	var ev = main.get_node_or_null("SkirmishEvents")
	if ev != null:
		_apply(ev, d["events"])
	# Anlagen stehen nach dem Kartenaufbau am selben Ort, es fehlen nur Besitzer und Fortschritt
	if Game.outposts != null and is_instance_valid(Game.outposts) and d["posts"].has("sites"):
		Game.outposts._tick = int(d["posts"]["tick"])
		for i in mini(Game.outposts.sites.size(), d["posts"]["sites"].size()):
			var sv: Array = d["posts"]["sites"][i]
			Game.outposts.sites[i]["owner"] = sv[1]
			Game.outposts.sites[i]["by"] = sv[2]
			Game.outposts.sites[i]["t"] = sv[3]
	for p in Game.players:
		Game.recalc_power(p["id"])
	# zuletzt: der Aufbau oben hat selbst Zufall verbraucht
	Game.rng.seed = d["rng"][0]
	Game.rng.state = d["rng"][1]
	Game.cam.look_at_pos(d["cam"][0])
	Game.cam.yaw = d["cam"][1]
	Game.cam.dist_target = d["cam"][2]
	Game.update_fog()
	var now: int = Game.lockstep.checksum()
	print("SPIELSTAND geladen: t=%d, Prüfsumme %s" % [int(Game.time), "gleich" if now == int(d["sum"]) else "ANDERS"])
	if OS.get_cmdline_user_args().has("--verbose"):
		_diff("", d, snapshot(main), [0])
	Game.notify("Spielstand vom %s geladen." % d["date"], Color(0.7, 1.0, 0.6))

static func _bind(o, id: int) -> void:
	Game._by_nid.erase(Game.nid(o))
	o.set_meta("nid", id)
	Game._by_nid[id] = o

# ---------------------------------------------------------------- Menü

static func open_menu(hud) -> void:
	var layer = hud._dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	var p = hud._center_panel(layer, 560)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(hud._label("Spiel laden", 26, Color(1, 1, 1)))
	var all := files()
	if all.is_empty():
		v.add_child(hud._label("Noch kein Spielstand. Im Gefecht speichert F5.", 15))
	for path in all.slice(0, 8):
		var d := load_file(path)
		var txt := "Nicht lesbar oder aus einer anderen Version"
		if not d.is_empty():
			var t := int(d["game"]["time"])
			var fac: String = Defs.factions[d["players"][0]["faction"]]["name"]
			txt = "%s%s · %s · %s · %d:%02d" % ["Schnellstand · " if path.get_file().begins_with(QUICK) else "", d["date"], fac, d["map"]["name"], t / 60, t % 60]
		var b = hud._button(txt, func():
			var why := request(path)
			if why != "":
				Game.notify(why, Color(1, 0.6, 0.4)), Vector2(0, 40))
		b.disabled = d.is_empty()
		v.add_child(b)
	v.add_child(HSeparator.new())
	v.add_child(hud._button("Zurück", func(): layer.queue_free(), Vector2(140, 40)))

## Testhilfe: zeigt, wo der frisch geladene Zustand vom gespeicherten abweicht.
static func _diff(at: String, a, b, n: Array) -> void:
	if n[0] > 40 or at in [".date", ".sum"]:
		return
	if a is Dictionary and b is Dictionary:
		for k in a:
			_diff("%s.%s" % [at, k], a[k], b.get(k), n)
		return
	if a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			_diff("%s[%d]" % [at, i], a[i], b[i], n)
		return
	if typeof(a) != typeof(b) or a != b:
		n[0] += 1
		print("SPIELSTAND Abweichung ", at, ": ", str(a).left(60), " -> ", str(b).left(60))
