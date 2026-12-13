extends RefCounted
## Prüft beide Feldtestspieler, ohne den persönlichen Feldzug zu lesen oder zu schreiben.
var verified := false
var _responded := false

func check(r) -> bool:
	if r._incident != null and r.main.args.has("turn") and r.done.has(r._incident.call_data.after) and not _responded:
		if not _check_response(r, int(r.main.args.turn) - 1):
			push_error("Funkantwort oder ihre Wirkung fehlt bei " + r.m.id)
			return false
		_responded = true
	if verified or not r.Missions.Orders.PLANS.has(r.m.id):
		return true
	var route: String = r.main.args.get("route", "mobile")
	if r.m.get("order") != route or r.main.match_config.get("campaign_order") != route:
		push_error("Auftrag weicht von der gewählten Route ab.")
		return false
	if not r.done.has("base_factory" if route == "mobile" else "base_fort"):
		return true
	var posts: Array = r.bld_tags.get("order_post", [])
	var output := int(r.flags.get("factory_output", 0))
	print("AUFTRAG ", route, " Gebäude am Posten ", posts.size(), " Fahrzeuge ", output)
	if route == "mobile" and (output < 2 or posts.size() != 2):
		push_error("Produktion oder Vorposten fehlt.")
		return false
	if route == "hold" and (not r.flags.has("order_wave") or not posts.is_empty()):
		push_error("Falscher Verteidigungsauftrag.")
		return false
	verified = true
	return true

func _check_response(r, choice: int) -> bool:
	var panel = r._incident
	if not panel.visible or r.flags.has("call_choice") or choice not in [0, 1]:
		return false
	var army: int = r._alive("army").size()
	var game = r.get_node("/root/Game")
	var money: float = game.players[0].credits
	var tag: String = {"c3": "convoy", "r3": "mischa", "r4": "convoy", "s4": "transport"}.get(r.m.id, "")
	var unit = r._alive(tag).front() if tag != "" else null
	var hp: float = unit.max_hp if unit else 0.0
	var speed: float = unit.def.speed if unit else 0.0
	panel.answers[choice].pressed.emit()
	panel.answers[1 - choice].pressed.emit()
	if r.flags.get("call_choice") != choice:
		return false
	if choice == 1 and r.m.id in ["c4", "s4", "s5"]:
		var goal: Array = {"c4": ["bearing", 16], "s4": ["repair", 12], "s5": ["copy3", 10]}[r.m.id]
		return r._objs.any(func(o): return o.id == goal[0] and o.c.s == goal[1])
	match r.m.id:
		"c3", "r3":
			var west: bool = r.m.id == "c3"
			return is_equal_approx(unit.max_hp, hp * (1.25 if west else 1.4)) if choice == 0 else is_equal_approx(unit.def.speed, speed * (1.35 if west else 1.45))
		"c4":
			return r._alive("army").size() == army + 4
		"c5":
			return is_equal_approx(game.players[0].credits - money, 1500.0 if choice == 1 else 0.0)
		"r4":
			return is_equal_approx(unit.def.speed, speed * (1.5 if choice == 1 else 1.0))
		"s3":
			return r._alive("army").size() == army + 2 if choice == 1 else r._alive("a1_guard").any(func(g): return g.order == "move")
		"s4":
			return is_equal_approx(unit.max_hp, hp * 1.3)
		"s5":
			return r.m.events.any(func(e): return e.get("diversion") == "pursuit" and e.do.all(func(a): return a.get("attack_at") == panel.call_data.at and not a.has("attack_tag")))
	return true
