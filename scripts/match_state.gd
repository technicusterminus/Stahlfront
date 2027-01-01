extends RefCounted
## Momentaufnahme einer spielbaren Einzelspielerpartie. Verweise auf andere Spielobjekte werden erst
## aufgelöst, wenn alle Gebäude, Einheiten und Vorkommen wieder ihre gespeicherte Nummer tragen.

const Projectile = preload("res://scripts/projectile.gd")
const Maps = preload("res://scripts/maps.gd")
const Strongholds = preload("res://scripts/strongholds.gd")
const Transport = preload("res://scripts/transport.gd")
const Vegetation = preload("res://scripts/vegetation.gd")
const GroundScars = preload("res://scripts/ground_scars.gd")
const TrackRuts = preload("res://scripts/track_ruts.gd")
const COVER := "cover_goal cover_source cover_retry cover_until shelter_until"
const GAME := "time rain rain_target reveals _alert_t last_alert_pos last_combat_pos last_combat_t _fog_t _vic_t mission_faction"
const UNIT := "transform def regen stun_until frenzy_until weapon hp max_hp suppress pinned order dest path waypoints march_speed _formation_slot guard_pos heading speed_now want tilt_n cd scan_t repath_t burst_left burst_t burst_pos xp ability_ready_t ability_state ability_t rank last_hit_t stuck_t slot_tries path_wait _progress_point _best_distance _close_pass_until horde _horde_t _resume cargo h_state h_kind cargo_kind h_timer _home_t _weld_t _anim_t _fly_cur _bank shield max_shield upgrades speed_mult garrison garrison_slot enter_idx shield_link field_aid _shield_link_check _shield_fx_t _still_t _last_fire_t _last_animated_shot salvage aura _aura_t _hangar_t unload_goal drop_t drop_count land_t land_until"
const LINKS := "target burst_target ability_target h_depot h_home build_target carrier board_target capture_target"
const BUILDING := "transform def upgrades stun_until cap_by cap_t weapon hp max_hp progress queue prod_t research research_t rally has_rally cd scan_t burst_left burst_t super_t super_ready _income_t _chunk_acc last_hit_t"
const AI := "process_mode order_list think_t wave _t_start next_attack first_bike_raid shadow_midgame expansion_site maintain_extra_pickup next_expansion_check next_raid hq_pos target_pid opening_training opening_rally _logistics_response_at _next_field_attempt _next_scout_depot"
const MISSION := "t0 kills0 flags done fired _road tag_total _communities _check_t _mark_t _radio_queue _radio_left _current_line _win_since"
const SHOT := "transform pid w tpos start dmg t dur homing arc toxic aim_air"
const CAMERA := "position yaw pitch dist dist_target"
const REVIEW := "snapshots events _next_sample"

static func _fields(obj, names: String) -> Dictionary:
	var result := {}
	for key in names.split(" "):
		result[key] = obj.get(key)
	return result

static func _apply(obj, data: Dictionary, names: String) -> void:
	for key in names.split(" "):
		if data.has(key):
			var current = obj.get(key)
			if current is Array:
				current.assign(data[key])
			else:
				obj.set(key, data[key])

static func _refs(obj, names: String) -> Dictionary:
	var links := {}
	for key in names.split(" "):
		links[key] = Game.nid(obj.get(key))
	return links

static func _link(obj, data: Dictionary, names: String) -> void:
	for key in names.split(" "):
		obj.set(key, Game.obj(data.get(key, 0)))

static func _objects(ids: Array) -> Array:
	var found := []
	for id in ids:
		var o = Game.obj(id)
		if o != null:
			found.append(o)
	return found

static func _id_lists(groups: Dictionary) -> Dictionary:
	var result := {}
	for k in groups:
		result[k] = Game.nids(groups[k])
	return result

static func _object_lists(data: Dictionary) -> Dictionary:
	var groups := {}
	for k in data:
		groups[k] = _objects(data[k])
	return groups

