extends Node
## Führt eine Mission aus scripts/missions.gd aus: Einsatzbesprechung, Ziele, Funksprüche, Ereignisse, Sieg und Niederlage.
## Die Oberfläche (Zielliste, Funkfenster, Besprechung, Abschluss) liegt auf einer eigenen Ebene über der Spieloberfläche.

const Missions = preload("res://scripts/missions.gd")
const FX = preload("res://scripts/fx.gd")

var m: Dictionary = {}
var main = null
var started := false
var finished := false
var result_won := false   # Ausgang der Mission, sobald finished (für die Musik)
var t0 := 0.0
var kills0 := 0
var flags := {}
var mission_rng := RandomNumberGenerator.new()
var done := {}
var fired := {}
var tags := {}
var bld_tags := {}          # Gebäude je Tag (Vorposten)
var _road: Array = []       # Landweg zwischen beiden Startpunkten, für Orte "path:0.6"
var tag_total := {}
var _survivors := []
var _veteran_button: Button
var _metro
var _incident
var _atmosphere
var _communities := {}
var _check_t := 0.0
var _mark_t := 0.0
var _objs: Array = []
var _layer: CanvasLayer
var _obj_box: VBoxContainer
var _obj_labels := {}
var _obj_history: MenuButton
var _obj_body: VBoxContainer   # einklappbarer Teil der Zielliste
var _obj_fold: Button
var _convoy_button: Button
var _radio_panel: PanelContainer
var _radio_who: Label
var _radio_text: Label
var _radio_frame: PanelContainer
var _radio_pic: TextureRect
const CinePortrait = preload("res://scripts/cine_portrait.gd")
var _live_face: CinePortrait
var _cine_closeup: TextureRect
var _expression := preload("res://scripts/radio_expression.gd").new()
var _still: TextureRect
var _still_tw: Tween
var _portrait_cache := {}
# Sprecher -> Porträtdatei unter models/story/ (tools/art/story_art.py)
const PORTRAITS := {
	"Ausbilderin Vogt": "p_vogt", "Elin Voss": "p_elin", "Falke": "p_falke", "Mira Tanaka": "p_mira", "ORAKEL": "p_orakel",
	"Unbekannte Stimme": "p_orakel", "Dr. Brandt": "p_brandt", "Henrik Aldane": "p_aldane", "Lena Voss": "p_lena",
	"Mutter Karga": "p_karga", "Ilja Wolkow": "p_wolkow", "Nastja Petrowa": "p_nastja", "Dmitri Karpow": "p_funke",
	"Irina Zeljenko": "p_irina", "Oberst Lasarew": "p_lasarew", "Hauptmann Reyes": "p_reyes",
	"Asha Karim": "p_asha", "Jago Moreau": "p_jago", "Pip": "p_pip", "Tobias Wehn": "p_wehn", "Ratte Dorn": "p_dorn",
}
var _radio_queue: Array = []
var _radio_left := 0.0
var _current_line := {}
var _win_since := -1.0   # alle Ziele erfüllt: Sieg erst, wenn der Funk ausgesprochen hat (höchstens 60 s)
var _briefing: Control = null
# Filmsequenzen (Intro, Outro): Zeitleiste aus Aktionen mit "t", Letterbox, Kamerafahrt, Titel
var _cine := false
var _cine_steps: Array = []
var _cine_t := 0.0
var _cine_i := 0
var _cine_cb: Callable = Callable()
var _cine_final: Dictionary = {}
var _cine_tweens: Array = []
var _cam_tw: Tween = null
# Inszenierte Szenen in Filmen: Darsteller existieren nur im Film und verschwinden an seinem Ende (auch beim Überspringen)
var _cine_actors: Array = []
var _follow_tag := ""
var _follow_dist := 0.0
var _follow_until := 0.0
var _bar_top: ColorRect
var _bar_bot: ColorRect
var _skip_hint: Label
var _title_box: VBoxContainer
var _title_a: Label
var _title_b: Label
var _banner_l: Label
var _flash: ColorRect
var _cam_edge := true
var _cine_end_pending := false

func setup(mission: Dictionary, main_node, restoring := false) -> void:
	m = mission
	main = main_node
	Missions.apply_order(m, main.match_config, restoring, main.args)
	if m.has("order") or m.has("legacy_route"):
		print("FELDZUG ", m.id, " ", main.match_config.campaign_order)
	Game.mission = self
	name = "MissionRunner"
	var pl: Dictionary = Game.players[0]
	pl["credits"] = float(m.get("credits", 5000))
	for k in m.get("res", {}):
		pl["res"][k] = float(m["res"][k])
	var uses_power: bool = Defs.factions[pl["faction"]]["uses_power"]
	for o in m["objectives"]:
		if o.get("if_power", false) and not uses_power:
			continue
		_objs.append(o)
	if m.get("ai", "off") == "off":
		_set_ai(false)
	_build_ui()
	if not restoring:
		mission_rng.seed = randi()
		for a in m.get("setup", []):
			_do(a)
		if m.id != "c2":
			Missions.Veterans.deploy(self)
	# Partikel und Beleuchtung erst nach der Startaufstellung erstellen.
	if m.has("metro_scene"):
		_metro = preload("res://scripts/campaign_stage.gd").new()
		add_child(_metro)
		_metro.setup(self)
	if m.kind == "campaign":
		_atmosphere = preload("res://scripts/campaign_atmosphere.gd").new()
		add_child(_atmosphere)
		_atmosphere.setup(self)
	const Incident = preload("res://scripts/campaign_incident.gd")
	if Incident.CALLS.has(m.id):
		if not restoring:
			main.match_config.field_call = true
		if main.match_config.get("field_call", false):
			var slot := MarginContainer.new()
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_layer.add_child(slot)
			slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			slot.add_theme_constant_override("margin_right", 16)
			slot.add_theme_constant_override("margin_bottom", 132)
			_incident = Incident.new()
			slot.add_child(_incident)
			_incident.setup(self)

func begin() -> void:
	# Die Einstiegshilfe der Skirmish-Oberfläche ist hier überflüssig, die Missionsziele übernehmen sie.
	Game.hud._opening_complete = true
	Game.hud.opening_hint.hide()
	t0 = Game.time
	print("MISSION %s: Start (%s)" % [m["id"], m["title"]])
	kills0 = int(Game.players[0]["kills"])
	print("MISSION %s: Start %s Gegner %s Abstand %d" % [m["id"], str(Game.players[0]["start"]), str(Game.players[1]["start"]), int(Game.flat_dist(Game.players[0]["start"], Game.players[1]["start"]))])
	if main.args.has("missioncheck"):
		# Prüft, dass alle Bedingungen auswertbar sind (auch spätere), und gibt die Werte aus
		for o in _objs:
			print("CHECK %s Ziel %s = %s" % [m["id"], o["id"], str(_cond(o["c"]))])
		var roles := {}
		for b in Game.buildings:
			if b.owner_id == 0:
				roles[b.def["role"]] = int(roles.get(b.def["role"], 0)) + 1
		print("CHECK %s Gebaeude %s | eigene Einheiten %d | Gegner Einheiten %d | Tags %s" % [m["id"], str(roles), _mine(func(u): return true).size(), Game.units.filter(func(u): return u.owner_id == 1).size(), str(tag_total)])
		for l in m.get("lose", []):
			print("CHECK %s Niederlage = %s" % [m["id"], str(_cond(l["c"]))])
		for ev in m.get("events", []):
			print("CHECK %s Ereignis = %s" % [m["id"], str(_cond(ev["when"]))])
	if main.args.has("missioncheck"):
		_audit_land(m, [])
	if main.args.has("missionauto"):
		if main.args.has("cine"):
			_play_cine(m.get("intro", []), _begin_play)
		else:
			started = true
			_refresh_objectives()
		return
	_show_briefing()

# ---------------------------------------------------------------- Hilfen

## Kartenprüfung: findet alle Ortsangaben ["me"|"en"|"mid", x, z] der Mission, die im Wasser oder auf zu steilem Grund liegen,
## und schlägt den nächsten trockenen Punkt vor. Die Karte muss zur Handlung passen: Ziele, Spawns und Kamerapunkte gehören an Land.
func _audit_land(node, path: Array) -> void:
	if node is Dictionary:
		for k in node.keys():
			if path.is_empty() and str(k) == "map":
				continue   # die Orte der Karte stehen selbst auf blockierten Zellen
			_audit_land(node[k], path + [str(k)])
	elif node is Array:
		if node.size() == 3 and node[0] is String and (["me", "en", "mid"].has(node[0]) or String(node[0]).begins_with("site:")) and (node[1] is float or node[1] is int) and (node[2] is float or node[2] is int):
			if String(node[0]).begins_with("site:") and not Game.sites.has(String(node[0]).substr(5)):
				push_error("MISSION %s %s: unbekannter Ortsanker %s" % [m["id"], "/".join(path), node[0]])
				return
			if not _dry(_anchor(node[0]) + Vector3(float(node[1]), 0, float(node[2]))):
				var base := _anchor(node[0])
				var best = null
				var bd := 1e9
				var r := 2.0
				while r <= 60.0 and best == null:
					for i in 24:
						var a := TAU * float(i) / 24.0
						var q := base + Vector3(float(node[1]) + cos(a) * r, 0, float(node[2]) + sin(a) * r)
						if _dry(q) and r < bd:
							bd = r
							best = [node[0], int(round(float(node[1]) + cos(a) * r)), int(round(float(node[2]) + sin(a) * r))]
					r += 2.0
				var pp := _anchor(node[0]) + Vector3(float(node[1]), 0, float(node[2]))
				var why := "Wasser" if Game.terrain.height_at(pp.x, pp.z) <= Terrain_WATER_Y + 0.5 else ("Baum" if Game.terrain.tree_cells.has(Game.world_to_cell(pp)) else "Hang/Rand/unerreichbar")
				print("WASSER %s %s: %s %s, naechstes freies Land: %s" % [m["id"], "/".join(path), str(node), why, str(best)])
		else:
			for i in node.size():
				_audit_land(node[i], path + [str(i)])

