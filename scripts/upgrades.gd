extends RefCounted
## Kaufbare Upgrades: neun je Fraktion. Ein Gebäude erforscht eines nach dem anderen, die Produktion läuft weiter.
## Das Ergebnis gilt für alle vorhandenen und künftigen Einheiten des Spielers und bleibt, auch wenn das Gebäude fällt.
## Fällt das Gebäude während der Forschung, ist das Geld verloren. Abbruch (Rechtsklick) und Verkauf erstatten es.
##   at       Rolle des Gebäudes              prereq   zusätzlich nötige Gebäude
##   armor    betroffene Panzerungsarten      weapon   betroffene Waffenarten (leer = alle)
##   hp, dmg, shield, speed, range, rof       Faktoren auf Leben, Schaden, Schild, Tempo, Reichweite und Ladezeit (kleiner = schneller)
##   capture  Infanterie darf gegnerische Gebäude einnehmen (scripts/capture.gd)
##   regen    Anteil Leben je Sekunde, nach 6 s ohne Treffer
##   buildings  wirkt statt auf Einheiten auf Gebäude dieser Rollen ("all" = alle): hp, dmg, range

const LIST := {
	"west_up_vest": {"name": "Schutzwesten", "faction": "west", "at": "barracks", "cost": 1000, "time": 30.0, "prereq": [],
		"armor": ["inf"], "weapon": [], "hp": 1.25, "desc": "Infanterie hält 25 % mehr aus."},
	"west_up_armor": {"name": "Verbundpanzer", "faction": "west", "at": "factory", "cost": 1800, "time": 45.0, "prereq": ["tech"],
		"armor": ["heavy"], "weapon": [], "hp": 1.2, "desc": "Schwere Fahrzeuge halten 20 % mehr aus."},
	"west_up_laser": {"name": "Laserkristalle", "faction": "west", "at": "tech", "cost": 1500, "time": 40.0, "prereq": [],
		"armor": [], "weapon": ["laser"], "dmg": 1.25, "desc": "Laserwaffen machen 25 % mehr Schaden."},
	"west_up_shield": {"name": "Kondensatoren", "faction": "west", "at": "tech", "cost": 2000, "time": 50.0, "prereq": [],
		"armor": [], "weapon": [], "shield": 1.4, "desc": "Energieschilde sind 40 % stärker."},
	"west_up_medic": {"name": "Feldsanitäter", "faction": "west", "at": "barracks", "cost": 900, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "regen": 0.015, "desc": "Infanterie heilt sich in Feuerpausen selbst."},
	"west_up_optics": {"name": "Zieloptik", "faction": "west", "at": "factory", "cost": 1500, "time": 40.0, "prereq": ["tech"],
		"armor": [], "weapon": ["shell", "laser"], "range": 1.12, "desc": "Panzerkanonen und Laser schießen 12 % weiter."},
	"west_up_airframe": {"name": "Titanzellen", "faction": "west", "at": "airfield", "cost": 1500, "time": 40.0, "prereq": [],
		"armor": ["air"], "weapon": [], "hp": 1.25, "desc": "Alles, was fliegt, hält 25 % mehr aus, auch Baudrohnen."},
	"west_up_network": {"name": "Feuerleitnetz", "faction": "west", "at": "tech", "cost": 1500, "time": 40.0, "prereq": ["defense"],
		"armor": [], "weapon": [], "buildings": ["defense"], "dmg": 1.25, "range": 1.1, "desc": "Patriot-Batterien machen 25 % mehr Schaden und schießen 10 % weiter."},
	"west_up_capture": {"name": "Enterkommando", "faction": "west", "at": "barracks", "cost": 1000, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "capture": true, "desc": "Infanterie kann gegnerische Gebäude einnehmen (C oder Strg+Rechtsklick)."},
	"red_up_ammo": {"name": "Volksmunition", "faction": "red", "at": "barracks", "cost": 1200, "time": 35.0, "prereq": [],
		"armor": ["inf"], "weapon": [], "dmg": 1.2, "desc": "Infanterie macht 20 % mehr Schaden."},
	"red_up_shell": {"name": "Wolframkern", "faction": "red", "at": "factory", "cost": 1800, "time": 45.0, "prereq": ["tech"],
		"armor": [], "weapon": ["shell"], "dmg": 1.2, "desc": "Kanonen machen 20 % mehr Schaden."},
	"red_up_napalm": {"name": "Napalm", "faction": "red", "at": "tech", "cost": 1200, "time": 35.0, "prereq": [],
		"armor": [], "weapon": ["flame"], "dmg": 1.3, "desc": "Flammenwerfer machen 30 % mehr Schaden."},
	"red_up_armor": {"name": "Reaktivpanzer", "faction": "red", "at": "tech", "cost": 2000, "time": 50.0, "prereq": [],
		"armor": ["heavy"], "weapon": [], "hp": 1.2, "desc": "Schwere Fahrzeuge halten 20 % mehr aus."},
	"red_up_march": {"name": "Eilmarsch", "faction": "red", "at": "barracks", "cost": 900, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "speed": 1.15, "desc": "Infanterie läuft 15 % schneller."},
	"red_up_loader": {"name": "Ladeautomat", "faction": "red", "at": "factory", "cost": 1800, "time": 45.0, "prereq": ["tech"],
		"armor": [], "weapon": ["shell"], "rof": 0.87, "desc": "Kanonen schießen 15 % schneller."},
	"red_up_airframe": {"name": "Panzerwanne", "faction": "red", "at": "airfield", "cost": 1400, "time": 40.0, "prereq": [],
		"armor": ["air"], "weapon": [], "hp": 1.25, "desc": "Alles, was fliegt, hält 25 % mehr aus."},
	"red_up_concrete": {"name": "Stahlbeton", "faction": "red", "at": "tech", "cost": 1600, "time": 45.0, "prereq": [],
		"armor": [], "weapon": [], "buildings": ["all"], "hp": 1.25, "desc": "Alle Gebäude halten 25 % mehr aus, auch künftige."},
	"red_up_capture": {"name": "Politoffiziere", "faction": "red", "at": "barracks", "cost": 1000, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "capture": true, "desc": "Infanterie kann gegnerische Gebäude einnehmen (C oder Strg+Rechtsklick)."},
	"shadow_up_ap": {"name": "Hartkern", "faction": "shadow", "at": "barracks", "cost": 1000, "time": 30.0, "prereq": [],
		"armor": [], "weapon": ["bullet"], "dmg": 1.2, "desc": "Gewehre und MGs machen 20 % mehr Schaden, auch auf Fahrzeugen."},
	"shadow_up_motor": {"name": "Frisierte Motoren", "faction": "shadow", "at": "factory", "cost": 1200, "time": 35.0, "prereq": [],
		"armor": ["light", "heavy"], "weapon": [], "speed": 1.15, "desc": "Landfahrzeuge fahren 15 % schneller, auch Sammler."},
	"shadow_up_rocket": {"name": "Hohlladung", "faction": "shadow", "at": "tech", "cost": 1800, "time": 45.0, "prereq": [],
		"armor": [], "weapon": ["rocket"], "dmg": 1.2, "desc": "Raketen machen 20 % mehr Schaden."},
	"shadow_up_toxin": {"name": "Beta-Gift", "faction": "shadow", "at": "tech", "cost": 1200, "time": 35.0, "prereq": [],
		"armor": [], "weapon": ["toxin"], "dmg": 1.35, "desc": "Giftwaffen machen 35 % mehr Schaden."},
	"shadow_up_vest": {"name": "Beutewesten", "faction": "shadow", "at": "barracks", "cost": 1000, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "hp": 1.2, "desc": "Infanterie hält 20 % mehr aus, auch Arbeiter."},
	"shadow_up_weld": {"name": "Bordschweißer", "faction": "shadow", "at": "factory", "cost": 1000, "time": 30.0, "prereq": [],
		"armor": ["light", "heavy"], "weapon": [], "regen": 0.02, "desc": "Landfahrzeuge und Schiffe reparieren sich mehr als doppelt so schnell."},
	"shadow_up_wing": {"name": "Doppel-Waffenträger", "faction": "shadow", "at": "airfield", "cost": 1000, "time": 30.0, "prereq": [],
		"armor": ["air"], "weapon": [], "dmg": 1.3, "desc": "Flugzeuge machen 30 % mehr Schaden."},
	"shadow_up_guide": {"name": "Lenkdraht", "faction": "shadow", "at": "tech", "cost": 1500, "time": 40.0, "prereq": [],
		"armor": [], "weapon": ["rocket"], "range": 1.12, "desc": "Raketen fliegen 12 % weiter."},
	"shadow_up_capture": {"name": "Unterwanderung", "faction": "shadow", "at": "barracks", "cost": 800, "time": 30.0, "prereq": ["factory"],
		"armor": ["inf"], "weapon": [], "capture": true, "desc": "Infanterie kann gegnerische Gebäude einnehmen (C oder Strg+Rechtsklick)."},
}