static func _site_values(sites: Array, names: Array) -> Array:
	var values := []
	for site in sites:
		var state := {}
		for key in names:
			state[key] = site.get(key, 0.0)
		values.append(state)
	return values

static func capture(main) -> Dictionary:
	var ls = Game.lockstep
	var state := {"cfg": main.match_config.duplicate(true), "game": _fields(Game, GAME),
		"people": Game.players, "next_id": Game._next_nid, "rng": Game.rng.state,
		"tick": ls.tick, "jobs": ls._jobs, "seq": ls._job_seq,
		"depots": [], "objects": [], "formations": [], "shots": [], "ai": {},
		"camera": _fields(Game.cam, CAMERA), "selection": Game.nids(Game.ctrl.selection),
		"groups": _id_lists(Game.ctrl.groups), "fog": Game.fog_exp, "visible": Game.fog_vis,
		"ground": Game.occ_img.get_data(), "opening_complete": Game.hud._opening_complete,
		"houses": Strongholds.state(),
		"trees_down": Vegetation.felled.duplicate(),
		"fall_dirs": Vegetation.fall_dirs.duplicate(), "charred": Vegetation.charred.keys(),
		"scars": Game.terrain.battle.scars.image.get_data(), "fences": Game.terrain.battle.fences.broken.duplicate(),
		"craters": Game.terrain.craters.capture(),
		"ruts": Game.terrain.battle.ruts.capture(),
		"furrows": Game.terrain.furrows.capture(),
		"day": _fields(Game.daynight, "start_hour cycle_minutes hour"), "review": _fields(Game.battle_review, REVIEW)}
	for d in Game.depots:
		state.depots.append({"id": Game.nid(d), "supply": d.supply})
	var layouts := []
	for o in Game.units_root.get_children():
		if not o.alive or o.is_depot:
			continue
		var item := {"id": Game.nid(o), "type": o.def.id, "owner": o.owner_id}
		if o.is_building:
			item.merge({"cell": o.center_cell, "complete": o.complete, "state": _fields(o, BUILDING), "refs": _refs(o, "target burst_target")})
		else:
			item.merge({"state": _fields(o, UNIT), "refs": _refs(o, LINKS), "wings": Game.nids(o._wings),
				"riders": Game.nids(o.passengers),
				"stealth": o.stealthed, "body": o.body.transform})
			if o.cover_goal.is_finite() or maxf(o.cover_until,o.shelter_until)>Game.time or o.cover_retry>Game.time:
				item.state.merge(_fields(o,COVER))
			if o.model.has("field_drive"):
				item["field_drive"] = o.model.field_drive.snapshot()
			if o.model.has("hull_motion"):
				item["hull_motion"] = o.model.hull_motion.snapshot()
				if o.armor_impacts!=null:
					item["armor_impacts"] = o.armor_impacts.snapshot(o._track_side)
			if not o.ability_state.is_empty() and not o.ability_option.is_empty():
				item["ability_option"] = o.ability_option
			if not o.target_marks.is_empty():
				item["target_marks"] = o.target_marks.duplicate()
			for key in ["truce", "guard_weapon"]:
				if o.has_meta(key):
					item[key] = o.get_meta(key)
			if o.has_meta("march_layout"):
				var layout: Dictionary = o.get_meta("march_layout")
				var index := layouts.find_custom(func(other): return is_same(other, layout))
				if index < 0:
					index = layouts.size()
					layouts.append(layout)
				item.formation = index
		if o.turret != null:
			item.turret = o.turret.transform
		state.objects.append(item)
	state.formations = layouts
	for shot in Game.fx_root.get_children():
		if shot.get_script() == Projectile and not shot.is_queued_for_deletion():
			var data := _fields(shot, SHOT)
			data.refs = _refs(shot, "src target")
			state.shots.append(data)
	for p in Game.players:
		var ai = main.get_node_or_null("AI_%d" % p.id)
		if ai != null:
			var data := _fields(ai, AI)
			data.rng = ai.rng.state
			for key in ["attackers", "event_squad", "raiders", "returning_bikes", "logistics_guards", "loading_guards"]:
				data[key] = Game.nids(ai.get(key))
			state.ai[p.id] = data
	if Game.mission != null:
		var m = Game.mission
		state.mission = _fields(m, MISSION)
		state.mission.rng = m.mission_rng.state
		state.mission.tags = _id_lists(m.tags)
		state.mission.bld_tags = _id_lists(m.bld_tags)
	if Game.outposts != null:
		state.outposts = _site_values(Game.outposts.sites, ["owner", "by", "t", "see"])
		state.outpost_tick = Game.outposts._tick
	if Game.coastal_control != null:
		state.coast = _fields(Game.coastal_control, "scores winner _next_sample")
		state.coast.sites = _site_values(Game.coastal_control.sites, ["land_owner", "sea_owner"])
	var events = main.get_node_or_null("SkirmishEvents")
	if events != null:
		state.events = _fields(events, "next_t gap _last_kind")
		state.events.rng = events._rng.state
		state.events.active = events.ev.duplicate()
		state.events.active.erase("node")
		state.events.active.erase("label")
	return state