func _dry(p: Vector3) -> bool:
	if Game.terrain.height_at(p.x, p.z) <= Terrain_WATER_Y + 0.5:
		return false
	var cx := int(floor((p.x + Game.HALF) / 2.0))
	var cz := int(floor((p.z + Game.HALF) / 2.0))
	return Game.terrain.blocked[clampi(cz, 0, Game.GRID - 1) * Game.GRID + clampi(cx, 0, Game.GRID - 1)] == 0

const Terrain_WATER_Y := -0.6

func _faction(side: String) -> String:
	return Game.players[0 if side == "me" else 1]["faction"]

func _def_id(side: String, key: String) -> String:
	return key if Defs.units.has(key) else _faction(side) + "_" + key

func _anchor(a: String) -> Vector3:
	if a.begins_with("path:"):
		return _road_point(float(a.substr(5)))
	if a.begins_with("site:"):
		var key := a.substr(5)
		if Game.sites.has(key):
			return Game.sites[key]
		push_error("MISSION %s: unbekannter Ortsanker %s" % [m["id"], a])
	var p0: Vector3 = Game.players[0]["start"]
	var p1: Vector3 = Game.players[1]["start"]
	match a:
		"en":
			return p1
		"mid":
			return (p0 + p1) * 0.5
	return p0

## Punkt auf dem Landweg vom eigenen zum gegnerischen Start (0..1); der Weg wird einmal berechnet und bleibt fest.
func _road_point(k: float) -> Vector3:
	var p0: Vector3 = Game.players[0]["start"]
	var p1: Vector3 = Game.players[1]["start"]
	if _road.is_empty():
		_road = [p0] + Game.find_path(p0, p1)
		if _road.size() < 2:
			_road = [p0, p1]
	var total := 0.0
	for i in range(1, _road.size()):
		total += Game.flat_dist(_road[i - 1], _road[i])
	var left := total * clampf(k, 0.0, 1.0)
	for i in range(1, _road.size()):
		var d: float = Game.flat_dist(_road[i - 1], _road[i])
		if left <= d:
			return (_road[i - 1] as Vector3).lerp(_road[i], left / maxf(d, 0.01))
		left -= d
	return _road[-1]

func _pos(spec: Array) -> Vector3:
	var p = _anchor(String(spec[0])) + Vector3(float(spec[1]), 0, float(spec[2]))
	p.y = Game.terrain.ground_y(p.x, p.z)
	return p

func _set_ai(on: bool) -> void:
	for p in Game.players:
		if p["ai"]:
			var node = main.get_node_or_null("AI_%d" % p["id"])
			if node != null:
				node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func _mine(filter: Callable) -> Array:
	return Game.units.filter(func(u): return u.owner_id == 0 and u.alive and filter.call(u))

# ---------------------------------------------------------------- Bedingungen

func _cond(c: Dictionary) -> bool:
	match String(c["t"]):
		"produced":
			return int(flags.get("factory_output", 0)) >= c.n
		"build":
			var n = 0
			for b in Game.buildings:
				if b.owner_id == 0 and b.alive and b.complete and b.def["role"] == c["role"]:
					n += 1
			return n >= int(c.get("n", 1))
		"units":
			var id: String = _def_id("me", c["key"])
			return _mine(func(u): return u.def["id"] == id).size() >= int(c.get("n", 1))
		"count", "tag_dead", "tag_reach", "pickups":
			var amount := _objective_amount(c)
			if c.get("regroup", false):
				return amount >= c.n and amount == _alive(c.tag).size()
			return amount >= int(c.get("n", 1)) and amount <= int(c.get("max_units", amount))
		"credits":
			return float(Game.players[0]["credits"]) >= float(c["n"])
		"selected":
			var us = Game.ctrl.selected_units()
			if c.get("role", "any") != "any":
				us = us.filter(func(u): return u.def["role"] == c["role"])
			return us.size() >= int(c.get("n", 1))
		"reach":
			var at: Vector3 = _pos(c["at"])
			var r: float = float(c.get("r", 8.0))
			var who: String = String(c.get("who", "any"))
			for u in _mine(func(u): return true):
				if who == "ground" and (u.def.role != "combat" or u.flying or u.naval):
					continue
				if who == "dozer" and u.def["role"] != "dozer":
					continue
				if who.begins_with("tag:") and not tags.get(who.substr(4), []).has(u):
					continue
				if Game.flat_dist(u.position, at) <= r:
					return true
			return false
		"kills":
			return int(Game.players[0]["kills"]) - kills0 >= int(c["n"])
		"res":
			return float(Game.players[0]["res"][c["k"]]) >= float(c["n"])
		"time":
			return Game.time - t0 >= float(c["s"])
		"group":
			return Game.ctrl.groups.has(int(c["g"])) and not Game.ctrl.groups[int(c["g"])].is_empty()
		"ui":
			return Game.hud.powers_panel.visible
		"flag":
			return flags.has(c["f"])
		"completed":
			return done.has(c.id)
		"tag_hurt":
			for u in _alive(c["tag"]):
				if u.hp < u.max_hp * float(c.get("frac", 0.99)):
					return true
			return false
		"since":
			return flags.has(c["f"]) and Game.time - float(flags[c["f"]]) >= float(c["s"])
		"station_time":
			if c.get("retain", false):
				return float(flags.get(c.key, 0.0)) >= c.s and _cond(c.presence)
			return flags.has(c.key) and Game.time - float(flags[c.key]) >= float(c.s)
		"not":
			return not _cond(c["c"])
		"all":
			for x in c["c"]:
				if not _cond(x):
					return false
			return true
		"any":
			for x in c["c"]:
				if _cond(x):
					return true
			return false
		"tag_alive":
			return _alive(c["tag"]).size() >= int(c.get("n", 1))
		"bld_dead":
			var blds: Array = bld_tags.get(c["tag"], [])
			return blds.all(func(b): return not is_instance_valid(b) or not b.alive)
	return false

func _arrivals(tag: String, spec: Array, radius: float) -> Array:
	var center := _pos(spec)
	return _alive(tag).filter(func(u): return Game.flat_dist(u.position, center) <= radius)

func _objective_amount(c: Dictionary) -> int:
	match String(c["t"]):
		"pickups":
			return c.ids.filter(func(id): return done.has(id)).size()
		"tag_reach":
			return _arrivals(c.tag, c.at, c.get("r", 10.0)).size()
		"tag_dead":
			return int(tag_total.get(c["tag"], 0)) - _alive(c["tag"]).size()
		"credits":
			return floori(Game.players[0]["credits"])
	var role: String = c.get("role", "combat")
	var units := _mine(func(u): return u.def["role"] == role and (not c.has("flying") or u.flying == c["flying"]) and (not c.has("naval") or u.naval == c["naval"]))
	if c.has("at"):
		var center := _pos(c.at)
		units = units.filter(func(u): return Game.flat_dist(u.position, center) <= c.r)
	return units.size()

func _alive(tag: String) -> Array:
	return tags.get(tag, []).filter(func(u): return is_instance_valid(u) and u.alive)

# ---------------------------------------------------------------- Aktionen