## Kennungen, die dieses Gebäude erforschen kann.
static func options(bdef: Dictionary) -> Array:
	var out: Array = []
	for id in LIST:
		if LIST[id]["faction"] == bdef["faction"] and LIST[id]["at"] == bdef["role"]:
			out.append(id)
	return out

## Fehlende Gebäude als Text, leer = alles vorhanden.
static func missing(id: String, pid: int) -> String:
	var have = Game.roles(pid)
	for pre in LIST[id]["prereq"]:
		if not have.has(pre):
			return "Benötigt: %s" % Defs.buildings[LIST[id]["faction"] + "_" + pre]["name"]
	return ""

static func owned(pid: int, id: String) -> bool:
	return pid >= 0 and pid < Game.players.size() and Game.players[pid]["upgrades"].has(id)

static func affects(up: Dictionary, u) -> bool:
	if up.has("buildings"):
		return false
	if not up["armor"].is_empty() and not up["armor"].has(u.def["armor"]):
		return false
	if not up["weapon"].is_empty() and (u.weapon == null or not up["weapon"].has(u.weapon["type"])):
		return false
	if u.weapon == null and (up.has("dmg") or up.has("range") or up.has("rof")):
		return false
	if up.has("shield") and u.max_shield <= 0.0:
		return false
	return not (up.has("speed") and (u.flying or u.naval))

