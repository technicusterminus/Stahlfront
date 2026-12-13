extends RefCounted
## Gemeinsame Befehle für Feldtest und --missionplay. Kein Eingriff in Spielwerte oder Positionen.
var r
var next_order := 1.0
var current := ""
var since := 0.0

func _init(runner) -> void:
	r = runner

func tick(t: float) -> void:
	if t < next_order:
		return
	next_order = t + 3.0
	for goal in r._objs:
		if r.done.has(goal.id) or goal.get("optional", false) or not r._visible(goal):
			continue
		if goal.id != current:
			current = goal.id
			since = t
		play(goal, t - since)
		return

func _ground() -> Array:
	return r._mine(func(u): return u.def.role == "combat" and not u.flying and not u.naval)

func _move(units: Array, point: Vector3, fight := true) -> void:
	if not units.is_empty():
		Game.ctrl._formation_move(units, point, fight)

func _attack(units: Array, tag: String) -> void:
	var targets: Array = r._alive(tag)
	if not units.is_empty() and not targets.is_empty():
		Game.issue(["attack", Game.nids(units), Game.nid(targets.front())])

func play(goal: Dictionary, elapsed: float) -> void:
	var dest: Vector3 = r._objective_destination(goal)
	if not dest.is_finite() and goal.id not in ["pass", "drone", "counter"]:
		return
	var dome: Vector3 = r._pos(["mid", 6, 45])
	match r.m.id:
		"c2":
			if goal.id == "search":
				_move(r._alive("escort"), dest)
				_attack(r._alive("wing"), "search")
			elif goal.id in ["relay", "tape"]:
				_move(r._alive("escort"), dest)
				_move(r._alive("wing"), dest)
				if elapsed >= 6.0:
					_move(r._alive("recorder"), dest, false)
			else:
				_move(r._alive("wing"), dest, false)
		"c3":
			if goal.id in ["pass", "drone"]:
				_move(_ground(), r._pos(["mid", 0, 0]))
				_move(r._alive("convoy"), r._pos(["mid", 0, 0]), false)
				_attack(_ground(), "drone")
			else:
				_move(_ground(), dest)
				if goal.id != "roadblock" and elapsed >= 6.0:
					_move(r._alive(goal.c.tag), dest, false)
		"c4":
			if goal.id == "bearing":
				var army := _ground()
				var posts: Array = r._stations(goal.c)
				var west: Vector3 = r._pos(posts[0].at)
				army.sort_custom(func(a, b): return a.position.distance_squared_to(west) < b.position.distance_squared_to(west))
				var split := floori(army.size() * 0.5)
				_move(army.slice(0, split), west)
				_move(army.slice(split), r._pos(posts[1].at))
			elif goal.id in ["bridge", "counter", "hounds"]:
				var foes: Array = r._alive(goal.id)
				if not foes.is_empty():
					_move(_ground(), foes.front().position)
					_attack(r._alive("wing"), goal.id)
			else:
				_move(_ground(), dest)
		"c7":
			if goal.id == "handover":
				_move(r._alive("army"), dest)
				_move(r._alive("elin"), dest, false)
				return
			if goal.id in ["archive", "backup", "names"]:
				_move(r._alive("army"), r._pos(["mid", -44, 87]))
				_move(r._alive("brandt" if goal.id == "backup" else "elin"), dest, false)
				return
			var leaders: Array = r._alive("elin") + r._alive("mira") + r._alive("brandt")
			_move(_ground().filter(func(u): return not leaders.has(u)), dome)
			if goal.id in ["cut", "shield"]:
				_move(r._alive("elin"), dest, false)