func _do(a: Dictionary) -> void:
	match String(a["do"]):
		"veterans":
			Missions.Veterans.deploy(self)
		"radio":
			_radio_queue.append(a)
		"combat_alert":
			Music.combat_alert()
		"flag":
			flags[a["f"]] = Game.time
		"register":
			# Nur tatsächlich eingetroffene Fahrzeuge erhalten den Folgeauftrag.
			var group: Array = tags.get(a.tag, [])
			for u in _arrivals(a.source, a.at, a.r):
				if not group.has(u):
					group.append(u)
					if a.has("name"):
						u.def = u.def.duplicate()
						u.def.name = a.name
			tags[a.tag] = group
			tag_total[a.tag] = group.size()
		"ai":
			_set_ai(bool(a.get("on", true)))
		"cam":
			Game.cam.look_at_pos(_pos(a["at"]))
		"marker":
			FX.marker(_pos(a["at"]), Color(1.0, 0.85, 0.3))
		"reveal":
			Game.explore(_pos(a["at"]), float(a.get("r", 30.0)))
		"build":
			_spawn_building(a)
		"spawn":
			_spawn_units(a)
		"militia":
			var volunteers: Dictionary = a.duplicate()
			volunteers["side"] = "me"
			_spawn_units(volunteers)
		"convoy":
			var spread: float = float(a.get("spread", 6.0))
			for u in _alive(a["tag"]):
				var destination := _pos(a["to"]) + Vector3(mission_rng.randf_range(-spread, spread), 0, mission_rng.randf_range(-spread, spread))
				if a.has("via"):
					u.cmd_move(_pos(a["via"]))
					u.march_to(destination, false, true, 0.0)
				else:
					u.cmd_move(destination)
		"cam_to":
			_cam_to(a)
		"still":
			_show_still(String(a["id"]), float(a.get("secs", 8.0)))
		"title":
			_title(String(a.get("text", "")), String(a.get("sub", "")), float(a.get("secs", 4.5)))
		"banner":
			_banner(String(a.get("text", "")), float(a.get("secs", 3.2)), a.get("col", Color(1.0, 0.85, 0.4)))
			Music.mission_banner(String(a.get("text", "")), a.get("col", Color(1.0, 0.85, 0.4)))
		"shake":
			Game.cam.shake(float(a.get("n", 1.4)), Game.cam.position)
		"flash":
			_flash_screen(a.get("col", Color(1, 1, 1)), float(a.get("secs", 0.7)))
		"sfx":
			Audio.sfx(String(a["name"]), float(a.get("db", 0.0)))
			if a["name"] == "siren":
				Music.mission_siren()
		"hour":
			Game.daynight.configure(float(a["h"]), 0.0)
		"weather":
			Game.set_rain(float(a.get("rain", 0.0)))
		"explode":
			var ep: Vector3 = _target_pos(a)
			FX.explosion(ep, float(a.get("size", 2.0)))
			Audio.sfx("explosion", float(a.get("db", 0.0)))
			Game.cam.shake(float(a.get("n", 1.2)), ep)
		"end":
			_cine_end_pending = true
		"actor":      # wie spawn, aber nur für den Film: unverwundbar wählbar, verschwindet am Filmende
			var before: int = Game.units.size()
			_spawn_units(a)
			for k in range(before, Game.units.size()):
				var au = Game.units[k]
				au.set_meta("cine_actor", true)
				if a.get("invulnerable", false):
					au.max_hp *= 50.0
					au.hp = au.max_hp
				_cine_actors.append(au)
			print("CINE Darsteller %s: %d" % [String(a.get("tag", "")), Game.units.size() - before])
		"move":       # [tag] nach [to], mit "attack": true als Angriffsmarsch
			var mv: Array = _alive(a["tag"])
			var dst: Vector3 = _pos(a["to"])
			for k in mv.size():
				var off := Vector3((k % 4) * 3.0 - 4.5, 0, (k / 4) * 3.0)
				mv[k].cmd_move(dst + off, bool(a.get("attack", false)))
		"attack":     # [tag] greift [target] (Tag) an
			var tgs: Array = _alive(a["target"])
			if not tgs.is_empty():
				for u in _alive(a["tag"]):
					var tt = tgs[mission_rng.randi() % tgs.size()]
					if u.can_target(tt):
						u.cmd_attack(tt)
					else:
						u.cmd_move(tt.position, true)
		"follow":     # Kamera folgt [tag] für [secs] Sekunden
			_follow_tag = String(a["tag"])
			_follow_dist = float(a.get("dist", Game.cam.dist_target))
			_follow_until = _cine_t + float(a.get("secs", 4.0))
			if _cam_tw != null and _cam_tw.is_valid():
				_cam_tw.kill()
			var fy: float = deg_to_rad(float(a.get("yaw", rad_to_deg(Game.cam.yaw))))
			var fp: float = deg_to_rad(float(a.get("pitch", rad_to_deg(Game.cam.pitch))))
			var ftw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
			ftw.tween_property(Game.cam, "yaw", fy, 1.2)
			ftw.tween_property(Game.cam, "pitch", fp, 1.2)
			ftw.tween_property(Game.cam, "dist_target", _follow_dist, 1.2)
			_cine_tweens.append(ftw)
		"orbit":      # Kamera kreist um ihren Blickpunkt: [deg] Grad in [secs] Sekunden
			var otw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			otw.tween_property(Game.cam, "yaw", Game.cam.yaw + deg_to_rad(float(a.get("deg", 60.0))), float(a.get("secs", 6.0)))
			_cine_tweens.append(otw)
		"fade":       # Abblende: "to": 1 = schwarz, 0 = Bild, über [secs]
			var ftw2 = create_tween()
			ftw2.tween_property(_flash, "color", Color(0, 0, 0, float(a.get("to", 1.0))), float(a.get("secs", 1.0)))
			_cine_tweens.append(ftw2)
		"heal":
			for u in _alive(a["tag"]):
				u.hp = u.max_hp
		"guard":      # Hauptfigur wartet: wird nicht beschossen und schießt nicht, bis "on": false kommt
			for u in _alive(a["tag"]):
				if a["on"]:
					u.set_meta("truce", true)
					u.set_meta("guard_weapon", u.weapon)
					u.weapon = null
				elif u.has_meta("guard_weapon"):
					u.weapon = u.get_meta("guard_weapon")
					u.remove_meta("guard_weapon")
					u.remove_meta("truce")
		"truce":
			for u in _alive(a["tag"]):
				u.set_meta("truce", true)
		"kill":
			var left: int = int(a.get("n", 1))
			for u in _alive(a["tag"]):
				if left <= 0:
					break
				Game.apply_damage(u, 99999.0, "rocket", 1, null)
				left -= 1
		"win":
			_finish(true, String(a.get("text", "")))
		"lose":
			_finish(false, String(a.get("text", "")))

func _spawn_units(a: Dictionary) -> void:
	var side: String = a.get("side", "me")
	var owner = 0 if side == "me" else 1
	var base: Vector3 = _pos(a["at"])
	var id: String = _def_id(side, a["def"])
	if side == "neutral":
		var community: String = a.get("community", "Siedler")
		if not _communities.has(community):
			var p: Dictionary = Game.add_player("shadow", false, base)
			p["neutral"] = true
			p["name"] = community
			p["color"] = Color(0.7, 0.66, 0.51)
			_communities[community] = p["id"]
		owner = _communities[community]
	var spread: float = float(a.get("spread", 5.0))
	var made: Array = []
	var naval: bool = Defs.units[id]["naval"]
	for i in int(a.get("n", 1)):
		var p = base + Vector3(mission_rng.randf_range(-spread, spread), 0, mission_rng.randf_range(-spread, spread))
		var c = Game.nearest_free(Game.world_to_cell(p), 14, naval)
		var u = Game.spawn_unit(id, owner, Game.cell_center(c), a.get("tag", ""))
		u.heading = 0.0
		made.append(u)
		if a.has("speed") or a.has("name"):
			u.def = u.def.duplicate()
			u.def["speed"] = float(u.def["speed"]) * float(a.get("speed", 1.0))
			u.def["name"] = a.get("name", u.def["name"])
		if a.has("hp"):
			u.max_hp = float(u.max_hp) * float(a["hp"])
			u.hp = u.max_hp
		if a.has("dmg") and u.weapon != null:
			u.weapon = u.weapon.duplicate()
			u.weapon["dmg"] = float(u.weapon["dmg"]) * float(a["dmg"])
		if side == "neutral" or a.get("truce", false):
			u.set_meta("truce", true)
		if u.has_meta("truce") or a.get("unarmed", false):
			u.weapon = null
		if a.has("tag"):
			tags[a["tag"]] = tags.get(a["tag"], []) + [u]
			tag_total[a["tag"]] = int(tag_total.get(a["tag"], 0)) + 1
		if a.has("attack_at") or a.get("attack", false):
			var destination: Vector3 = _pos(a.attack_at) if a.has("attack_at") else Game.players[0]["start"]
			u.cmd_move(destination + Vector3(mission_rng.randf_range(-4, 4), 0, mission_rng.randf_range(-4, 4)), true)
		if a.has("attack_tag"):
			var tg = _alive(a["attack_tag"])
			if tg.is_empty() and owner == 1:
				# die gemeinte Truppe ist gefallen: auf die übrigen Kampfeinheiten losgehen statt stehen zu bleiben
				tg = _mine(func(x): return x.def["role"] == "combat" and not x.flying and not x.has_meta("truce"))
			if not tg.is_empty():
				u.cmd_move(tg[mission_rng.randi() % tg.size()].position, true)
	if side == "me" and a.get("do") != "actor":
		Game.explore(base, 20.0)

func _spawn_building(a: Dictionary) -> void:
	var side: String = a.get("side", "me")
	var owner = 0 if side == "me" else 1
	var id: String = _faction(side) + "_" + String(a["role"])
	if not Defs.buildings.has(id):
		return
	var around: Vector3 = _pos(a["near"])
	for ring in range(0, 14):
		for j in 12:
			var ang = TAU * j / 12.0 + ring * 0.37
			var p = around + Vector3(cos(ang), 0, sin(ang)) * ring * 2.2
			var c = Game.world_to_cell(p)
			if Game.can_place(id, c, owner) == "":
				var ok = true
				for fc in Game.footprint(c, int(Defs.buildings[id]["size"]) + 1):
					if not Game.is_free(fc):
						ok = false
						break
				if ok:
					var building = Game.spawn_building(id, owner, c, true)
					if a.has("tag"):
						bld_tags[a["tag"]] = bld_tags.get(a["tag"], []) + [building]
					if a.get("harvester", false) and a["role"] == "supply":
						var harvester = Game.spawn_unit(Defs.harv_of(_faction(side)), owner, building._exit_point())
						harvester.cmd_harvest()
					Game.recalc_power(owner)
					return

# ---------------------------------------------------------------- Ablauf

## Testspieler (--missionplay): führt Missionsziele mit Spielbefehlen durch.
var _play_step := 0
var _play_t := 0.0
var _dbg_i := -1
## Gemeinsamer Testspieler für die Kapitel mit "auto"-Angaben: Helden bleiben unversehrt, Armee und Helden laufen zum
## Marker des ersten offenen Ziels, bei weiter Entfernung ruckt ein Held nach (Testhilfe).
## Truppen des Testspielers: die benannten Gruppen und alles, was im ersten Akt dazugekommen ist.
func _auto_army(cfg: Dictionary) -> Array:
	var out: Array = []
	for tg in cfg.get("move", []):
		out.append_array(_alive(tg))
	var heroes: Array = []
	for h in cfg.get("heroes", []):
		heroes.append_array(_alive(h))
	for u in _mine(func(x): return x.def["role"] == "combat" and not x.flying and not x.naval):
		if not out.has(u) and not heroes.has(u):
			out.append(u)
	return out

func _auto_generic(t: float) -> void:
	var cfg: Dictionary = m["auto"]
	for tg in cfg.get("heroes", []):
		for u in _alive(tg):
			if u.max_hp < 5000.0:
				u.max_hp *= 60.0   # Testhilfe: Helden sind im Autoplay unverwundbar
			u.hp = u.max_hp
	if int(t) % 4 != 0 or _play_step == int(t):
		return
	_play_step = int(t)
	for hh in cfg.get("heroes", []):
		for u in _alive(hh):
			if int(t) % 20 == 0:
				print("AUTO %s t=%d %s bei %s" % [m["id"], int(t), hh, str(u.position)])
	for o in _objs:
		if done.has(o["id"]):
			continue
		if o.has("mark"):
			var goal: Vector3 = _pos(o["mark"])
			for u in _auto_army(cfg):
				u.cmd_move(goal + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), u.def["role"] == "combat")
			for tg in cfg.get("heroes", []):
				for u in _alive(tg):
					u.cmd_move(goal + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
					if cfg.get("nudge", false) and Game.flat_dist(u.position, goal) > 30.0 and int(t) % 8 == 0:
						u.global_position = u.global_position.move_toward(goal, 14.0)
		elif o.has("mark_tag") or (String(o["c"]["t"]) == "not" and String(o["c"]["c"].get("t", "")) == "tag_alive"):
			# Ziel "zerschlage Gruppe X": die Armee greift die nächste lebende Einheit der Gruppe an
			var foes := _alive(String(o.mark_tag if o.has("mark_tag") else o.c.c.tag))
			if not foes.is_empty():
				for u in _auto_army(cfg):
					u.cmd_move(foes[0].position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), true)
		break

