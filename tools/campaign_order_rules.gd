extends SceneTree
## Echter Dialog und JSON-Rundlauf mit eigener Datei, ohne user://campaign.json.
var missions
var menu
var path := ""
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _run() -> void:
	missions = load("res://scripts/missions.gd")
	menu = load("res://scripts/campaign_menu.gd")
	path = "res://.godot/order-test-%d.json" % OS.get_process_id()
	_check(missions._save_progress({"done": [], "bonuses": {"c2": ["cavern"]}}, path), "Testdatei konnte nicht angelegt werden.")
	for id in ["c5", "r3", "s3"]:
		_test_order(id)
	var saved: Dictionary = missions._progress(path)
	_check(saved.orders.size() == 3 and saved.bonuses.c2 == ["cavern"], "Die Wahlen und ältere Bonusziele müssen nebeneinander erhalten bleiben.")
	_check(not missions.choose_order("c5", "unknown", path), "Unbekannter Auftrag gespeichert.")
	_check(not missions.choose_order("c6", "hold", path), "Unbeteiligtes Kapitel verändert.")
	_test_veterans()
	_test_chains()
	print("FELDZUGTEST Fehler ", failures)
	quit(1 if failures else 0)

func _test_order(id: String) -> void:
	var plan: Dictionary = missions.Orders.PLANS[id]
	_check(missions.by_id(plan.source).next == id, "Kapitelreihenfolge passt nicht.")
	_check(not missions.choose_order(id, "hold", path), "Wahl vor dem Sieg möglich.")
	missions.mark_done(plan.source, [], path)
	var box := VBoxContainer.new()
	root.add_child(box)
	var next := Button.new()
	menu.add_orders(box, next, id, "", func(target, route): return missions.choose_order(target, route, path))
	box.add_child(next)
	_check(next.disabled, "Start ohne Entscheidung möglich.")
	var mobile: Button = box.find_child("mobile", true, false)
	var hold: Button = box.find_child("hold", true, false)
	mobile.button_pressed = true
	mobile.pressed.emit()
	_check(not next.disabled and missions.order_for(id, path) == "mobile", "Erster Klick wurde nicht gespeichert.")
	var cfg := {}
	var first: Dictionary = missions.by_id(id)
	missions.apply_order(first, cfg, false, {}, path)
	_check(first.order == "mobile" and first.objectives.any(func(o): return o.id == "base_factory"), "Produktionsauftrag fehlt.")
	_check(not first.objectives.any(func(o): return o.id == "base_fort"), "Beide Routen gleichzeitig aktiv.")
	_test_following(first.next, "mobile")
	missions.mark_done(plan.source, [], path)
	hold.button_pressed = true
	hold.pressed.emit()
	_check(not mobile.button_pressed and missions.order_for(id, path) == "hold", "Wahl nach Wiederholung gescheitert.")
	var replay: Dictionary = missions.by_id(id)
	missions.apply_order(replay, {}, false, {}, path)
	_check(replay.order == "hold" and replay.objectives.any(func(o): return o.id == "base_fort"), "Verteidigung fehlt.")
	_check(not replay.objectives.any(func(o): return o.id == "base_factory"), "Fabrik auf der Verteidigungsroute vorgeschrieben.")
	_test_following(replay.next, "hold")
	var loaded: Dictionary = missions.by_id(id)
	missions.apply_order(loaded, JSON.parse_string(JSON.stringify(cfg)), true, {}, path)
	_check(loaded.order == "mobile" and loaded.objectives == first.objectives, "Neuwahl hat den Spielstand geändert.")
	var legacy: Dictionary = missions.by_id(id)
	missions.apply_order(legacy, {}, true, {}, path)
	_check(not legacy.has("order") and legacy.objectives == missions.by_id(id).objectives, "Alter Spielstand verändert.")
	box.free()

