extends RefCounted
## Testspieler für die Gefechtsabschnitte der langen Kapitel.
## Er zahlt alles regulär und gibt Befehle über Game.issue, also auf demselben Weg wie Mausklicks.

var _t := 0.0

## Übernimmt nur den aktuell sichtbaren Gefechtsauftrag.
func tick(r, t: float) -> bool:
	var goal = null
	for o in r._objs:
		if not r.done.has(o["id"]) and not o.get("optional", false):
			goal = o
			break
	if goal == null or not goal.get("act", false):
		if r.m.id == "c5" and r.m.has("order") and t >= _t:
			_t = t + 4.0
			var defenders := build_base(r)
			if r.done.has("home") and not defenders.is_empty():
				var home: Vector3 = Game.players[0].start
				var guard: Array = r._alive("guard")
				guard.sort_custom(func(a, b): return a.position.distance_squared_to(home) < b.position.distance_squared_to(home))
				var point: Vector3 = home if guard.is_empty() else guard.front().position
				Game.ctrl._formation_move(defenders, point, true)
				return true
		return false
	if t < _t:
		return true
	_t = t + 4.0
	var army := build_base(r)
	var id: String = String(goal["id"])
	if goal.c.t == "pickups":
		var cars: Array = r._alive("transport")
		var stops: Array = r._objs.filter(func(o): return o.id in goal.c.ids)
		if r.m.legacy_route == "hold":
			stops.reverse()
		for i in mini(2, mini(stops.size(), cars.size())):
			if not r.done.has(stops[i].id):
				Game.issue(["move", [Game.nid(cars[i])], [r._pos(stops[i].mark)], false])
	elif id == "final_station" and goal.c.t == "station_time" and goal.c.key == "pressure":
		var posts: Array = goal.c.presence.c
		# Nach Verlusten und Neuzugängen möglichst niemanden quer durch die Stadt schicken.
		var north: Vector3 = r._pos(posts[0].at)
		var south: Vector3 = r._pos(posts[1].at)
		var axis := north - south
		army.sort_custom(func(a, b): return a.position.dot(axis) > b.position.dot(axis))
		var split := army.size() / 2
		for i in 2:
			var crew: Array = army.slice(0, split) if i == 0 else army.slice(split)
			if not crew.is_empty():
				# Die ersten sechs halten die Pumpe, die übrigen dürfen Angreifer verfolgen.
				var keepers: Array = crew.slice(0, 6)
				var target: Vector3 = r._pos(posts[i].at)
				Game.issue(["move", Game.nids(keepers), _ring(target, keepers.size()), false])
				if crew.size() > 6:
					Game.issue(["move", Game.nids(crew.slice(6)), _ring(target, crew.size() - 6), true])
	elif goal.c.t == "station_time" and goal.c.presence.has("max_units"):
		var envoys: Array = army.slice(0, 2)
		Game.issue(["move", Game.nids(envoys), _ring(r._pos(goal.mark), envoys.size()), false])
	elif id.begins_with("final_") and goal.c.t == "tag_reach":
		var dest: Vector3 = r._pos(goal.mark)
		var wagons: Array = r._alive("transport")
		Game.issue(["move", Game.nids(wagons), _ring(dest, wagons.size()), false])
		if not army.is_empty():
			Game.ctrl._formation_move(army, dest, true)
	elif id in ["convoy_meet", "convoy_home"]:
		var cargo: Array = r._alive("transport")
		var destination: Vector3 = r._pos(goal.mark)
		if not cargo.is_empty():
			Game.issue(["move", Game.nids(cargo), _ring(destination, cargo.size()), false])
		if not army.is_empty():
			Game.ctrl._formation_move(army, destination, true)
	elif army.is_empty():
		return true
	elif id in ["final_relay", "final_transfer"]:
		# Zwischen Angreifern und Kolonne sammeln, statt auf die Wagen zu fahren.
		var post: Vector3 = r._pos(goal.mark)
		var incoming: Array = r._alive(id)
		var approach: Vector3 = r._pos(goal.approach) if incoming.is_empty() else incoming.front().position
		Game.ctrl._formation_move(army, post.move_toward(approach, 29.0), true)
	elif id.begins_with("a1_camp"):
		var tg: Array = r.bld_tags.get(String(goal["c"]["tag"]), []).filter(func(b): return is_instance_valid(b) and b.alive)
		if not tg.is_empty():
			Game.issue(["move", Game.nids(army), _ring(tg[0].position, army.size()), true])
	elif id == "intercept":
		var tr: Array = r._alive("transport")
		if not tr.is_empty():
			Game.issue(["attack", Game.nids(army), Game.nid(tr[0])])
	elif id in ["a1_hold", "base_hold", "base_guard", "base_fort"] or id.begins_with("final_") or (id == "base_supply" and r.m.has("legacy_route")):
		var destination: Vector3 = r._objective_destination(goal)
		if destination.is_finite():
			Game.issue(["move", Game.nids(army), _ring(destination, army.size()), true])
	return true

