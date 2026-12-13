extends RefCounted
## Prüft beide Feldtestspieler, ohne den persönlichen Feldzug zu lesen oder zu schreiben.
var verified := false

func check(r) -> bool:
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
