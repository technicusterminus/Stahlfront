extends RefCounted
## Erster Akt für die kurzen Kampagnenkapitel (r4–r7, s1–s7): Basis aufbauen, Armee aufstellen, Angriffe abwehren,
## Vorposten zerstören. Danach läuft das Kapitel mit seinen eigenen Zielen und Dialogen weiter.
## Die Orte liegen auf dem Landweg zwischen beiden Startpunkten (Anker "path:0.6" = 60 % der Strecke), sind also
## auf jeder Karte erreichbar.

## Je Kapitel: waves = Angriffe [Sekunden nach Aufstellung der Armee, Einheit, Anzahl],
## camps = Vorposten [Anteil der Strecke, Gebäude, Wachen], extra = zusätzlich aufzustellende Kampfeinheiten,
## trucks = feindlicher Nachschubzug, collect = Credits, die zum Aufbruch bereitliegen müssen.
const ACTS := {
	"r4": {"title": "DIE KOLONNE SAMMELT SICH", "extra": 12,
		"waves": [[20, "bike", 5], [80, "inf", 8], [140, "tech", 5], [200, "tank", 4], [245, "inf", 10]],
		"camps": [[0.62, ["barracks", "defense"], 8]], "trucks": 0, "collect": 0},
	"r5": {"title": "DIE FUNKSTELLE SCHÜTZEN", "extra": 10,
		"waves": [[20, "dunebuggy", 4], [75, "inf", 8], [130, "tank", 4], [180, "inf", 8]],
		"camps": [[0.6, ["defense", "power"], 6]], "trucks": 4, "collect": 0},
	"r6": {"title": "DER RING UM AURELIA", "extra": 14,
		"waves": [[20, "inf", 8], [80, "dunebuggy", 5], [140, "tank", 5], [200, "at", 8]],
		"camps": [[0.52, ["barracks", "defense"], 8], [0.7, ["factory", "defense"], 10]], "trucks": 0, "collect": 0},
	"r7": {"title": "LASAREWS HINTERLAND", "extra": 12,
		"waves": [[20, "inf", 8], [75, "tank", 3], [135, "dunebuggy", 5], [195, "tank", 5]],
		"camps": [[0.72, ["defense", "barracks"], 8]], "trucks": 0, "collect": 3000},
	"s1": {"title": "DAS LAGER WIRD WEHRHAFT", "extra": 10,
		"waves": [[20, "inf", 6], [75, "dunebuggy", 3], [130, "inf", 8]],
		"camps": [[0.6, ["barracks"], 6]], "trucks": 0, "collect": 0},
	"s2": {"title": "DIE HORCHSTELLEN BRAUCHEN NACHSCHUB", "extra": 8,
		"waves": [[20, "dunebuggy", 3], [80, "inf", 8], [140, "tank", 3]],
		"camps": [], "trucks": 6, "collect": 3000},
	"s3": {"title": "ZWEI ARMEEN AM PASS", "extra": 12,
		"waves": [[20, "inf", 8], [80, "flame", 4], [140, "tank", 4], [200, "inf", 10]],
		"camps": [[0.58, ["barracks", "defense"], 8]], "trucks": 0, "collect": 0},
	"s4": {"title": "SCHROTT FÜR DIE WERKSTATT", "extra": 10,
		"waves": [[20, "inf", 8], [80, "tank", 3], [150, "flame", 5]],
		"camps": [[0.6, ["factory", "defense"], 8]], "trucks": 5, "collect": 4000},
	"s5": {"title": "DER WEG ZU DEN BEWEISEN", "extra": 12,
		"waves": [[20, "dunebuggy", 4], [80, "inf", 8], [140, "tank", 4], [200, "at", 8]],
		"camps": [[0.55, ["defense", "power"], 6]], "trucks": 4, "collect": 0},
	"s6": {"title": "DIE TUNNEL OFFEN HALTEN", "extra": 14,
		"waves": [[20, "inf", 8], [80, "tank", 4], [140, "dunebuggy", 6], [200, "tank", 5]],
		"camps": [[0.68, ["barracks", "defense"], 8]], "trucks": 0, "collect": 0},
	"s7": {"title": "RUHE FÜR DAS FEUER", "extra": 12,
		"waves": [[20, "inf", 6], [80, "dunebuggy", 4], [140, "tank", 3], [200, "inf", 8]],
		"camps": [[0.66, ["defense"], 6], [0.76, ["barracks", "defense"], 8]], "trucks": 0, "collect": 0},
}
## Hier stehen die Hauptfiguren schon mitten auf der Karte: sie kämpfen erst mit, wenn der erste Akt vorbei ist.
const GUARDED := ["r7", "s6", "s7"]

static func extend(list: Array) -> Array:
	for m in list:
		if ACTS.has(m["id"]):
			_extend(m, ACTS[m["id"]])
	return list

static func _banner(text: String, col := Color(1.0, 0.85, 0.4)) -> Dictionary:
	return {"do": "banner", "text": text, "secs": 3.6, "col": col}

static func _goal(id: String, text: String, c: Dictionary, done: Array = []) -> Dictionary:
	return {"id": "a1_" + id, "text": text, "c": c, "done": done, "act": true}

