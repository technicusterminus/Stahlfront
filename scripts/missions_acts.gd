extends RefCounted
## Der Einsatz beginnt mit den Figuren des Kapitels. Sein größerer Gefechtsabschnitt folgt
## auf einen abgeschlossenen Handlungsschritt. Bau und Ausbildung stehen jederzeit frei.

const OPERATIONS := {
	"r4": {"after": "build", "defend": ["mid", -20, 15], "text": "Halte den Zugang zur Behelfsbrücke für die vier Versorgungswagen offen.",
		"waves": [[24, "bike", 5], [65, "inf", 8], [109, "tech", 5], [154, "tank", 4], [196, "inf", 10]]},
	"r5": {"after": "secure_mast", "intercept": true, "from": ["path:0.64", 0, 0], "to": ["en", -12, 12]},
	"r6": {"after": "bridgehead", "posts": [[0.68, ["barracks", "defense"], 6], [0.81, ["factory", "defense"], 7]],
		"names": ["Unterbrich den Nachschub des Westbunds. Räume seinen ersten Vorposten an der Versorgungsstraße.", "Zerstöre das Fahrzeugdepot weiter entlang der Straße. Sammle deinen Verband anschließend wieder im Glasviertel."]},
	"r7": {"after": "fire", "defend": ["mid", 0, 45], "text": "Decke Wolkows Stellung am Prisma, während Funke durch den Schacht geht.",
		"waves": [[24, "inf", 6], [76, "tank", 3], [132, "dunebuggy", 5], [188, "tank", 4]]},
	"s1": {"after": "ambush", "defend": ["me", 0, 18], "text": "Der Spähtrupp hat gefunkt. Halte die Verstärkung vom Lager der Runde fern.",
		"waves": [[28, "inf", 6], [80, "dunebuggy", 3], [134, "inf", 8]]},
	"s2": {"after": "l1", "escort": "Evakuierungswagen", "from": ["mid", -49, 52], "via": ["path:0.22", 0, 0], "to": ["me", 0, 20],
		"pickup": "Drei Familienwagen warten rund um die Horchstelle. Wähle mindestens zwei und eskortiere sie zum Sammelpunkt.", "arrival": "Bring mindestens zwei Familienwagen ins eigene Lager.",
		"pickups": [
			["Wagen vom Passdorf", ["mid", -49, 52]],
			["Wagen der Hirten", ["path:0.16", 0, 0]],
			["Wagen vom Tunnel", ["path:0.35", 0, 0]],
		]},
	"s3": {"after": "read2", "posts": [[0.70, ["barracks", "defense"], 8]],
		"names": ["Öffne den Zugang zum alten Bunker. Räume den Vorposten am Pass."]},
	"s4": {"after": "gen", "escort": "Ersatzteilwagen", "from": ["me", -6, 18], "via": ["path:0.38", 0, 0], "to": ["mid", 0, -98],
		"pickup": "Begleite zwei der drei Ersatzteilwagen bis zur Kreuzung.", "arrival": "Bring zwei Wagen mit Ersatzteilen zu Dorns Werkstatt, damit Jago mit der Reparatur beginnen kann."},
	"s5": {"after": "copy2", "posts": [[0.67, ["defense", "power"], 6]],
		"names": ["Schalte den Wachposten auf der Nachschubroute des Westbunds aus. Begleite Asha und Lena anschließend zum Bahnhof."]},
	"s6": {"after": "under", "defend": ["mid", -60, 34], "text": "Fange die Verstärkung vor dem Westtunnel ab. Asha kann am Tunnelausgang in Deckung bleiben.",
		"waves": [[30, "inf", 6], [82, "tank", 3], [138, "dunebuggy", 5], [192, "tank", 4]]},
	"s7": {"after": "burn", "defend": ["mid", -14, 28], "text": "Schütze den Zugang zur Runde, damit die Gesandten ans Feuer kommen.",
		"waves": [[26, "inf", 5], [74, "dunebuggy", 3], [122, "tank", 2], [166, "inf", 6]]},
}

static func extend(missions: Array) -> Array:
	for m in missions:
		var op: Dictionary = OPERATIONS[m.id]
		var story: Array = m.objectives
		var index := story.find_custom(func(o): return o.id == op.after)
		assert(index >= 0, "Handlungsschritt fehlt: %s/%s" % [m.id, op.after])
		var activate: Array = story[index].get("done", []).duplicate()
		var tasks: Array = []
		if op.has("defend"):
			tasks = _defense(m, op, activate)
		elif op.has("posts"):
			tasks = _outposts(m, op)
		else:
			tasks = _transport(m, op, activate)
		story[index]["done"] = activate
		m.objectives = story.slice(0, index + 1) + tasks + story.slice(index + 1)
		m.credits = maxi(int(m.credits), 6500)
	return missions