var _act_bot = null
var _west_bot = null

func _autoplay() -> void:
	var t = Game.time - t0
	if _act_bot == null:
		_act_bot = load("res://scripts/mission_act_bot.gd").new()
	if m.id == "c7" and _act_bot.tick(self, t):
		return
	if m.id in ["c2", "c3", "c4", "c7"]:
		if _west_bot == null:
			_west_bot = load("res://scripts/mission_west_bot.gd").new(self)
		_west_bot.tick(t)
		return
	if _act_bot.tick(self, t):
		return
	if m.get("expedition", false):
		_autoplay_expedition(t)
		return
	var dz = _mine(func(u): return u.def["role"] == "dozer")
	if m["id"] == "t1":
		if _play_step == 0 and t > 1.0 and not dz.is_empty():
			Game.ctrl.set_selection([dz[0]])
			_play_step = 1
		elif _play_step == 1 and t > 3.0 and not dz.is_empty():
			dz[0].cmd_move(_pos(["me", -14, 10]))
			_play_step = 2
		elif _play_step == 2 and t > 14.0:
			for r in ["supply", "power", "barracks"]:
				_spawn_building({"side": "me", "role": r, "near": ["me", 12, 12]})
			_play_step = 3
		elif _play_step == 3 and t > 18.0:
			for b in Game.buildings:
				if b.owner_id == 0 and b.def["role"] == "barracks":
					for i in 3:
						b.queue_unit(_def_id("me", "inf"))
			_play_step = 4
	elif m["id"] == "c1":
		_autoplay_port_meridian(t)
	elif m["id"] == "r1":
		if _play_step == 0 and t > 2.0:
			for r in ["supply", "power", "barracks", "factory"]:
				_spawn_building({"side": "me", "role": r, "near": ["me", 12, 12]})
			_play_step = 1
		elif _play_step == 1 and t > 6.0:
			for b in Game.buildings:
				if b.owner_id == 0 and b.def["role"] == "barracks":
					for i in 10:
						b.queue_unit(_def_id("me", "inf"))
			_play_step = 2
		elif _play_step >= 2 and t > 20.0 + 25.0 * float(_play_step - 2) and _play_step < 20:
			for b in Game.buildings:
				if b.owner_id == 0 and b.def["role"] == "barracks":
					for i in 6:
						b.queue_unit(_def_id("me", "inf"))
				elif b.owner_id == 0 and b.def["role"] == "factory":
					for i in 2:
						b.queue_unit(_def_id("me", "tank"))
			_play_step += 1
	elif m["id"] == "r2":
		for u in _alive("nastja"):
			u.hp = u.max_hp   # Testhilfe: Schutzbefohlene fallen im Autoplay nicht
		if int(t) % 4 == 0 and _play_step != int(t):
			_play_step = int(t)
			for objective in _objs:
				if done.has(objective.id):
					continue
				var goal := _objective_destination(objective)
				if not goal.is_finite():
					break
				for u in _alive("nastja"):
					u.cmd_move(goal)
					if Game.flat_dist(u.position, goal) > 30.0 and int(t) % 8 == 0:
						u.global_position = u.global_position.move_toward(goal, 14.0)   # Testhilfe: Vorankommen sichern
				for u in _alive("escort"):
					u.cmd_move(goal + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), true)
				break
	elif m.has("auto"):
		_auto_generic(t)
	elif m["id"] == "r3":
		for u in _alive("funke") + _alive("mischa") + _alive("rescued"):
			u.hp = u.max_hp   # Testhilfe: Schutzbefohlene fallen im Autoplay nicht
		if int(t) % 4 == 0 and _play_step != int(t):
			_play_step = int(t)
			for objective in _objs:
				if done.has(objective.id):
					continue
				var goal := _objective_destination(objective)
				var movers = _alive("convoy") + _alive("army")
				if objective.id != "march":
					movers = _alive("army")
				for u in movers:
					u.cmd_move(goal + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), u.def["role"] == "combat")
				if objective.id == "carry":
					for u in _alive("rescued") + _alive("mischa"):
						u.cmd_move(goal + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
				if objective.id in ["march", "tunnel", "carry"]:
					for u in _alive("funke"):
						u.cmd_move(goal)
						if Game.flat_dist(u.position, goal) > 30.0 and int(t) % 8 == 0:
							u.global_position = u.global_position.move_toward(goal, 14.0)   # Testhilfe: Vorankommen sichern
				break
	elif m["id"] == "c6":
		var army = _alive("army")
		for u in _alive("mira") + _alive("brandt"):
			u.hp = u.max_hp   # Testhilfe: Schutzbefohlene fallen im Autoplay nicht (geprüft wird der Ablauf)
		if _play_step == 0 and t > 1.0:
			for u in army:
				u.cmd_move(_pos(["mid", -30, 45]) + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), true)
			_play_step = 1
		elif _play_step == 1 and done.has("advance"):
			for u in _alive("bombers"):
				Game.apply_damage(u, 99999.0, "bomb", 1, null)   # Testhilfe: Bomber gelten als abgeschossen
			for u in army:
				u.cmd_move(_pos(["mid", 0, 45]) + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), true)
			_play_t = t
			_play_step = 2
		elif _play_step == 2 and not done.has("mira") and t - _play_t > 40.0 and int(t) % 4 == 0:
			for u in _alive("city"):
				Game.apply_damage(u, 99999.0, "shell", 0, null)   # Testhilfe: Stadt gilt als geräumt
			for u in _alive("mira") + _alive("brandt"):
				u.cmd_move(_pos(["mid", 0, 45]) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
				if u.global_position.distance_to(_pos(["mid", 0, 45])) > 30.0 and int(t) % 8 == 0:
					u.global_position = u.global_position.move_toward(_pos(["mid", 0, 45]), 14.0)   # Testhilfe: Vorankommen sichern
		elif _play_step == 2 and done.has("mira"):
			_play_step = 3
		elif _play_step == 3 and done.has("hold") and not done.has("disarm") and int(t) % 5 == 0:
			for u in _alive("mira"):
				u.cmd_move(_pos(["mid", 23, 45]))
		elif _play_step == 3 and done.has("disarm"):
			_play_step = 4
		elif _play_step == 4 and flags.has("last") and int(t * 2.0) % 6 == 0:
			for u in _alive("guard"):
				Game.apply_damage(u, 99999.0, "shell", 0, null)   # Testhilfe: Angriff gilt als abgewehrt
	elif m["id"] == "c5":
		var esc = _alive("escort")
		if _play_step == 0 and t > 1.0:
			for u in esc:
				u.cmd_move(_pos(["mid", 22, -22]) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), true)
			_play_step = 1
		elif _play_step == 1 and done.has("fetch"):
			for u in _alive("falke") + _alive("pip"):
				u.cmd_move(_pos(["me", 0, 14]) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
			for u in esc:
				u.cmd_move(_pos(["mid", -20, 20]) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), true)
			_play_step = 2
		elif _play_step == 2 and not done.has("home") and int(t * 2.0) % 4 == 0:
			var fk = _alive("falke")
			if not fk.is_empty():
				for u in esc:
					u.cmd_move(fk[0].position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)), true)
		elif _play_step == 2 and done.has("home"):
			for u in _mine(func(u): return u.def["role"] == "combat" and not u.flying):
				u.cmd_move(_pos(["me", 0, 6]) + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)), true)
			_play_step = 3
	elif m["id"] == "t3":
		var us = _mine(func(u): return u.def["role"] == "combat")
		if _play_step == 0 and t > 1.0:
			Game.ctrl.set_selection(us)
			_play_step = 1
		elif _play_step == 1 and t > 2.0:
			Game.ctrl.groups[1] = us
			for u in us:
				u.cmd_move(_pos(["mid", -26, 0]) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), true)
			_play_step = 2
		elif _play_step == 2 and t > 25.0:
			for u in us:
				u.cmd_move(_pos(["mid", 2, 0]) + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), true)
			_play_step = 3

func _autoplay_expedition(t: float) -> void:
	if t < 1.0 or t < _play_t:
		return
	_play_t = t + 6.0
	for objective in _objs:
		if done.has(objective["id"]):
			continue
		var condition: Dictionary = objective["c"]
		if condition["t"] == "build":
			_spawn_building({"role": condition["role"], "near": ["me", 13, 3]})
		elif objective.has("mark"):
			var target := _pos(objective["mark"])
			for u in _alive("leitung"):
				u.cmd_move(target)
			var escort := _alive("eskorte") + _alive("miliz")
			for i in escort.size():
				var angle := TAU * float(i) / maxf(escort.size(), 1.0)
				escort[i].cmd_move(target + Vector3(cos(angle), 0, sin(angle)) * 5.0, true)
		elif objective["id"] == "abwehr":
			var enemies := _alive("gegenschlag")
			if not enemies.is_empty():
				for u in _alive("eskorte") + _alive("miliz"):
					u.cmd_move(enemies[0].position, true)
		return