static func valid(s: Dictionary) -> bool:
	for k in ["cfg", "game", "ai", "camera", "groups", "day", "review"]:
		if not s.get(k) is Dictionary:
			return false
	for k in ["people", "depots", "objects", "shots", "formations", "selection", "jobs"]:
		if not s.get(k) is Array:
			return false
	if not s.get("houses", []) is Array or not s.get("houses", []).all(func(v): return v is float and is_finite(v)):
		return false
	for k in ["rng", "next_id", "seq", "tick"]:
		if not s.get(k) is int:
			return false
	var cfg: Dictionary = s.cfg
	if not cfg.get("map") is Dictionary or not cfg.has_all(["faction", "enemies", "spectate", "difficulty"]) or cfg.has("net") or cfg.spectate:
		return false
	if not Defs.factions.has(cfg.faction) or s.people.size() < 2 or cfg.enemies < 1 or cfg.enemies > 3:
		return false
	if cfg.has("mission") != s.has("mission") or (cfg.has("mission") and (not s.mission is Dictionary or preload("res://scripts/missions.gd").by_id(cfg.mission).is_empty())):
		return false
	if cfg.map != Maps.clean(cfg.map) or Maps.layout(cfg.map).depots.size() != s.depots.size():
		return false
	for depot in s.depots:
		if not depot is Dictionary or not depot.has("supply"):
			return false
	var grid := int(cfg.map.get("size", 0)) / int(Game.CELL)
	if not _valid_landscape(s,grid):
		return false
	if grid <= 0 or not s.get("fog") is PackedByteArray or not s.get("visible") is PackedByteArray or not s.get("ground") is PackedByteArray or s.fog.size() != grid * grid or s.visible.size() != grid * grid or s.ground.size() != grid * grid * 4:
		return false
	for p in s.people:
		if not p is Dictionary or not p.has_all(["id", "faction", "res", "upgrades", "ai", "alive", "team", "start"]) or not Defs.factions.has(p.faction):
			return false
	var ids := {}
	for item in s.depots + s.objects:
		if not item is Dictionary or not item.get("id") is int or item.id <= 0 or item.id > s.next_id or ids.has(item.id):
			return false
		ids[item.id] = true
	for item in s.objects:
		if not item.has_all(["type", "owner", "state", "refs"]) or item.owner < 0 or item.owner >= s.people.size():
			return false
		if not (Defs.buildings if item.has("cell") else Defs.units).has(item.type):
			return false
	return true

