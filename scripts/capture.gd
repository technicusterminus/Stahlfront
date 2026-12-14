extends RefCounted
## Gegnerische Gebäude einnehmen: Infanterie stellt sich an die Wand, nach 20 s (mit drei Mann 10 s) wechselt der Besitzer.
## Voraussetzung ist das Upgrade der Kaserne ("capture" in upgrades.gd). Das eingenommene Gebäude bleibt, was es war:
## Ein Panzerwerk baut dem neuen Besitzer rote Panzer. Nur im freien Gefecht und im Mehrspieler, die Feldzugsaufträge
## verlangen zerstörte Gebäude und würden sonst hängen bleiben.

const Upgrades = preload("res://scripts/upgrades.gd")
const TIME := 20.0
const REACH := 2.6

static func upgrade_of(faction: String) -> String:
	for id in Upgrades.LIST:
		if Upgrades.LIST[id].has("capture") and Upgrades.LIST[id]["faction"] == faction:
			return id
	return ""

## Kann diese Einheit grundsätzlich Gebäude einnehmen (ohne Blick auf das Upgrade)?
static func is_trooper(u) -> bool:
	return u.is_unit and u.alive and not u.is_vehicle and u.weapon != null and u.def["role"] == "combat"

static func knows(pid: int) -> bool:
	return pid >= 0 and pid < Game.players.size() and Upgrades.owned(pid, upgrade_of(Game.faction_of(pid)))

## Warum geht es nicht? Leer = es geht.
static func why_not(b, pid: int) -> String:
	if b == null or not is_instance_valid(b) or not b.alive or b.is_depot or not b.is_building:
		return "Nur gegnerische Gebäude lassen sich einnehmen."
	if not Game.enemies(pid, b.owner_id) or Game.players[b.owner_id].get("neutral", false):
		return "Nur gegnerische Gebäude lassen sich einnehmen."
	if Game.mission != null:
		return "Im Feldzug lassen sich Gebäude nicht einnehmen."
	if not knows(pid):
		return "Erst in der Kaserne erforschen: %s." % Upgrades.LIST[upgrade_of(Game.faction_of(pid))]["name"]
	if not b.complete:
		return "Baustellen lassen sich nicht einnehmen."
	return ""
