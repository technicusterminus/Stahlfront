extends RefCounted
## Entscheidung nach einem Sieg. Der Spielstand der Folgemission behält seinen Auftrag.
const PLANS := {
	"c5": {
		"source": "c4", "question": "Wie setzt Elin die Brückenbesatzung bei der Rettung der Zeugen ein?",
		"mobile": "Die Garde verfolgen", "hold": "Das Lazarett befestigen",
		"target": "Zerschlage den Kommandoposten der Garde. Von hier aus verfolgt sie die Zeugen.",
		"stand": "Schütze den Zugang zum Lazarett, bis alle Verwundeten verlegt sind.",
		"rally": ["me", 0, 18], "post": ["path:0.78", 0, 0],
		"heroes": ["pip", "falke"], "waves": [[20, "inf", 9], [66, "dunebuggy", 6], [118, "tank", 4]]
	},
	"r3": {
		"source": "r2", "question": "Nastja kennt die Route der Verfolger. Was meldet sie dem Siedlertreck?",
		"mobile": "Die Verfolger abschneiden", "hold": "Die Talstraße halten",
		"target": "Räume das Fahrzeuglager der Verfolger, damit die Familien das Passdorf verlassen können.",
		"stand": "Halte die Talstraße vor dem Lager für die nächsten Siedler frei.",
		"rally": ["path:0.20", 0, 0], "post": ["path:0.72", 0, 0],
		"heroes": ["funke", "mischa", "rescued"], "waves": [[25, "dunebuggy", 4], [78, "inf", 12], [132, "tank", 5]]
	},
	"s3": {
		"source": "s2", "question": "Wem überlässt Karga die Vorräte der Runde für Ashas Spurensuche?",
		"mobile": "Jago räumt den Fluchtweg", "hold": "Die Hirten sichern das Lager",
		"target": "Öffne den Fluchtweg für den Kartografen. Räume den Kontrollposten hinter dem Bunker.",
		"stand": "Schütze die Hirten am Rand des Lagers. Sie verstecken die Karten von Tobias Wehn.",
		"rally": ["me", 0, 24], "post": ["path:0.86", 0, 0],
		"heroes": ["asha"], "waves": [[18, "inf", 8], [60, "tank", 3], [100, "inf", 10], [145, "tank", 4]]
	}
}
const ROUTES := ["mobile", "hold"]
const EFFECT := {
	"mobile": "Fahrzeugproduktion aufbauen, zwei Fahrzeuge fertigen und den feindlichen Posten räumen.",
	"hold": "Zwei Abwehrstellungen errichten und mehrere Angriffswellen abfangen."
}

static func selected(id: String, progress: Dictionary) -> String:
	var orders = progress.get("orders")
	if not PLANS.has(id) or not orders is Dictionary:
		return ""
	var route = orders.get(PLANS[id].source)
	return route if route is String and route in ROUTES else ""

## Die Reserve folgt der Entscheidung bis nach Aurelia. Sie trifft an dem Ort ein,
## den die Truppe gerade erreicht hat, auch wenn die Basis weit entfernt liegt.
const SUPPORT := {
	"c6": ["advance", "am Brückenkopf"], "r4": ["shore", "am Viadukt"],
	"r5": ["mast2", "am zweiten Mast"], "r6": ["bridge", "an der Hauptbrücke"],
	"s4": ["gen", "bei Dorns Generator"], "s5": ["kasten2", "am zweiten Kasten"],
	"s6": ["tunnel", "am Westtunnel"]
}

static func reinforce(m: Dictionary, route: String) -> void:
	var point: Array = SUPPORT[m.id]
	var index: int = m.objectives.find_custom(func(o): return o.id == point[0])
	var goal: Dictionary = m.objectives[index]
	if not goal.has("done"):
		goal.done = []
	var mobile := route == "mobile"
	var effect := "zwei Fahrzeuge" if mobile else "vier Wachleute und volle Versorgung für die Eskorte"
	m.brief += "\n\nDeine Reserve erwartet dich %s. Dort erhältst du %s." % [point[1], effect]
	goal.done.append({"do": "banner", "text": "MOBILE RESERVE" if mobile else "FELDLAGER · ESKORTE VERSORGT", "secs": 4.0})
	if not mobile:
		goal.done.append({"do": "heal", "tag": "army"})
		goal.done.append({"do": "heal", "tag": "veterans"})
	var vehicle := "buggy" if m.faction == "shadow" else "tank"
	goal.done.append({"do": "spawn", "side": "me", "at": goal.mark, "n": 2 if mobile else 4,
		"def": vehicle if mobile else "inf", "tag": "army", "spread": 7.0})

static func decide(progress: Dictionary, id: String, route: String) -> bool:
	if not PLANS.has(id) or not route in ROUTES:
		return false
	var source: String = PLANS[id].source
	if not progress.get("done") is Array or not progress.done.has(source):
		return false
	if not progress.get("orders") is Dictionary:
		progress.orders = {}
	progress.orders[source] = route
	return true