static func _valid_landscape(s: Dictionary, grid: int) -> bool:
	if not preload("res://scripts/furrow_field.gd").valid(s.get("furrows",{}),int(s.cfg.map["size"])):
		return false
	if not TrackRuts.valid(s.get("ruts",{}),int(s.cfg.map["size"])):
		return false
	var side := GroundScars.resolution(int(s.cfg.map["size"]))
	if s.has("scars") and (not s.scars is PackedByteArray or s.scars.size()!=side*side*4):
		return false
	var field = s.get("craters",{})
	if not field is Dictionary:
		return false
	if not field.is_empty():
		if not field.get("mask") is PackedByteArray or field.mask.size()!=side*side*4 or not field.get("hidden") is Dictionary:
			return false
		for cell in field.hidden:
			if not cell is Vector2i or cell.x<0 or cell.y<0 or cell.x>=grid or cell.y>=grid:
				return false
			var radius = field.hidden[cell]
			if not radius is float or not is_finite(radius) or radius<=0.0 or radius>14.0:
				return false
	for name in ["trees_down","charred"]:
		if not s.get(name,[]) is Array:
			return false
		for cell in s.get(name,[]):
			if not cell is Vector2i or cell.x<0 or cell.y<0 or cell.x>=grid or cell.y>=grid:
				return false
	for name in ["fall_dirs","fences"]:
		var entries = s.get(name,{})
		if not entries is Dictionary:
			return false
		for key in entries:
			if not key is Vector2i or not entries[key] is Vector3 or not entries[key].is_finite() or entries[key].length()>4.0:
				return false
	return true

