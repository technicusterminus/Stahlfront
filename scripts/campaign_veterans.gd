extends RefCounted
## Eine Staffel pro Kapitelübergang. Gespeichert werden nur Typ und Erfahrung,
## keine Befehle, temporären Verstärkungen oder Referenzen in die alte Karte.
const LIMIT := 6

static func _regular(d: Dictionary, faction: String) -> bool:
	return d.get("faction") == faction and d.role == "combat" and not d.hero and not d.flying and not d.naval and d.weapon != null

static func survivors(r) -> Array:
	var roster := []
	var faction: String = r.m.faction
	var cast := []
	for tag in r.m.get("auto", {}).get("heroes", []):
		cast.append_array(r._alive(tag))
	for u in r._mine(func(unit): return unit.rank > 0):
		if u.weapon == null or not u.character_id.is_empty() or u.has_meta("truce") or cast.has(u):
			continue
		var original: Dictionary = Defs.units.get(u.def.id, {})
		if not _regular(original, faction) or u.def.name != original.name:
			continue
		roster.append({"id": u.def.id, "rank": u.rank, "xp": u.xp})
	roster.sort_custom(func(a, b): return a.rank > b.rank if a.rank != b.rank else a.xp > b.xp)
	return roster.slice(0, LIMIT)

static func roster_for(m: Dictionary, progress: Dictionary) -> Array:
	var saved = progress.get("veterans")
	var roster := []
	if not saved is Dictionary or not saved.get(m.id) is Array:
		return roster
	for item in saved[m.id]:
		if not item is Dictionary or not item.get("id") is String:
			continue
		var d: Dictionary = Defs.units.get(item.id, {})
		if not _regular(d, m.faction):
			continue
		if typeof(item.get("xp")) not in [TYPE_INT, TYPE_FLOAT] or typeof(item.get("rank")) not in [TYPE_INT, TYPE_FLOAT]:
			continue
		var rank := int(item.rank)
		var xp := float(item.xp)
		if rank < 1 or rank > 3 or not is_finite(xp) or xp < maxf(d.cost, 100) * [0, 1, 3, 6][rank]:
			continue
		roster.append({"id": item.id, "rank": rank, "xp": xp})
		if roster.size() == LIMIT:
			break
	return roster

static func deploy(r) -> void:
	var roster: Array = r.main.match_config.get("veterans", [])
	if roster.is_empty() or r.tag_total.has("veterans"):
		return
	var start := ["me", -9, 24]
	for action in r.m.setup:
		if action.get("side") == "me" and action.get("tag") in ["army", "escort"]:
			start = action.at
			break
	for entry in roster:
		r._spawn_units({"side": "me", "def": entry.id, "at": start, "tag": "veterans", "spread": 9.0})
		var unit = r.tags.veterans.back()
		unit.rank = int(entry.rank)
		unit.xp = float(entry.xp)
		unit.max_hp *= pow(1.1, unit.rank)
		unit.hp = unit.max_hp
	print("VETERANEN ", r.m.id, " übernommen ", roster.size())