func _autoplay_port_meridian(t: float) -> void:
	if t < 1.0 or t < _play_t:
		return
	_play_t = t + 8.0
	if _play_step == 0:
		_spawn_building({"role": "supply", "near": ["me", 17, -12], "harvester": true})
		_spawn_building({"role": "power", "near": ["me", -8, -8]})
		_spawn_building({"role": "barracks", "near": ["me", 12, 8]})
		_spawn_building({"role": "factory", "near": ["me", -2, 13]})
		_play_step = 1
	var base := _anchor("me")
	var front := base + (_anchor("en") - base).normalized() * 19.0
	var rally := Game.cell_center(Game.nearest_free(Game.world_to_cell(front)))
	var army := _mine(func(u): return u.def["role"] == "combat" and not u.flying and not u.naval)
	for u in army:
		if u.order == "idle" and Game.flat_dist(u.position, rally) > 12.0:
			u.cmd_move(rally, true)
	for b in Game.buildings:
		if b.owner_id != 0 or not b.complete or not b.queue.is_empty():
			continue
		match b.def["role"]:
			"barracks":
				b.has_rally = true
				b.rally = rally
				if army.size() < 24:
					b.queue_unit(_def_id("me", "at" if int(t) % 3 == 0 else "inf"))
			"factory":
				b.has_rally = true
				b.rally = rally
				if army.size() < 32:
					b.queue_unit(_def_id("me", "tank"))

func _process(delta: float) -> void:
	if main != null and main.args.has("missiondebug") and int(Game.time * 2.0) != _dbg_i and started and not finished and m["id"] == "c2":
		_dbg_i = int(Game.time * 2.0)
		for u in tags.get("wing", []):
			if not is_instance_valid(u):
				continue
			print("  FLIEGER %s alive=%s hp=%s pos=%s" % [str(u.def["id"]), str(u.alive) if is_instance_valid(u) else "ungueltig", str(int(u.hp)) if is_instance_valid(u) else "-", str(u.position) if is_instance_valid(u) else "-"])
	if main != null and main.args.has("missionplay") and started and not finished:
		_autoplay()
	_radio_tick(delta)
	if _cine:
		_cine_tick(delta)
		return
	if not started or finished or not Game.running:
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.4
	# sichtbare Ziele nacheinander oder gleichzeitig
	var gate_open := true
	for o in _objs:
		if done.has(o["id"]):
			continue
		if m.get("sequential", false) and not gate_open:
			continue
		if not _unlocked(o):
			continue
		if o.c.t == "station_time":
			_update_station(o.c)
		if _cond(o["c"]):
			done[o["id"]] = true
			print("MISSION %s: Ziel %s erfuellt (t=%d)" % [m["id"], o["id"], int(Game.time - t0)])
			Audio.sfx("ready", -1.0)
			for a in o.get("done", []):
				_do(a)
		elif not o.get("optional", false):
			gate_open = false
	for i in m.get("events", []).size():
		if fired.has(i):
			continue
		var ev: Dictionary = m["events"][i]
		if _cond(ev["when"]):
			fired[i] = true
			print("MISSION %s: Ereignis %d (t=%d)" % [m["id"], i, int(Game.time - t0)])
			for a in ev["do"]:
				_do(a)
	if _incident != null:
		_incident.tick()
	if _atmosphere != null:
		_atmosphere.tick()
	_refresh_objectives()
	for l in m.get("lose", []):
		if _cond(l["c"]):
			_finish(false, String(l["text"]))
			return
	_mark_t -= 0.4
	if _mark_t <= 0.0:
		_mark_t = 2.0
		for o in _objs:
			if done.has(o["id"]) or not _visible(o):
				continue
			if o.has("approach"):
				FX.marker(_pos(o.approach), Color(1.0, 0.28, 0.18))
			var stations := _stations(o.c)
			if not stations.is_empty():
				for post in stations:
					FX.marker(_pos(post.at), Color(0.4, 1.0, 0.6) if _cond(post) else Color(1.0, 0.85, 0.3))
				continue
			var pos := _objective_destination(o)
			if pos != Vector3.INF:
				FX.marker(pos, Color(1.0, 0.85, 0.3))
	var open_required := false
	for o in _objs:
		if not done.has(o["id"]) and not o.get("optional", false):
			open_required = true
	if not open_required:
		if _win_since < 0.0:
			_win_since = Game.time
		if (not _radio_queue.is_empty() or _radio_left > 0.0) and Game.time - _win_since < 60.0:
			return
		_finish(true, "")

func _update_station(c: Dictionary) -> void:
	if c.get("retain", false):
		# Nur Zeit zwischen zwei vollständigen Besetzungen gutschreiben.
		var last: String = c.key + "_sample"
		if _cond(c.presence):
			flags[c.key] = float(flags.get(c.key, 0.0)) + (Game.time - float(flags.get(last, Game.time)))
			flags[last] = Game.time
		else:
			flags.erase(last)
		return
	if not _cond(c.presence):
		flags.erase(c.key)
	elif not flags.has(c.key):
		flags[c.key] = Game.time

func _stations(c: Dictionary) -> Array:
	if c.t == "station_time" and c.presence.t == "all":
		return c.presence.c.filter(func(part): return part.has("label") and part.t in ["count", "tag_reach"])
	return []

func _objective_destination(o: Dictionary) -> Vector3:
	if o.get("c", {}).get("t") == "pickups":
		for stop in _objs:
			if stop.id in o.c.ids and not done.has(stop.id):
				return _pos(stop.mark)
	for post in _stations(o.c):
		if not _cond(post):
			return _pos(post.at)
	if o.get("c", {}).get("t", "") == "bld_dead":
		for building in bld_tags.get(o.c.tag, []):
			if is_instance_valid(building) and building.alive:
				return building.position
	if o.has("mark_tag"):
		var tracked := _alive(o.mark_tag)
		if not tracked.is_empty():
			return tracked[0].position
	return _pos(o.mark) if o.has("mark") else Vector3.INF

func _focus_objective(o: Dictionary) -> void:
	var pos := _objective_destination(o)
	if pos != Vector3.INF and not done.has(o.id) and _visible(o):
		Game.cam.look_at_pos(pos)
		FX.marker(pos, Color(1.0, 0.85, 0.3))

func _unlocked(o: Dictionary) -> bool:
	if o.has("until") and done.has(o.until):
		return false
	for prerequisite in o.get("after", []):
		if not done.has(prerequisite):
			return false
	return true

func _visible(o: Dictionary) -> bool:
	if not _unlocked(o):
		return false
	if not m.get("sequential", false):
		return true
	for p in _objs:
		if p == o:
			return true
		if not done.has(p["id"]) and not p.get("optional", false):
			return false
	return true

func on_match_end(won: bool) -> void:
	# Im Missionsmodus meldet das Spiel nur die eigene Niederlage
	if not finished:
		_finish(false, "Dein Hauptquartier und alle Einheiten sind verloren.")

func _completed_bonuses() -> Array:
	return _objs.filter(func(o): return o.get("optional", false) and not o.has("pickup") and done.has(o.id))

func _finish(won: bool, text: String) -> void:
	if finished:
		return
	finished = true
	if _atmosphere != null:
		_atmosphere.stop()
	if _incident != null:
		_incident.hide()
	result_won = won
	if won and m.kind == "campaign" and m.get("next", "") != "":
		_survivors = Missions.Veterans.survivors(self)
		print("VETERANEN ", m.id, " für ", m.next, " ", _survivors.size())
	print("MISSION %s: %s %s" % [m["id"], "SIEG" if won else "NIEDERLAGE", text])
	if main != null and main.args.has("missionexit"):
		get_tree().quit(0 if won else 1)
		return
	if won:
		var bonuses := _completed_bonuses()
		Missions.mark_done(m["id"], bonuses.map(func(o): return o.id), Missions.SAVE, _survivors)
	Game.game_over = true
	if won and m.has("outro"):
		_play_cine(m["outro"], func(): _show_end(won, text))
	else:
		_show_end(won, text)
	if main != null and main.args.has("missionchain") and won and String(m.get("next", "")) != "":
		await get_tree().create_timer(1.0).timeout
		_go(String(m["next"]))
	elif main != null and main.args.has("missionauto") and main.args.has("missionplay"):
		# Testlauf: nach dem Ende beenden (die Spielzeit steht dann still, --quit würde nie auslösen)
		await get_tree().create_timer(3.0, true, false, true).timeout
		print("MISSION %s: Testlauf beendet" % m["id"])
		get_tree().quit()

# ---------------------------------------------------------------- Oberfläche