static func _defense(m: Dictionary, op: Dictionary, activate: Array) -> Array:
	activate.append({"do": "flag", "f": "a1_wave"})
	activate.append({"do": "combat_alert"})
	var total := 0
	var arrivals := []
	for wave in op.waves:
		total += int(wave[2])
		arrivals.append(wave[0])
		m.events.append({"when": {"t": "since", "f": "a1_wave", "s": wave[0]}, "do": [
			{"do": "spawn", "side": "enemy", "def": wave[1], "n": wave[2], "at": ["path:0.74", 0, 0], "spread": 8.0, "tag": "a1_foe", "attack_at": op.defend}]})
	return [{"id": "a1_hold", "act": true, "text": op.text, "waves": arrivals, "mark": op.defend, "mark_tag": "a1_foe",
		"c": {"t": "tag_dead", "tag": "a1_foe", "n": total}}]

static func _outposts(m: Dictionary, op: Dictionary) -> Array:
	var tasks := []
	for i in op.posts.size():
		var post: Array = op.posts[i]
		var at := ["path:%.2f" % post[0], 0, 0]
		var tag := "a1_camp%d" % i
		for role in post[1]:
			m.setup.append({"do": "build", "side": "enemy", "role": role, "near": at, "tag": tag})
		m.setup.append({"do": "spawn", "side": "enemy", "def": "inf", "n": post[2], "at": at, "spread": 8.0, "tag": "a1_guard"})
		m.setup.append({"do": "spawn", "side": "enemy", "def": "at", "n": 2, "at": at, "spread": 6.0, "tag": "a1_guard"})
		tasks.append({"id": tag, "act": true, "text": op.names[i], "mark": at, "c": {"t": "bld_dead", "tag": tag}})
	return tasks

static func _transport(m: Dictionary, op: Dictionary, activate: Array) -> Array:
	const TAG := "transport"
	var hostile := op.has("intercept")
	var group := {"do": "spawn", "side": "enemy" if hostile else "me", "def": "harv", "n": 3,
		"at": op.from, "spread": 5.0, "speed": 0.4 if hostile else 0.7, "tag": TAG, "name": op.get("escort", "Funkwagen")}
	if op.has("pickups"):
		for pickup in op.pickups:
			var wagon := group.duplicate()
			wagon.merge({"name": pickup[0], "at": pickup[1], "n": 1, "spread": 0.0}, true)
			activate.append(wagon)
			activate.append({"do": "reveal", "at": pickup[1], "r": 13.0})
	else:
		activate.append(group)
		activate.append({"do": "reveal", "at": op.from, "r": 22.0})
	if hostile:
		activate.append({"do": "convoy", "tag": TAG, "to": op.to})
		m.lose.append({"c": {"t": "tag_reach", "tag": TAG, "at": op.to, "r": 14.0, "n": 2}, "text": "Zwei Funkwagen sind mit der Übertragung entkommen."})
		return [{"id": "intercept", "act": true, "text": "Fange zwei der drei Funkwagen ab, bevor sie das gegnerische Lager erreichen.",
			"mark_tag": TAG, "c": {"t": "tag_dead", "tag": TAG, "n": 2}}]
	var guards := {"do": "spawn", "side": "enemy", "def": "inf", "n": 5, "at": ["path:0.58", 0, 0],
		"spread": 5.0, "tag": "road_patrol", "attack_tag": TAG}
	if op.has("pickups"):
		guards.erase("attack_tag")
		guards["at"] = ["path:0.25", 0, 0]
		guards["spread"] = 2.0
		guards["attack_at"] = op.via
	m.lose.append({"c": {"t": "all", "c": [{"t": "tag_dead", "tag": TAG, "n": 2}, {"t": "not", "c": {"t": "flag", "f": "delivered"}}]},
		"text": "Es sind zu wenige Wagen übrig, um den Transport ans Ziel zu bringen."})
	var tasks := [{"id": "convoy_meet", "act": true, "text": op.pickup, "mark": op.via,
		"c": {"t": "tag_reach", "tag": TAG, "at": op.via, "n": 2, "r": 14.0}, "done": [guards, {"do": "combat_alert"}]}]
	if op.has("pickups"):
		tasks.append({"id": "convoy_all_home", "optional": true,
			"text": "Alle drei Familienwagen ins Lager bringen.", "result": "Alle drei Familienwagen gerettet",
			"c": {"t": "tag_reach", "tag": TAG, "at": op.to, "n": 3, "r": 14.0},
			"done": [{"do": "banner", "text": "DREI WAGEN GERETTET – DIE HIRTEN HELFEN"},
				{"do": "spawn", "side": "me", "def": "buggy", "n": 2, "at": op.to, "tag": "army"}]})
	tasks.append({"id": "convoy_home", "act": true, "text": op.arrival, "mark": op.to,
		"c": {"t": "tag_reach", "tag": TAG, "at": op.to, "n": 2, "r": 14.0}, "done": [{"do": "flag", "f": "delivered"}]})
	if op.has("pickups"):
		tasks.append({"id": "convoy_clear_road", "act": true, "text": "Schalte die Patrouille aus, bevor Karga zur nächsten Horchstelle geht.",
			"mark_tag": guards.tag, "c": {"t": "tag_dead", "tag": guards.tag, "n": guards.n}})
	return tasks