func build_base(r) -> Array:
	var fac: String = Game.faction_of(0)
	var mine: Array = Game.buildings.filter(func(b): return b.alive and b.owner_id == 0)
	var dozers: Array = r._mine(func(u): return u.def["role"] == "dozer")
	var heroes: Array = []
	if r.m.id == "c7":
		for h in r.Missions.Finale.CHAPTERS.c7.heroes:
			heroes.append_array(r._alive(h))
	for h in r.m.get("auto", {}).get("heroes", []):
		heroes.append_array(r._alive(h))
	if r.m.has("order"):
		for h in r.Missions.Orders.PLANS[r.m.id].heroes:
			heroes.append_array(r._alive(h))
	var army: Array = r._mine(func(u): return u.def["role"] == "combat" and not u.flying and not u.naval and not heroes.has(u))
	var home: Vector3 = Game.players[0]["start"]
	# angefangene Bauten fertigstellen, sonst das nächste fehlende Gebäude setzen
	var site = null
	for b in mine:
		if not b.complete:
			site = b
	if site != null and not dozers.is_empty():
		Game.issue(["build", Game.nids(dozers), Game.nid(site)])
	elif not dozers.is_empty():
		var plan: Array = ["supply", "barracks", "factory"] if fac == "shadow" else ["supply", "power", "barracks", "factory"]
		if r.m.get("order") == "hold":
			plan.insert(plan.size() - 1, "defense")
		for role in plan:
			if mine.filter(func(b): return b.def.role == role).size() >= (2 if role == "defense" else 1):
				continue
			var id: String = fac + "_" + role
			if Game.afford_why(0, Defs.buildings[id]) == "":
				var near: Vector3 = home
				if role == "supply":
					near = _depot_near(home)
				elif role == "defense":
					near = r._pos(r.Missions.Orders.PLANS[r.m.id].rally)
				var c := _spot(id, near)
				if c.x >= 0:
					Game.issue(["place", id, c, Game.nids(dozers)])
			break
	for b in mine:
		if not b.complete or not b.queue.is_empty():
			continue
		match String(b.def["role"]):
			"barracks":
				if army.size() < 40 and (not r.m.has("order") or Game.players[0].credits >= 3000):
					_train(b, fac + ("_at" if army.size() % 3 == 0 else "_inf"))
			"factory":
				if army.size() < 40 or (r.m.get("order") == "mobile" and r.flags.get("factory_output", 0) < 2):
					_train(b, fac + "_tank")
			"supply":
				var limit := 2 if r.m.has("order") else 5
				if r._mine(func(u): return u.def["role"] == "harvester").size() < limit:
					_train(b, fac + "_harv")
	return army

func _ring(p: Vector3, n: int) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * i / maxf(n, 1.0)
		out.append(p + Vector3(cos(a), 0, sin(a)) * (4.0 + (i % 4) * 2.0))
	return out

func _train(b, uid: String) -> void:
	if b.can_queue(uid) == "":
		Game.issue(["train", Game.nid(b), uid])

func _depot_near(home: Vector3) -> Vector3:
	var best := home
	var bd := 1e9
	for d in Game.depots:
		if is_instance_valid(d) and d.kind == "supply" and d.supply > 0.0:
			var dist: float = Game.flat_dist(d.position, home)
			if dist < bd:
				bd = dist
				best = d.position
	return best.lerp(home, 0.25) if bd < 90.0 else home

func _spot(id: String, near: Vector3) -> Vector2i:
	var c0: Vector2i = Game.world_to_cell(near)
	for rad in range(4, 24):
		for k in 20:
			var a := k * TAU / 20.0 + rad * 0.3
			var c := c0 + Vector2i(int(round(cos(a) * rad)), int(round(sin(a) * rad)))
			if Game.can_place(id, c, 0) == "":
				return c
	return Vector2i(-1, -1)