func _style(col: Color, border: Color) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _lbl(text: String, size := 15, col := Color(0.88, 0.94, 1.0)) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	var pc = PanelContainer.new()
	var theme_colors: Array = preload("res://scripts/campaign_chronicle.gd").STYLES.get(m.faction, []) if m.kind == "campaign" else []
	var accent: Color = theme_colors[1] if not theme_colors.is_empty() else Color(0.55, 0.78, 1.0)
	var shade: Color = theme_colors[2].darkened(0.4) if not theme_colors.is_empty() else Color(0.04, 0.08, 0.13)
	pc.add_theme_stylebox_override("panel", _style(Color(shade, 0.86), Color(accent, 0.5)))
	pc.position = Vector2(16, 84)
	pc.custom_minimum_size = Vector2(360, 0)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(pc)
	_obj_box = VBoxContainer.new()
	_obj_box.add_theme_constant_override("separation", 5)
	_obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(_obj_box)
	# Kopfzeile klappt die Ziele ein und aus, damit sie das Gefecht nicht verdecken
	_obj_fold = Button.new()
	_obj_fold.flat = true
	_obj_fold.focus_mode = Control.FOCUS_NONE
	_obj_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_obj_fold.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_obj_fold.tooltip_text = "Ziele ein- oder ausklappen"
	_obj_fold.add_theme_font_size_override("font_size", 12)
	_obj_fold.add_theme_color_override("font_color", accent)
	_obj_fold.add_theme_color_override("font_hover_color", Color(0.8, 0.95, 1.0))
	_obj_fold.pressed.connect(_toggle_objectives)
	_obj_box.add_child(_obj_fold)
	_obj_body = VBoxContainer.new()
	_obj_body.add_theme_constant_override("separation", 5)
	_obj_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_box.add_child(_obj_body)
	for o in _objs:
		var color := Color(0.65, 0.7, 0.78) if o.get("optional", false) else Color.WHITE
		var row: Control
		if o.has("mark") or o.has("mark_tag"):
			var button := Button.new()
			button.flat = true
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.tooltip_text = "Ziel auf der Karte zeigen"
			button.add_theme_font_size_override("font_size", 14)
			button.add_theme_color_override("font_color", accent.lightened(0.55) if not o.get("optional", false) else color)
			button.pressed.connect(_focus_objective.bind(o))
			row = button
		else:
			row = _lbl("", 14, color)
		row.custom_minimum_size = Vector2(330, 0)
		_obj_body.add_child(row)
		_obj_labels[o.id] = row
	if _objs.any(_has_party_button):
		_convoy_button = Button.new()
		_convoy_button.flat = true
		_convoy_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_convoy_button.hide()
		_convoy_button.pressed.connect(_select_convoy)
		_obj_body.add_child(_convoy_button)
	if not main.match_config.get("veterans", []).is_empty():
		_veteran_button = _btn("Veteranen", func(): Game.ctrl.set_selection(_alive("veterans")))
		_veteran_button.hide()
		_obj_body.add_child(_veteran_button)
	_obj_history = MenuButton.new()
	_obj_history.flat = true
	_obj_history.focus_mode = Control.FOCUS_NONE
	_obj_history.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_obj_history.about_to_popup.connect(_fill_objective_history)
	_obj_body.add_child(_obj_history)
	_radio_panel = PanelContainer.new()
	_radio_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.06, 0.1, 0.9), Color(0.5, 0.85, 1.0, 0.7)))
	_radio_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_radio_panel.position = Vector2(-330, 78)
	_radio_panel.custom_minimum_size = Vector2(660, 0)
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_panel.visible = false
	_layer.add_child(_radio_panel)
	_radio_panel.resized.connect(_center_radio)
	var rh = HBoxContainer.new()
	rh.add_theme_constant_override("separation", 12)
	_radio_panel.add_child(rh)
	_radio_frame = PanelContainer.new()
	_radio_frame.custom_minimum_size = Vector2(92, 92)
	_radio_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_radio_frame.visible = false
	rh.add_child(_radio_frame)
	_radio_pic = TextureRect.new()
	_radio_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_radio_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_radio_pic.custom_minimum_size = Vector2(88, 88)
	_radio_frame.add_child(_radio_pic)
	# Eigene Bildebene für die Filmkamera. Im Funk bleibt die Illustration.
	_cine_closeup = TextureRect.new()
	# Das Bild erst beim Einblenden auslaufen lassen. Der 3D-Puffer bleibt
	# undurchsichtig, damit die Haut weiterhin Licht streuen kann.
	var fade := ShaderMaterial.new()
	fade.shader = Shader.new()
	fade.shader.code = """shader_type canvas_item;
	void fragment() {
		vec4 shot = texture(TEXTURE, UV);
		float edge = smoothstep(0.0, 0.23, UV.y) * (1.0 - smoothstep(0.66, 1.0, UV.x));
		float shade = smoothstep(0.68, 1.0, UV.y);
		COLOR = vec4(mix(shot.rgb, vec3(0.01,0.02,0.03), 0.86 * shade), edge);
	}"""
	_cine_closeup.material = fade
	_cine_closeup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cine_closeup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_closeup.hide()
	_layer.add_child(_cine_closeup)
	_cine_closeup.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_cine_closeup.offset_top = -336
	_cine_closeup.offset_bottom = -94
	_cine_closeup.offset_right = 315
	var rv = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rv)
	# Standbild für Filmsequenzen: ganz unten in der Ebene, unter Balken, Titel und Funkfenster
	_still = TextureRect.new()
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.modulate.a = 0.0
	_layer.add_child(_still)
	_layer.move_child(_still, 0)
	_radio_who = _lbl("", 14)
	rv.add_child(_radio_who)
	_radio_text = _lbl("", 16)
	_radio_text.custom_minimum_size = Vector2(540, 0)
	rv.add_child(_radio_text)
	pc.visible = false
	_obj_box.get_parent().visible = false
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)
	# Letterbox: Balken oben und unten, über die Ränder (offset) ein- und ausgefahren
	_bar_top = ColorRect.new()
	_bar_top.color = Color(0, 0, 0, 1)
	_bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bar_top.offset_bottom = 0.0
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_bar_top)
	_bar_bot = ColorRect.new()
	_bar_bot.color = Color(0, 0, 0, 1)
	_bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_bot.offset_top = 0.0
	_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_bar_bot)
	_skip_hint = _lbl("Leertaste: Szene überspringen", 13, Color(0.7, 0.78, 0.88))
	_skip_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_hint.offset_right = -24.0
	_skip_hint.offset_bottom = -22.0
	_skip_hint.visible = false
	_layer.add_child(_skip_hint)
	var title_center = CenterContainer.new()
	title_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(title_center)
	_title_box = VBoxContainer.new()
	_title_box.custom_minimum_size = Vector2(900, 0)
	_title_box.modulate.a = 0.0
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_center.add_child(_title_box)
	_title_a = _lbl("", 56, Color(1, 1, 1))
	_title_a.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_title_a)
	_title_b = _lbl("", 21, Color(0.7, 0.85, 1.0))
	_title_b.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_title_b)
	var banner_margin = MarginContainer.new()
	banner_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_margin.add_theme_constant_override("margin_top", 170)
	banner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(banner_margin)
	_banner_l = _lbl("", 36, Color(1.0, 0.85, 0.4))
	_banner_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	_banner_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_banner_l.modulate.a = 0.0
	banner_margin.add_child(_banner_l)

func _toggle_objectives() -> void:
	_obj_body.visible = not _obj_body.visible
	_refresh_objectives()

func _refresh_objectives() -> void:
	if _metro != null:
		_metro.refresh(self)
	if _veteran_button != null:
		var vets := _alive("veterans")
		_veteran_button.visible = not vets.is_empty()
		_veteran_button.text = "Veteranen auswählen (%d)" % vets.size()
	var panel: Control = _obj_box.get_parent()
	var open_n: int = _objs.filter(func(o): return not done.has(o.id) and _visible(o)).size()
	_obj_fold.text = "%s  %s  (%d)" % ["▾" if _obj_body.visible else "▸", String(m["title"]).to_upper(), open_n]
	panel.visible = started and not finished and not _cine
	_obj_history.visible = not done.is_empty()
	_obj_history.text = "Erledigte Ziele (%d)  ▾" % done.size()
	if _convoy_button != null:
		_convoy_button.hide()
	for o in _objs:
		var row = _obj_labels[o.id]
		row.visible = not done.has(o.id) and _visible(o)
		if not row.visible:
			continue
		if row is Button:
			row.disabled = not _objective_destination(o).is_finite()
		row.text = ("⌖  " if row is Button and not row.disabled else "☐  ") + String(o.text) + _objective_progress(o)
		if _convoy_button != null and _has_party_button(o):
			var convoy := _objective_party(o.c)
			if not convoy.is_empty():
				_convoy_button.text = "%s auswählen (%d)" % [o.get("select_party", convoy[0].def.name), convoy.size()]
				_convoy_button.set_meta("condition", o.c)
				_convoy_button.show()

func _has_party_button(o: Dictionary) -> bool:
	return o.has("select_party") or (o.c.t == "tag_reach" and o.c.get("n", 1) > 1)

func _select_convoy() -> void:
	var convoy := _objective_party(_convoy_button.get_meta("condition"))
	if not convoy.is_empty():
		Game.ctrl.set_selection(convoy)
		Game.cam.look_at_pos(convoy[0].position)

func _fill_objective_history() -> void:
	var popup := _obj_history.get_popup()
	popup.clear()
	if _incident != null and flags.has("call_choice"):
		popup.add_item("Funk · " + _incident.call_data.options[flags.call_choice])
	for o in _objs:
		if done.has(o.id):
			popup.add_item("✓  " + String(o.text))

func _objective_progress(o: Dictionary) -> String:
	var c: Dictionary = o.c
	var wave_key: String = o.get("wave_key", "a1_wave")
	if o.has("waves") and flags.has(wave_key):
		var elapsed: float = Game.time - float(flags[wave_key])
		var waves: Array = o.waves
		for i in waves.size():
			if elapsed < waves[i]:
				return "\nWelle %d/%d in %s" % [i + 1, waves.size(), _clock(float(waves[i]) - elapsed)]
		return "\nLetzte Welle · Verbliebene Angreifer: %d" % _alive(c.tag).size()
	if o.id in ["base_supply", "base_factory", "base_fort"]:
		var pending := PackedStringArray()
		for part in c.c if c.t == "all" else [c]:
			if part.t == "build":
				var title: String = Defs.buildings[_faction("me") + "_" + part.role].name
				var count := Game.buildings.filter(func(b): return b.alive and b.complete and b.owner_id == 0 and b.def.role == part.role).size()
				pending.append("%s %d/%d" % [title, count, part.get("n", 1)])
			elif part.t == "produced":
				pending.append("Fahrzeuge %d/%d" % [flags.get("factory_output", 0), part.n])
		return "\n" + " · ".join(pending)
	match String(c.t):
		"pickups":
			return "  (%d/%d)" % [_objective_amount(c), c.n]
		"tag_reach":
			if c.get("regroup", false):
				return "  (%d/%d zurück)" % [_objective_amount(c), _alive(c.tag).size()]
			if c.get("n", 1) > 1:
				return "  (%d/%d vor Ort)" % [mini(_objective_amount(c), int(c.n)), int(c.n)]
		"all":
			for part in c.c:
				if part.t == "count" and part.has("at"):
					return "  (%d/%d vor Ort)" % [mini(_objective_amount(part), int(part.n)), int(part.n)]
		"since":
			if flags.has(c.f):
				return "  (%s)" % _clock(float(c.s) - (Game.time - float(flags[c.f])))
		"station_time":
			if o.has("pickup") and not flags.has(c.key):
				return ""
			if c.presence.has("max_units"):
				var count := _objective_amount(c.presence)
				if count > c.presence.max_units:
					return "\n%d vor Ort · Ziehe %d ab." % [count, count - c.presence.max_units]
				return "\n%d vor Ort · %s" % [count, _clock(c.s - (Game.time - flags.get(c.key, Game.time)))]
			if c.presence.t == "tag_reach" and c.presence.get("n", 1) > 1:
				var remaining: float = float(c.s) - (Game.time - float(flags.get(c.key, Game.time)))
				return "\n%d von %d Wagen vor Ort · %s" % [_objective_amount(c.presence), _alive(c.presence.tag).size(), _clock(remaining)]
			if flags.has(c.key) and not c.get("retain", false):
				return "  (%s)" % _clock(float(c.s) - (Game.time - float(flags[c.key])))
			var counts := PackedStringArray()
			for post in _stations(c):
				counts.append("%s %d/%d" % [post.label, mini(_objective_amount(post), post.n), post.n])
			if c.get("retain", false):
				var pressure := "Druckaufbau" if flags.has(c.key + "_sample") else "Pumpe wartet"
				return "\n" + " · ".join(counts) + "\n%s · %s" % [pressure, _clock(c.s - float(flags.get(c.key, 0.0)))]
			if not counts.is_empty():
				return "\n" + " · ".join(counts)
			return "  (Einheit fehlt am Einsatzort)"
		"time":
			return "  (%s)" % _clock(float(c.s) - (Game.time - t0))
		"count", "credits", "tag_dead":
			return "  (%d/%d)" % [mini(_objective_amount(c), int(c.get("n", 1))), int(c.get("n", 1))]
	return ""

