extends RefCounted
## Der Einsatz in Aurelia liegt vor der letzten Entscheidung der Hauptfiguren.
const CHAPTERS := {
	"c7": {"after": "handover", "unit": "Sanitätswagen", "goal": "Bringe die Familien aus Elins Listen in Sicherheit.",
		"work": "Gleiche die Namen mit dem Melderegister ab.", "end": "Evakuiere die Vermissten aus der Altstadt.",
		"heroes": ["elin", "mira", "brandt"], "place": ["mid", 0, 92]},
	"r7": {"after": "a1_hold", "unit": "Bautrupp", "goal": "Stelle die Belüftung für Funkes zweiten Tunnelabschnitt wieder her.",
		"work": "Setze die Pumpen an der Zufahrt wieder in Gang.", "end": "Schließe die Notlüftung am Westschacht an.",
		"heroes": ["funke", "ilja"], "place": ["site:metro_west", 0, 0]},
	"s7": {"after": "a1_hold", "unit": "Bus der Runde", "goal": "Hole die Gesandten beider Lager zum Feuer.",
		"work": "Sammle die ersten Familien am Stadtrand.", "end": "Nimm die letzten Gesandten im Glasviertel auf.",
		"heroes": ["asha", "jago", "karga"], "place": ["mid", -44, 87]}
}

static func _flag(key: String) -> Dictionary:
	return {"do": "flag", "f": key}

static func _drive(id: String, text: String, at: Array, actions: Array) -> Dictionary:
	return {"id": id, "act": true, "mark": at, "text": text, "select_party": "Kolonne",
		"c": {"t": "tag_reach", "tag": "transport", "at": at, "n": 2, "r": 24.0}, "done": actions}

static func _attack(m: Dictionary, key: String, delay: int, origin: Array, at: Array, unit: String, n: int) -> void:
	m.events.append({"when": {"t": "since", "f": key, "s": delay}, "do": [
		{"do": "combat_alert"}, {"do": "spawn", "side": "enemy", "def": unit, "n": n,
			"at": origin, "tag": key, "spread": 9.0, "attack_at": at}]})

static func _defend(m: Dictionary, key: String, at: Array, origin: Array, text: String) -> Dictionary:
	# Die Allianz muss nach der Ostmetro quer durch die Stadt zum Westschacht.
	var schedule := [15, 46, 79, 112] if m.id == "r7" and key == "final_station" else [18, 60, 106, 152]
	var types := ["inf", "tank", "inf", "tank"]
	var sizes := [9, 4, 12, 6]
	for i in schedule.size():
		_attack(m, key, schedule[i], origin, at, types[i], sizes[i])
	return {"id": key, "act": true, "text": text, "mark": at, "mark_tag": key, "waves": schedule, "wave_key": key,
		"c": {"t": "tag_dead", "tag": key, "n": sizes.reduce(func(a, b): return a + b)}}

static func _work(m: Dictionary, key: String, at: Array, origin: Array, text: String) -> Dictionary:
	_attack(m, key, 12, origin, at, "inf", 8)
	_attack(m, key, 48, origin, at, "tank", 4)
	_attack(m, key, 82, origin, at, "inf", 10)
	return {"id": key, "act": true, "mark": at, "approach": origin, "select_party": "Kolonne",
		"text": text + " Halte zwei Wagen 105 Sekunden am Ziel. Die rote Markierung zeigt die Angriffsrichtung.",
		"c": {"t": "station_time", "key": key, "s": 105.0,
			"presence": {"t": "tag_reach", "tag": "transport", "at": at, "n": 2, "r": 32.0}},
		"done": [{"do": "heal", "tag": "transport"}]}