static func restore(main, state: Dictionary) -> void:
	var battle = Game.terrain.battle
	battle.ruts.restore(state.get("ruts",{}))
	Game.terrain.furrows.restore(Game.terrain,state.get("furrows",{}))
	if state.has("scars"):
		battle.scars.restore(state.scars)
		# Vor der Kraterphysik waren nur die sichtbaren Mulden gespeichert.
		Game.terrain.craters.restore(Game.terrain,state.get("craters",{"mask":state.scars,"hidden":{}}))
	battle.fences.restore(state.get("fences",{}))
	for c in state.get("charred",[]):
		Vegetation.char_tree(c)
	var directions: Dictionary = state.get("fall_dirs",{})
	for c in state.get("trees_down", []):
		# Alte Spielstände haben nur Zellen. Immer dieselbe Richtung daraus ableiten.
		var fallback := Vector3.RIGHT.rotated(Vector3.UP,float(hash(c)%360)*PI/180.0)
		Vegetation.knock(c,directions.get(c,fallback),true)
	Strongholds.restore(state.get("houses", []))
	# Startgebäude belegen bereits Rasterzellen. Die gespeicherten Gebäude ersetzen sie vollständig.
	for o in Game.units + Game.buildings:
		if o.is_building:
			Game.set_cells(o.cells, false)
		o.get_parent().remove_child(o)
		o.queue_free()
	Game.units.clear()
	Game.buildings.clear()
	Game._by_nid.clear()
	Game.players = state.people.duplicate(true)
	var by_id := {}
	var story_tags := {}
	var saved_tags: Dictionary = state.get("mission", {}).get("tags", {})
	for tag in preload("res://scripts/heroes.gd").CAST:
		for id in saved_tags.get(tag, []):
			story_tags[id] = tag
	for i in Game.depots.size():
		var d = Game.depots[i]
		var record: Dictionary = state.depots[i]
		d.supply = record.supply
		d.take(0.0)
		by_id[record.id] = d
	for item in state.objects:
		var o
		if item.has("cell"):
			o = Game.spawn_building(item.type, item.owner, item.cell, item.complete)
			_apply(o, item.state, BUILDING)
			o.body.scale.y = lerpf(0.05, 1.0, o.progress)
			if o.complete:
				o._show_damage(false)
		else:
			o = Game.spawn_unit(item.type, item.owner, item.state.transform.origin, story_tags.get(item.id, ""))
			_apply(o, item.state, UNIT)
			_apply(o, item.state, COVER)
			o.ability_option = item.get("ability_option", "")
			o.target_marks = item.get("target_marks", {}).duplicate()
			o.body.transform = item.body
			if item.has("field_drive") and o.model.has("field_drive"):
				o.model.field_drive.restore(item.field_drive,o.speed_now)
			if o.model.has("hull_motion"):
				if not item.has("hull_motion"):
					# Alte Spielstände haben die Neigung direkt am Modell gespeichert.
					o.body.rotation.x = 0.0
				o.model.hull_motion.restore(item.get("hull_motion",{}),o.speed_now,o.heading)
				if item.has("armor_impacts"):
					o.armor_impacts = load("res://scripts/armor_impacts.gd").new()
					o.armor_impacts.restore(o,item.armor_impacts)
			o.body.visible = o.garrison < 0
			o._set_stealth(item.stealth)
			for key in ["truce", "guard_weapon"]:
				if item.has(key):
					o.set_meta(key, item[key])
			if item.has("formation"):
				o.set_meta("march_layout", state.formations[item.formation])
		if item.has("turret") and o.turret != null:
			o.turret.transform = item.turret
		by_id[item.id] = o
	Game._by_nid = by_id
	Game._next_nid = state.next_id
	for id in by_id:
		by_id[id].set_meta("nid", id)
	for item in state.objects:
		var o = by_id[item.id]
		_link(o, item.refs, LINKS if o.is_unit else "target burst_target")
		if o.is_unit:
			o._wings = _objects(item.wings)
			for rider in _objects(item.get("riders", [])):
				Transport.stow(rider, o)
	for data in state.shots:
		var shot = Projectile.new()
		Game.fx_root.add_child(shot)
		_apply(shot, data, SHOT)
		_link(shot, data.refs, "src target")
		shot._build_visual()
	# Das Erzeugen der Modelle kann Zufall ziehen und den Strombedarf neu berechnen.
	Game.players = state.people.duplicate(true)
	Game.rng.state = state.rng
	_apply(Game, state.game, GAME)
	Game.set_rain(Game.rain_target)
	var ls = Game.lockstep
	ls.tick = state.tick
	ls._jobs = state.jobs
	ls._job_seq = state.seq
	for pid in state.ai:
		var ai = main.get_node("AI_%d" % pid)
		var data: Dictionary = state.ai[pid]
		_apply(ai, data, AI)
		ai.rng.state = data.rng
		for k in ["attackers", "event_squad", "raiders", "returning_bikes", "logistics_guards", "loading_guards"]:
			ai.set(k, _objects(data.get(k, [])))
	if state.has("mission"):
		var m = Game.mission
		_apply(m, state.mission, MISSION)
		m.mission_rng.state = state.mission.rng
		m.tags = _object_lists(state.mission.tags)
		m.bld_tags = _object_lists(state.mission.bld_tags)
		m.resume_play()
	if state.has("outposts"):
		for i in state.outposts.size():
			Game.outposts.sites[i].merge(state.outposts[i], true)
		Game.outposts._tick = state.outpost_tick
	if state.has("coast"):
		_apply(Game.coastal_control, state.coast, "scores winner _next_sample")
		for i in state.coast.sites.size():
			Game.coastal_control.sites[i].merge(state.coast.sites[i], true)
	if state.has("events"):
		var events = main.get_node("SkirmishEvents")
		_apply(events, state.events, "next_t gap _last_kind")
		events._rng.state = state.events.rng
		events.restore_event(state.events.active)
	_apply(Game.battle_review, state.review, REVIEW)
	_apply(Game.daynight, state.day, "start_hour cycle_minutes hour")
	Game.daynight.apply(state.day.hour)
	Game.sight_mult = Game.daynight.sight_at(Game.time)
	Game.occ_img.set_data(Game.GRID, Game.GRID, false, Image.FORMAT_RGBA8, state.ground)
	Game.occ_tex.update(Game.occ_img)
	Game.fog_exp = state.fog
	Game.fog_vis = state.visible
	Game._fog_sig = -1
	Game._upload_fog()
	Game.refresh_unit_index()
	Game.update_fog_objects()
	_apply(Game.cam, state.camera, CAMERA)
	Game.cam._apply()
	Game.ctrl.groups = _object_lists(state.groups)
	Game.ctrl.set_selection(_objects(state.selection))
	Game.hud._opening_complete = state.get("opening_complete", Game.mission != null)
	Game.notify("Spielstand geladen.")