func _clock(seconds: float) -> String:
	var left := maxi(0, ceili(seconds))
	return "%d:%02d" % [left / 60, left % 60]

func _radio_tick(delta: float) -> void:
	if _radio_left > 0.0:
		_expression.advance(delta, Audio.radio_level())
		_radio_left -= delta
		if _radio_left <= 0.0:
			_radio_panel.visible = false
			_clear_face()
	if _radio_left <= 0.0 and not _radio_queue.is_empty() and (started or _cine):
		# Die Aufnahme erst starten, sobald das erste 3D-Bild gerendert ist.
		# Bis dahin bleibt die Zeile mitsamt Kamera und Aktionen in der Warteschlange.
		var r: Dictionary = _radio_queue.front()
		if _live_face == null:
			_show_radio_line(r)
		if _live_face != null and not _live_face.first_frame:
			return
		_radio_queue.pop_front()
		var secs: float = float(r["secs"])
		_radio_left = secs if secs > 0.0 else clamp(3.0 + String(r["text"]).length() / 16.0, 4.0, 11.0)
		var spoken: float = Audio.line(String(r["text"]))
		if spoken > 0.0:
			if _live_face != null:
				Audio.radio_actor(_live_face, _expression.mood)
			var portrait: String = PORTRAITS.get(r.who,"")
			for actor in Game.units:
				if actor.alive and actor.face_motion != null and preload("res://scripts/heroes.gd").PORTRAITS.get(actor.character_id) == portrait:
					Audio.radio_actor(actor,_expression.mood)
					break
			_radio_left = spoken + 0.9
			print("MISSION %s: gesprochen %.1f s | %s" % [m["id"], spoken, String(r["text"]).substr(0, 50)])
		# Kameraeinstellung zur Zeile: der Schnitt fällt genau dann, wenn die Figur zu sprechen beginnt
		if r.has("cam") and _cine:
			var ca: Dictionary = (r["cam"] as Dictionary).duplicate()
			if not ca.has("time"):
				# Bei einem Ortswechsel soll der Zuschauer die beschriebene Szene
				# sehen, bevor der Funkspruch und die Handlung schon vorbei sind.
				var distance: float = Game.flat_dist(Game.cam.position, _target_pos(ca))
				ca["time"] = 0.25 if distance > Game.cam.dist else clampf(_radio_left * 0.9, 2.0, 9.0)
			_cam_to(ca)
		# Szene zur Zeile: Aktionen (Darsteller, Marsch, Explosion …) beginnen mit dem ersten Wort
		for act in r.get("acts", []):
			_do(act)
		_radio_panel.position.y = 112.0 if _cine else 78.0
		_radio_panel.visible = true
		_radio_panel.reset_size()
		get_tree().create_timer(0.08).timeout.connect(_radio_panel.reset_size)
		Audio.sfx("ui_click", 0.0, 1.3)

func _center_radio() -> void:
	_radio_panel.position.x = (get_viewport().get_visible_rect().size.x - _radio_panel.size.x) * 0.5

func _clear_face() -> void:
	if _live_face == null:
		return
	_cine_closeup.hide()
	_cine_closeup.texture = null
	_live_face.queue_free()
	_live_face = null

func _show_radio_line(r: Dictionary) -> void:
	_clear_face()
	_current_line = r
	_radio_who.text = String(r.who).to_upper() + "  ·  Funk"
	_radio_who.add_theme_color_override("font_color", r.col)
	_radio_text.text = r.text
	var tex = _portrait(String(PORTRAITS.get(String(r.who), "")))
	_radio_pic.texture = tex
	_radio_pic.custom_minimum_size = Vector2(124, 124) if _cine else Vector2(88, 88)
	_expression.begin(_radio_pic, PORTRAITS.get(String(r.who), ""), r.text)
	var id: String = PORTRAITS.get(r.who, "")
	if _cine and CinePortrait.CAST.has(id) and DisplayServer.get_name() != "headless":
		_live_face = CinePortrait.new()
		add_child(_live_face)
		if _live_face.setup(id, r.col):
			_cine_closeup.texture = _live_face.get_texture()
			_cine_closeup.show()
		else:
			_clear_face()
	_radio_frame.visible = _radio_pic.texture != null
	_center_radio()
	_radio_frame.add_theme_stylebox_override("panel", _style(Color(0.0, 0.0, 0.0, 0.7), r.col))

func resume_play() -> void:
	# Frühere Spielstände haben die Landung bzw. Netztrennung schon hinter sich.
	if m.id == "c2" and done.has("home") and not tag_total.has("recorder"):
		flags["landed"] = Game.time
		for id in ["search", "relay", "tape"]:
			done[id] = true
	if m.id == "c7" and done.has("cut"):
		for id in ["archive", "names", "handover"]:
			done[id] = true
	# In älteren Spielständen erschien der komplette Gegenangriff direkt beim Übergang.
	if m.id == "c4" and done.has("cross") and not flags.has("north"):
		flags["second_wave"] = Game.time
	if m.id == "r3" and done.has("march") and not flags.has("arrived"):
		flags["arrived"] = Game.time
	started = true
	if _incident != null:
		_incident.restore()
	if _atmosphere != null:
		_atmosphere.restore()
	_refresh_objectives()
	if _radio_left > 0.0 and not _current_line.is_empty():
		_show_radio_line(_current_line)
		_radio_panel.position.y = 78.0
		_radio_panel.show()

func _portrait(id: String) -> Texture2D:
	if id == "":
		return null
	if _portrait_cache.has(id):
		return _portrait_cache[id]
	var path := "res://models/story/%s.jpg" % id
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_portrait_cache[id] = tex
	return tex