func _test_following(id: String, route: String) -> void:
	while id != "":
		var m: Dictionary = missions.by_id(id)
		var cfg := {}
		missions.apply_order(m, cfg, false, {}, path)
		_check(m.get("legacy_route") == route, "Wahl nicht übernommen in " + id)
		if m.next == "":
			var previous: Dictionary = missions.by_id(id)
			missions.apply_order(previous, {"campaign_order": route}, true, {}, path)
			var metro: Dictionary = previous.objectives.filter(func(o): return o.id == "final_station").front()
			_check(not previous.has("metro_scene") and metro.c.t == "tag_dead" and metro.waves.size() == 4, "Laufendes Finale darf seine vier Wellen nicht verlieren.")
			_check(m.has("metro_scene") and m.intro.any(func(step): return step.get("cam", {}).get("at") == m.metro_scene), "Kameraschnitt zur Ostmetro fehlt.")
			_check(m.objectives.any(func(o): return o.id == "final_line") == (route == "hold"), "Stellung im Finale falsch.")
			_check(m.objectives.any(func(o): return o.id == "a1_camp_final1") == (route == "mobile"), "Oststraße im Finale falsch.")
			_check(m.objectives.any(func(o): return o.id == "final_dome"), "Rückkehr zur Kuppel fehlt.")
		else:
			var point: Array = missions.Orders.SUPPORT[id]
			var goal: Dictionary = m.objectives.filter(func(o): return o.id == point[0]).front()
			_check(goal.done.back().n == (2 if route == "mobile" else 4), "Falsche Reserve in " + id)
		var loaded: Dictionary = missions.by_id(id)
		missions.apply_order(loaded, cfg, true, {}, path)
		_check(loaded.objectives == m.objectives and loaded.events == m.events, "Ziele oder Ereignisse beim Laden verändert in " + id)
		var legacy: Dictionary = missions.by_id(id)
		missions.apply_order(legacy, {}, true, {}, path)
		_check(not legacy.has("legacy_route"), "Alter Spielstand hat neue Pflichten in " + id)
		id = m.next

func _test_veterans() -> void:
	var soldier := {"id": "west_inf", "rank": 2, "xp": 1200.0}
	var invalid := [{"id": "red_inf", "rank": 1, "xp": 500}, {"id": "west_jet", "rank": 2, "xp": 7000},
		{"id": "west_inf", "rank": 3, "xp": 0}, {"id": "west_harv", "rank": 1, "xp": 800}, null]
	missions.mark_done("c1", [], path, [soldier] + invalid)
	var cfg := {}
	var flight: Dictionary = missions.by_id("c2")
	missions.apply_order(flight, cfg, false, {}, path)
	_check(cfg.veterans == [soldier], "Fremde, unpassende oder beschädigte Einträge übernommen.")
	var home: Dictionary = flight.objectives.filter(func(o): return o.id == "home").front()
	_check(home.done.back().do == "veterans", "Die Reserve muss auf die Landung warten.")
	missions.mark_done("c1", [], path, [])
	var repeat: Dictionary = missions.by_id("c2")
	missions.apply_order(repeat, cfg, true, {}, path)
	_check(cfg.veterans == [soldier] and flight.objectives == repeat.objectives, "Gespeicherte Reserve überschrieben.")
	var fresh := {}
	missions.apply_order(missions.by_id("c2"), fresh, false, {}, path)
	_check(fresh.veterans.is_empty(), "Einheiten eines früheren Sieges sind wieder erschienen.")

func _test_chains() -> void:
	# Alle 18 Übergänge mit je einer regulären Einheit. Das Profil bleibt vom echten Spiel getrennt.
	_check(missions._save_progress({}, path), "Testprofil nicht verfügbar.")
	for start in ["c1", "r1", "s1"]:
		var id: String = start
		var soldier := {"id": missions.by_id(start).faction + "_inf", "rank": 1, "xp": 250.0}
		for chapter in range(1, 8):
			var m: Dictionary = missions.by_id(id)
			var cfg := {}
			missions.apply_order(m, cfg, false, {}, path)
			_check(cfg.veterans == ([] if chapter == 1 else [soldier]), "Falsche Veteranenliste in " + id)
			_check(m.faction + "_inf" == soldier.id, "Fraktionswechsel in " + id)
			missions.mark_done(id, [], path, [soldier])
			id = m.next
		_check(id == "", "Der Feldzug endet nicht nach dem siebten Kapitel.")