## Ein Upgrade auf eine Einheit anwenden (je Einheit höchstens einmal).
static func apply(u, id: String) -> void:
	var up: Dictionary = LIST[id]
	if u.upgrades.has(id) or not affects(up, u):
		return
	u.upgrades.append(id)
	if up.has("hp"):
		var plus: float = u.max_hp * (float(up["hp"]) - 1.0)
		u.max_hp += plus
		u.hp += plus
	if up.has("shield"):
		var more: float = u.max_shield * (float(up["shield"]) - 1.0)
		u.max_shield += more
		u.shield += more
	_tune_weapon(u, up)
	if up.has("regen"):
		u.regen = maxf(u.regen, float(up["regen"]))
	if up.has("speed"):
		u.speed_mult *= float(up["speed"])

## Waffenwerte ändern; eigene Kopie, denn die Waffendaten in Defs teilen sich alle dieses Typs.
static func _tune_weapon(o, up: Dictionary) -> void:
	for key in ["dmg", "range", "rof"]:
		if up.has(key) and o.weapon != null:
			o.weapon = o.weapon.duplicate()
			o.weapon[key] = float(o.weapon[key]) * float(up[key])

static func affects_building(up: Dictionary, b) -> bool:
	return up.has("buildings") and (up["buildings"].has("all") or up["buildings"].has(b.def["role"]))

static func apply_building(b, id: String) -> void:
	var up: Dictionary = LIST[id]
	if b.upgrades.has(id) or not affects_building(up, b):
		return
	b.upgrades.append(id)
	if up.has("hp"):
		b.hp *= float(up["hp"])
		b.max_hp *= float(up["hp"])
	_tune_weapon(b, up)

## Alle Upgrades des Besitzers auf ein neues Gebäude anwenden.
static func apply_all_building(b) -> void:
	for id in Game.players[b.owner_id]["upgrades"]:
		apply_building(b, id)

## Alle Upgrades des Besitzers auf eine neue Einheit anwenden.
static func apply_all(u) -> void:
	for id in Game.players[u.owner_id]["upgrades"]:
		apply(u, id)

## Forschung fertig: merken und auf alle vorhandenen Einheiten anwenden.
static func grant(pid: int, id: String) -> void:
	if owned(pid, id):
		return
	Game.players[pid]["upgrades"][id] = true
	for u in Game.units:
		if is_instance_valid(u) and u.alive and u.owner_id == pid:
			apply(u, id)
	for b in Game.buildings:
		if is_instance_valid(b) and b.alive and b.owner_id == pid:
			apply_building(b, id)
	Game.notify_player(pid, "%s erforscht: %s" % [LIST[id]["name"], LIST[id]["desc"]], Color(0.7, 1.0, 0.6))
	for x in OS.get_cmdline_user_args():
		if x == "--verbose":
			print("UPGRADE P%d %s bei t=%d" % [pid, id, int(Game.time)])