static func _extend(m: Dictionary, a: Dictionary) -> void:
	# spätere Angriffe an die größere Armee anpassen
	for o in m["objectives"]:
		_stronger(o.get("done", []))
	for ev in m.get("events", []):
		_stronger(ev["do"])
	var goals: Array = []
	var events: Array = []
	m["credits"] = maxi(int(m.get("credits", 0)), 6500)
	goals.append(_goal("supply", "Baue Nachschub und lass ihn anlaufen.", {"t": "build", "role": "supply", "n": 1}))
	if m["faction"] != "shadow":
		goals.append(_goal("power", "Baue ein Kraftwerk.", {"t": "build", "role": "power", "n": 1}))
	goals.append(_goal("barracks", "Baue eine Truppenunterkunft.", {"t": "build", "role": "barracks", "n": 1}))
	goals.append(_goal("factory", "Baue eine Fahrzeugfabrik.", {"t": "build", "role": "factory", "n": 1}))
	var have := 0
	for s in m.get("setup", []):
		if s.get("do", "") == "spawn" and s.get("side", "me") == "me" and not String(s["def"]) in ["harv", "dozer"]:
			have += int(s.get("n", 1))
	var need: int = have + int(a["extra"])
	goals.append(_goal("army", "Stelle eine Armee von %d Kampfeinheiten auf." % need, {"t": "count", "role": "combat", "n": need}, [
		{"do": "flag", "f": "a1_wave"}, _banner("ANGRIFFE AUF DIE BASIS", Color(1.0, 0.45, 0.35)), {"do": "combat_alert"}, {"do": "sfx", "name": "siren", "db": -3.0}]))
	var attackers := 0
	var arrivals: Array[int] = []
	for w in a["waves"]:
		attackers += int(w[2])
		arrivals.append(int(w[0]))
		events.append({"when": {"t": "since", "f": "a1_wave", "s": float(w[0])}, "do": [
			{"do": "spawn", "side": "enemy", "def": w[1], "n": w[2], "at": ["path:0.7", 0, 0], "spread": 8.0, "tag": "a1_foe", "attack": true}]})
	var defense := _goal("hold", "Wehre die Angriffswellen auf deine Basis ab.", {"t": "tag_dead", "tag": "a1_foe", "n": attackers}, [
		_banner("DIE ANGRIFFE SIND ABGEWEHRT", Color(0.6, 0.95, 0.65)), {"do": "flag", "f": "a1_go"}, {"do": "sfx", "name": "stinger"}])
	defense["waves"] = arrivals
	defense["mark_tag"] = "a1_foe"
	goals.append(defense)
	var setup: Array = m.get("setup", [])
	for i in (a["camps"] as Array).size():
		var c: Array = a["camps"][i]
		var at := ["path:%.2f" % float(c[0]), 0, 0]
		var tag := "a1_camp%d" % i
		for role in c[1]:
			setup.append({"do": "build", "side": "enemy", "role": role, "near": at, "tag": tag})
		setup.append({"do": "spawn", "side": "enemy", "def": "inf", "n": int(c[2]), "at": at, "spread": 9.0, "tag": "a1_guard"})
		setup.append({"do": "spawn", "side": "enemy", "def": "at", "n": 2, "at": at, "spread": 6.0, "tag": "a1_guard"})
		var text := "Zerstöre den feindlichen Vorposten (gelbe Markierung)." if i == 0 else "Zerstöre auch den zweiten Vorposten (gelbe Markierung)."
		var g := _goal("camp%d" % i, text, {"t": "bld_dead", "tag": tag}, [_banner("VORPOSTEN ZERSTÖRT"), {"do": "sfx", "name": "stinger"}])
		g["mark"] = at
		goals.append(g)
	if int(a["trucks"]) > 0:
		var n := int(a["trucks"])
		events.append({"when": {"t": "flag", "f": "a1_go"}, "do": [
			{"do": "spawn", "side": "enemy", "def": "harv", "n": n, "at": ["path:0.8", 0, 0], "spread": 8.0, "tag": "a1_truck", "speed": 0.5},
			{"do": "spawn", "side": "enemy", "def": "inf", "n": 6, "at": ["path:0.78", 0, 0], "spread": 8.0, "tag": "a1_guard"},
			{"do": "reveal", "at": ["path:0.8", 0, 0], "r": 26.0}, _banner("FEINDLICHER NACHSCHUB ENTDECKT")]})
		var t := _goal("trucks", "Zerstöre den feindlichen Nachschubzug (%d Lastwagen)." % n, {"t": "tag_dead", "tag": "a1_truck", "n": n})
		t["mark_tag"] = "a1_truck"
		goals.append(t)
	if int(a["collect"]) > 0:
		goals.append(_goal("collect", "Sammle %d Credits für den Aufbruch." % int(a["collect"]), {"t": "credits", "n": int(a["collect"])}))
	var finish: Array = [{"do": "flag", "f": "a1_done"}, _banner("DER WEG IST FREI", Color(0.6, 0.95, 0.65))]
	if GUARDED.has(m["id"]):
		for h in m["auto"]["heroes"]:
			setup.append({"do": "guard", "tag": h, "on": true})
			finish.append({"do": "guard", "tag": h, "on": false})
	(goals[-1]["done"] as Array).append_array(finish)
	m["setup"] = setup
	m["objectives"] = goals + m["objectives"]
	events.push_front({"when": {"t": "time", "s": 6.0}, "do": [_banner(String(a["title"]))]})
	m["events"] = events + m.get("events", [])

static func _stronger(actions: Array) -> void:
	for x in actions:
		if x.get("do", "") == "spawn" and x.get("side", "me") == "enemy" and x.get("tag", "") == "foe" and not x.get("truce", false):
			x["n"] = int(ceil(float(x.get("n", 1)) * 1.6))