static func extend(m: Dictionary, route: String) -> void:
	var story: Dictionary = CHAPTERS[m.id]
	var index: int = m.objectives.find_custom(func(o): return o.id == story.after)
	assert(index >= 0)
	m.credits = 8500
	m.brief += "\n\n" + story.goal + " Baue die Basis aus und schütze das Hauptquartier. Mindestens zwei der drei Wagen müssen bis zur Kuppel durchkommen."
	var start: Dictionary = m.objectives[index]
	if not start.has("done"):
		start.done = []
	start.done.append_array([_flag("final_gate"), {"do": "banner", "text": "AURELIA · DIE ZUFAHRT", "secs": 4.0}])
	var home := ["me", 0, 24]
	var road := ["path:0.29", 0, 0]
	var east := ["site:metro_ost", 0, 0]
	var goals := []
	var buildings := [{"t": "build", "role": "supply"}, {"t": "build", "role": "barracks"}, {"t": "build", "role": "factory"}]
	if m.faction != "shadow":
		buildings.append({"t": "build", "role": "power"})
	goals.append({"id": "base_supply", "act": true, "text": "Sichere die Zufahrt und baue die Basis aus. Die erste Welle ist unterwegs.",
		"mark": home, "c": {"t": "all", "c": buildings}})
	var gate := _defend(m, "final_gate", home, road, "Schlage die vier Angriffe auf das Lager zurück. Die Kolonne wartet auf das Signal.")
	gate.done = [{"do": "spawn", "side": "me", "def": "harv", "tag": "transport", "n": 3, "name": story.unit,
		"at": home, "speed": 0.59 if m.id == "r7" else 0.43, "hp": 3.0}, {"do": "banner", "text": "DREI WAGEN · " + story.unit.to_upper()}]
	goals.append(gate)
	goals.append(_drive("final_road", story.goal + " Begleite mindestens zwei Wagen zur Zufahrt.", road, []))
	var first := _work(m, "final_relay", road, ["path:0.39", 0, 0], story.work)
	goals.append(first)
	if route == "mobile":
		m.brief += " Dein mobiler Verband muss zwei Posten auf der Oststraße räumen."
		for i in 2:
			var site := ["path:0.64", 0, 0] if i == 0 else ["path:0.81", 0, 0]
			var tag := "a1_camp_final%d" % i
			for role in ["barracks" if i == 0 else "factory", "defense"]:
				first.done.append({"do": "build", "side": "enemy", "role": role, "near": site, "tag": tag})
			first.done.append({"do": "spawn", "side": "enemy", "def": "inf", "at": site, "n": 10, "tag": "final_patrol"})
			goals.append({"id": tag, "act": true, "mark": site, "c": {"t": "bld_dead", "tag": tag},
				"text": "Lass die Kolonne an der Zufahrt und räume die Kaserne auf der Oststraße." if i == 0 else "Zerstöre das Fahrzeuglager am Ende der Straße."})
	else:
		m.brief += " Halte die Zufahrt, während die Reserve die Oststraße öffnet."
		first.done.append(_flag("final_line"))
		goals.append(_defend(m, "final_line", road, ["path:0.43", 0, 0], "Schütze die Kolonne, bis die Reserve die Oststraße geöffnet hat."))
	goals.append(_drive("final_east", "Eskortiere zwei Wagen zum östlichen Metrozugang.", east, [_flag("final_station")]))
	goals.append(_defend(m, "final_station", east, ["mid", 159, 22], "Sichere die Metro gegen vier Wellen, bis der Bahnsteig geräumt ist."))
	goals.append(_drive("final_city", "Begleite die Kolonne zum letzten Einsatzort. " + story.end, story.place, []))
	goals.append(_work(m, "final_transfer", story.place, ["mid", -22, 160], story.end))
	goals.append(_drive("final_dome", "Bringe zwei Wagen unter den Schutz der Kuppel.", ["mid", 0, 45],
		[_flag("delivered"), {"do": "banner", "text": "DIE KOLONNE IST IN SICHERHEIT"}]))
	m.objectives = m.objectives.slice(0, index + 1) + goals + m.objectives.slice(index + 1)
	m.lose.append({"c": {"t": "not", "c": {"t": "build", "role": "hq"}}, "text": "Das Hauptquartier ist verloren."})
	m.lose.append({"c": {"t": "all", "c": [{"t": "tag_dead", "tag": "transport", "n": 2}, {"t": "not", "c": {"t": "flag", "f": "delivered"}}]},
		"text": "Zwei Wagen der Kolonne sind verloren."})