## Standbild einblenden: Einblenden, langsame Kamerafahrt (Zoom und Schwenk), Ausblenden.
func _show_still(id: String, secs: float) -> void:
	var path := "res://models/story/%s.jpg" % id
	if not ResourceLoader.exists(path):
		return
	if _still_tw != null and _still_tw.is_valid():
		_still_tw.kill()
	_still.texture = load(path)
	_still.pivot_offset = _still.size * Vector2(0.5, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var drift := Vector2(rng.randf_range(-26.0, 26.0), rng.randf_range(-14.0, 14.0))
	_still.scale = Vector2.ONE * 1.02
	_still.position = Vector2.ZERO
	_still.modulate.a = 0.0
	_still_tw = create_tween().set_parallel(true)
	_still_tw.tween_property(_still, "scale", Vector2.ONE * 1.10, secs).set_trans(Tween.TRANS_SINE)
	_still_tw.tween_property(_still, "position", drift, secs).set_trans(Tween.TRANS_SINE)
	var fade := create_tween()
	fade.tween_property(_still, "modulate:a", 1.0, 1.1)
	fade.tween_interval(max(0.5, secs - 2.4))
	fade.tween_property(_still, "modulate:a", 0.0, 1.3)
	_cine_tweens.append(_still_tw)
	_cine_tweens.append(fade)

func _show_briefing() -> void:
	get_tree().paused = true
	var briefing = preload("res://scripts/mission_briefing.gd").new()
	_briefing = briefing
	_layer.add_child(briefing)
	briefing.setup(self)

func _start_mission() -> void:
	if _briefing != null:
		_briefing.queue_free()
		_briefing = null
	get_tree().paused = false
	_play_cine(m.get("intro", []), _begin_play)

func _begin_play() -> void:
	started = true
	t0 = Game.time
	kills0 = int(Game.players[0]["kills"])
	if not _objs.is_empty() and m.get("kind", "") == "campaign":
		var party := _objective_party(_objs[0].c)
		if not party.is_empty():
			Game.cam.look_at_pos(party[0].position)
			Game.ctrl.set_selection(party)
	Audio.sfx("place")
	_refresh_objectives()

## Figuren, die der Spieler für ein benanntes Wegziel selbst bewegen kann.
func _objective_party(condition: Dictionary) -> Array:
	if condition.t == "station_time":
		return _objective_party(condition.presence)
	var party := []
	for c in condition.c if condition.t == "all" else [condition]:
		var tag: String = ""
		if c.t == "reach" and String(c.get("who", "")).begins_with("tag:"):
			tag = c.who.trim_prefix("tag:")
		elif c.t in ["tag_reach", "pickups"]:
			tag = c.tag
		if not tag.is_empty():
			for unit in _alive(tag):
				if unit.owner_id == Game.human and not unit.has_meta("truce") and not party.has(unit):
					party.append(unit)
	return party

func _show_end(won: bool, text: String) -> void:
	# Fraktionsstil wie der Endbildschirm im freien Gefecht: Tönung, Tafel und Glanz der eigenen Fraktion
	var hud = Game.hud
	var fac: String = hud.cur_faction
	var dim = ColorRect.new()
	var tint: Color = hud.MENU_TINT.get(fac, hud.MENU_TINT["west"])
	dim.color = Color(tint.r, tint.g, tint.b, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var cc = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var p = PanelContainer.new()
	p.theme = hud.thm
	p.material = hud._sheen
	p.custom_minimum_size = Vector2(560, 0)
	cc.add_child(p)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_lbl("AUFTRAG ERFÜLLT" if won else "AUFTRAG GESCHEITERT", 34, Color(0.5, 1.0, 0.6) if won else Color(1.0, 0.45, 0.4)))
	v.add_child(_lbl(m["title"], 18, Color(0.8, 0.88, 0.98)))
	if text != "":
		v.add_child(_lbl(text, 15))
	if won:
		if not _survivors.is_empty():
			v.add_child(_lbl("Veteranen für den nächsten Einsatz · %d" % _survivors.size(), 16, Color(0.7, 0.9, 1.0)))
		if m.has("metro_scene"):
			var chronicle = preload("res://scripts/campaign_chronicle.gd")
			v.add_child(_lbl(chronicle.conclusion(self), 16, chronicle.STYLES[m.faction][1]))
		for objective in _completed_bonuses():
			v.add_child(_lbl("Bonusziel erfüllt · " + String(objective.get("result", objective.text)), 15, Color(1.0, 0.85, 0.4)))
	v.add_child(_lbl("Dauer %d:%02d · Abschüsse %d · Verluste %d" % [int(Game.time - t0) / 60, int(Game.time - t0) % 60, int(Game.players[0]["kills"]) - kills0, int(Game.players[0]["losses"])], 14, Color(0.7, 0.8, 0.9)))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var nxt: String = String(m.get("next", ""))
	if won and nxt != "":
		var next := _btn("Nächste Mission", func(): _go(nxt), true)
		var chapter := Missions.order_chapter(nxt)
		if chapter != "" and (chapter == nxt or Missions.order_for(nxt).is_empty()):
			hud.CampaignMenu.add_orders(v, next, chapter, Missions.order_for(nxt), Missions.choose_order)
			v.move_child(row, -1)
		row.add_child(next)
	row.add_child(_btn("Wiederholen", func(): _go(m["id"])))
	row.add_child(_btn("Kampagnenmenü", func(): _go("")))
	row.add_child(_btn("Rückmeldung …", func(): preload("res://scripts/playtest.gd").open(hud)))
	get_tree().paused = false

# ---------------------------------------------------------------- Filmsequenzen und Effekte

func _play_cine(steps: Array, on_done: Callable) -> void:
	# Tests (--missionauto) überspringen Filme, außer mit --cine
	if steps.is_empty() or (main != null and main.args.has("missionauto") and not main.args.has("cine")):
		on_done.call()
		return
	_cine = true
	Game.cam.reset_battle_view()
	Game.set_cinematic_view(true)
	_cine_steps = steps
	_cine_t = 0.0
	_cine_i = 0
	_cine_cb = on_done
	_cine_final = {}
	_cam_edge = Game.cam.edge_scroll
	Game.cam.edge_scroll = false
	Game.cam.set_process_unhandled_input(false)
	Game.hud.set_game_ui(false)
	_skip_hint.visible = true
	_refresh_objectives()
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_bar_top, "offset_bottom", 96.0, 0.8)
	tw.tween_property(_bar_bot, "offset_top", -96.0, 0.8)

func _process_bars() -> void:
	pass

func _cine_tick(delta: float) -> void:
	_process_bars()
	if _cine_end_pending and _radio_queue.is_empty() and _radio_left <= 0.0:
		_cine_end_pending = false
		_end_cine()
		return
	_cine_t += delta
	if _follow_tag != "" and _cine_t < _follow_until:
		var fu: Array = _alive(_follow_tag)
		if not fu.is_empty():
			var fpos: Vector3 = fu[0].position
			Game.cam.position.x = lerpf(Game.cam.position.x, fpos.x, minf(1.0, 3.0 * delta))
			Game.cam.position.z = lerpf(Game.cam.position.z, fpos.z, minf(1.0, 3.0 * delta))
			_cine_final = {"pos": fpos, "yaw": Game.cam.yaw, "pitch": Game.cam.pitch, "dist": Game.cam.dist_target}
	while _cine_i < _cine_steps.size() and float(_cine_steps[_cine_i]["t"]) <= _cine_t:
		_do(_cine_steps[_cine_i])
		_cine_i += 1
		if not _cine:
			return

func _end_cine() -> void:
	if not _cine:
		return
	_clear_face()
	_cine = false
	for tw in _cine_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_cine_tweens.clear()
	_follow_tag = ""
	_flash.color = Color(_flash.color.r, _flash.color.g, _flash.color.b, 0.0)
	_clear_actors()
	Game.set_cinematic_view(false)
	if _cine_final.has("pos"):
		Game.cam.look_at_pos(_cine_final["pos"])
		Game.cam.yaw = _cine_final["yaw"]
		Game.cam.dist_target = _cine_final["dist"]
		Game.cam.pitch = _cine_final["pitch"]
	_radio_queue.clear()
	_radio_left = 0.0
	_cine_end_pending = false
	Audio.stop_line()
	_radio_panel.visible = false
	_title_box.modulate.a = 0.0
	_still.modulate.a = 0.0
	Game.cam.edge_scroll = _cam_edge
	Game.cam.set_process_unhandled_input(true)
	Game.hud.set_game_ui(true)
	_skip_hint.visible = false
	var tw2 = create_tween().set_parallel(true)
	tw2.tween_property(_bar_top, "offset_bottom", 0.0, 0.6)
	tw2.tween_property(_bar_bot, "offset_top", 0.0, 0.6)
	var cb = _cine_cb
	_cine_cb = Callable()
	if cb.is_valid():
		cb.call()

## Darsteller des Films still entfernen: kein Tod, keine Explosion, keine Abschusswertung.
func _clear_actors() -> void:
	for au in _cine_actors:
		if is_instance_valid(au) and au.alive:
			au.alive = false
			au.set_selected(false)
			Game.remove_object(au)
			au.queue_free()
	if not _cine_actors.is_empty():
		print("CINE %d Darsteller entfernt" % _cine_actors.size())
	_cine_actors.clear()
	for k in tags.keys():
		tags[k] = tags[k].filter(func(u): return is_instance_valid(u) and u.alive)

func _unhandled_input(event: InputEvent) -> void:
	if _cine and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			get_viewport().set_input_as_handled()
			_end_cine()

func _target_pos(a: Dictionary) -> Vector3:
	if a.has("tag"):
		var us = _alive(a["tag"])
		var off: Array = a.get("off", [0, 0])
		if not us.is_empty():
			return us[0].position + Vector3(float(off[0]), 0, float(off[1]))
		return Game.cam.position
	return _pos(a["at"])

func _cam_to(a: Dictionary) -> void:
	var p: Vector3 = _target_pos(a)
	var secs: float = float(a.get("time", 3.0))
	var yaw: float = deg_to_rad(float(a.get("yaw", rad_to_deg(Game.cam.yaw))))
	var pitch: float = deg_to_rad(float(a.get("pitch", rad_to_deg(Game.cam.pitch))))
	var dist: float = float(a.get("dist", Game.cam.dist_target))
	# Neue Einstellung löst die laufende ab, statt mit ihr um die Kamera zu ringen
	if _cam_tw != null and _cam_tw.is_valid():
		_cam_tw.kill()
	var tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_tw = tw
	tw.tween_property(Game.cam, "position:x", p.x, secs)
	tw.tween_property(Game.cam, "position:z", p.z, secs)
	tw.tween_property(Game.cam, "yaw", yaw, secs)
	tw.tween_property(Game.cam, "pitch", pitch, secs)
	tw.tween_property(Game.cam, "dist_target", dist, secs)
	_cine_tweens.append(tw)
	_cine_final = {"pos": p, "yaw": yaw, "pitch": pitch, "dist": dist}

func _title(text: String, sub: String, secs: float) -> void:
	_title_a.text = text
	_title_b.text = sub
	var tw = create_tween()
	tw.tween_property(_title_box, "modulate:a", 1.0, 0.9)
	tw.tween_interval(max(0.5, secs - 1.8))
	tw.tween_property(_title_box, "modulate:a", 0.0, 0.9)
	_cine_tweens.append(tw)
	Audio.sfx("stinger", -2.0)

func _banner(text: String, secs: float, col: Color) -> void:
	_banner_l.text = text
	_banner_l.add_theme_color_override("font_color", col)
	var tw = create_tween()
	tw.tween_property(_banner_l, "modulate:a", 1.0, 0.35)
	tw.tween_interval(max(0.3, secs - 0.9))
	tw.tween_property(_banner_l, "modulate:a", 0.0, 0.55)
	Audio.sfx("stinger", -6.0, 1.4)

func _flash_screen(col: Color, secs: float) -> void:
	_flash.color = Color(col.r, col.g, col.b, 0.85)
	var tw = create_tween()
	tw.tween_property(_flash, "color:a", 0.0, secs)

func _btn(text: String, cb: Callable, big := false) -> Button:
	var b = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170 if big else 150, 44)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b

func _go(id: String) -> void:
	Game.pending_mission = id
	if id.is_empty():
		Game.pending_campaign_section = "tutorial" if m.kind == "tutorial" else String(m.faction)
	if not id.is_empty():
		var next: Dictionary = Game.hud.MissionData.by_id(id)
		var fid: String = Game.mission_faction if String(next.get("faction", "player")) == "player" else String(next.faction)
		await Game.hud.show_loading(fid)
	get_tree().paused = false
	get_tree().reload_current_scene()