static func extend(m: Dictionary, route: String) -> void:
	if not PLANS.has(m.id) or not route in ROUTES:
		return
	var plan: Dictionary = PLANS[m.id]
	m.order = route
	m.credits = maxi(m.credits, 7500)
	m.brief += "\n\n" + EFFECT[route]
	m.brief += " Beginne vor der Rettung mit dem Ausbau und lass eine Wache im Lazarett." if m.id == "c5" else " Du kannst bereits unterwegs mit dem Bau beginnen."
	var story: Dictionary = m.objectives.back()
	if not story.has("done"):
		story.done = []
	story.done.append({"do": "banner", "text": plan[route].to_upper(), "secs": 5.0})
	var roles := ["supply", "barracks"]
	if m.faction != "shadow":
		roles.insert(1, "power")
	var needs := []
	for role in roles:
		needs.append({"t": "build", "role": role})
	var index: int = m.objectives.size()
	if m.id == "c5":
		index = 0
		for goal in m.objectives:
			if goal.id == "hold":
				goal.text = "Schütze das Hauptquartier am Lazarett. Fange die Garde mit den neu ausgebildeten Einheiten ab, bis Brandt die Spur gesichert hat."
				goal.mark = ["me", 0, 0]
				goal.mark_tag = "guard"
	elif m.id == "s3":
		index = m.objectives.find_custom(func(o): return o.id == "a1_camp0")
	m.objectives.insert(index, {"id": "base_supply", "act": true, "text": "Baue die Versorgung und Ausbildung im Lager auf.",
		"mark": ["me", 0, 10], "c": {"t": "all", "c": needs}})
	if route == "mobile":
		_mobile(m, plan)
	else:
		_hold(m, plan)
	m.lose.append({"c": {"t": "not", "c": {"t": "build", "role": "hq"}}, "text": "Das Hauptquartier ist verloren."})
	m.brief += " Schütze dein Hauptquartier während des gesamten Einsatzes."

static func _mobile(m: Dictionary, plan: Dictionary) -> void:
	var site: Array = plan.post
	# Erst nach der Rettung aufbauen. Am Lazarett läge Pip sonst schon beim Start in Reichweite.
	var previous: Dictionary = m.objectives.back()
	if not previous.has("done"):
		previous.done = []
	for role in ["factory", "defense"]:
		previous.done.append({"do": "build", "side": "enemy", "role": role, "near": site, "tag": "order_post"})
	var guard := ["path:0.55", 0, 0]
	m.objectives.append({"id": "base_factory", "act": true, "text": "Baue eine Fabrik und produziere dort zwei Fahrzeuge deiner Wahl.",
		"mark": ["me", 0, 10], "c": {"t": "all", "c": [{"t": "build", "role": "factory"}, {"t": "produced", "n": 2}]},
		"done": [{"do": "reveal", "at": site, "r": 32.0},
			{"do": "spawn", "side": "enemy", "def": "inf", "n": 9, "at": guard, "spread": 9.0, "tag": "post_guard"},
			{"do": "spawn", "side": "enemy", "def": "tank", "n": 4, "at": guard, "spread": 7.0, "tag": "post_guard"}]})
	m.objectives.append({"id": "base_guard", "act": true, "text": "Fange die mobile Wache am Posten ab.",
		"mark_tag": "post_guard", "c": {"t": "not", "c": {"t": "tag_alive", "tag": "post_guard", "n": 1}}})
	m.objectives.append({"id": "a1_camp_order", "act": true, "text": plan.target, "mark": site,
		"c": {"t": "bld_dead", "tag": "order_post"}})

static func _hold(m: Dictionary, plan: Dictionary) -> void:
	m.objectives.append({"id": "base_fort", "act": true, "text": "Baue zwei Abwehrstellungen. Sammle deine Truppen am markierten Zugang, bevor die zweite Stellung fertig ist.",
		"mark": plan.rally, "c": {"t": "build", "role": "defense", "n": 2},
		"done": [{"do": "flag", "f": "order_wave"}, {"do": "combat_alert"}]})
	var total := 0
	var arrivals := []
	for wave in plan.waves:
		arrivals.append(wave[0])
		total += int(wave[2])
		m.events.append({"when": {"t": "since", "f": "order_wave", "s": wave[0]}, "do": [
			{"do": "spawn", "side": "enemy", "def": wave[1], "n": wave[2], "at": ["path:0.40", 0, 0],
				"tag": "order_attack", "attack_at": plan.rally, "spread": 8.0}]})
	m.objectives.append({"id": "base_hold", "act": true, "text": plan.stand, "waves": arrivals, "wave_key": "order_wave",
		"mark": plan.rally, "mark_tag": "order_attack", "c": {"t": "tag_dead", "tag": "order_attack", "n": total}})
