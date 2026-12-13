extends SceneTree
## Grenzfälle mit isolierten Missionsbedingungen. Vollständige Partien in campaign_core_test.gd.
## godot --headless --script res://tools/campaign_core_rules.gd

class Figure extends RefCounted:
	var position := Vector3.ZERO
	var alive := true
	var flying := false
	var naval := false
	var owner_id := 0
	var def := {"role": "combat"}

class Plain extends RefCounted:
	func ground_y(_x: float, _z: float) -> float:
		return 0.0

var runner
var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _goal(id: String, objective: String) -> Dictionary:
	var mission: Dictionary = runner.Missions.by_id(id)
	return mission.objectives.filter(func(o): return o.id == objective).front()

func _add(tag: String, at: Vector3) -> Figure:
	var unit := Figure.new()
	unit.position = at
	game.units.append(unit)
	runner.tags[tag] = runner.tags.get(tag, []) + [unit]
	runner.tag_total[tag] = runner.tags[tag].size()
	return unit

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _run() -> void:
	seed(41)
	var expected := randi()
	seed(41)
	var weather = load("res://scripts/weather.gd").new()
	weather._make_hits()
	_check(randi() == expected, "Die Regentropfen verändern den Missionsseed.")
	weather.free()
	game = root.get_node("Game")
	game.players = [{"start": Vector3.ZERO}, {"start": Vector3.ZERO}]
	game.terrain = Plain.new()
	runner = load("res://scripts/mission_runner.gd").new()
	var cross := _goal("c4", "cross")
	var unit := _add("wing", runner._pos(cross.mark))
	unit.flying = true
	_check(not runner._cond(cross.c), "Ein Überflug darf das Ufer nicht besetzen.")
	unit.flying = false
	_check(runner._cond(cross.c), "Bodentruppen müssen das Ufer besetzen können.")
	var counter := _goal("c4", "counter")
	_check(not runner._cond(counter.c), "In der Wellenpause darf kein Sieg ausgelöst werden.")
	runner.flags.second_wave = 0.0
	_check(runner._cond(counter.c), "Zweite Welle vollständig abgewehrt.")

	var home := _goal("c5", "home")
	var falke := _add("falke", runner._pos(home.mark))
	_check(not runner._cond(home.c), "Falke ist ohne Pip am Lazarett.")
	_add("pip", runner._pos(home.mark))
	_check(runner._cond(home.c), "Beide Zeugen am Lazarett.")
	runner.flags.act2 = 0.0
	falke.alive = false
	_check(runner.Missions.by_id("c5").lose.any(func(l): return runner._cond(l.c)), "Falke muss auch nach der Ankunft überleben.")

	var carry := _goal("r3", "carry")
	var tunnel: Vector3 = runner._pos(_goal("r3", "dig").mark)
	var village: Vector3 = runner._pos(carry.mark)
	_add("mischa", tunnel)
	_add("funke", tunnel)
	for i in 12:
		_add("rescued", tunnel)
	_check(not runner._cond(carry.c), "Die Rettung darf nicht schon am Tunnel enden.")
	var group: Array = runner._objective_party(carry.c)
	_check(group.size() == 14, "Die Gruppe muss Funke, Mischa und alle zwölf Geretteten umfassen.")
	for person in group:
		person.position = village
	var losses: Array = runner.Missions.by_id("r3").lose
	for i in 6:
		var wagon := _add("convoy", tunnel)
		wagon.alive = i >= 3
	_check(losses.any(func(l): return runner._cond(l.c)), "Nach Verlust des dritten Lkw ist die Passhöhe unerreichbar.")
	runner.flags.arrived = 0.0
	_check(not losses.any(func(l): return runner._cond(l.c)), "Ein abgeschlossener Transport bleibt gewertet.")
	for i in 3:
		runner.tags.rescued[i].alive = false
	_check(runner._cond(carry.c) and not losses.any(func(l): return runner._cond(l.c)), "Neun Gerettete müssen genügen.")
	runner.tags.rescued[3].alive = false
	_check(not runner._cond(carry.c) and losses.any(func(l): return runner._cond(l.c)), "Mit acht Geretteten ist der Auftrag verloren.")
	_test_deliveries()
	_test_posts()
	_test_finale()
	_test_metro()
	runner.done.clear()
	var backup := _goal("c7", "backup")
	_check(runner._unlocked(backup), "Vor dem Abschalten ist Notstrom möglich.")
	runner.done["cut"] = true
	_check(not runner._unlocked(backup), "Nach dem Abschalten darf die Metro keine Hilfe mehr schicken.")
	runner.free()
	print("KAMPAGNENREGELN Fehler ", failures)
	quit(1 if failures else 0)

func _reset_figures() -> void:
	game.units.clear()
	runner.done.clear()
	runner.tags.clear()
	runner.tag_total.clear()
	runner.flags.clear()

func _test_deliveries() -> void:
	_reset_figures()
	var readout := _goal("c3", "readout")
	var extract := _goal("c3", "extract")
	runner.done["pass"] = true
	_check(not runner._unlocked(readout), "Die Drohne ist noch unterwegs.")
	runner.done["drone"] = true
	_check(runner._unlocked(readout) and runner._unlocked(_goal("c3", "clinic")), "Beide Lieferungen müssen gleichzeitig offen sein.")
	var mast: Vector3 = runner._pos(readout.mark)
	var base: Vector3 = runner._pos(extract.mark)
	var first := _add("convoy", mast)
	var second := _add("convoy", mast)
	_add("convoy", base)
	_add("convoy", mast).alive = false
	runner._do(readout.done[0])
	_check(runner._alive("records") == [first, second], "Nur lebende Wagen am Mast übernehmen die Aufzeichnungen.")
	runner.done["readout"] = true
	runner.done["roadblock"] = true
	_check(not runner._unlocked(extract), "Die Medizin fehlt noch im Dorf.")
	runner.done["clinic"] = true
	first.position = base
	_check(runner._unlocked(extract) and not runner._cond(extract.c), "Ein leerer Wagen darf die Rückfahrt nicht vervollständigen.")
	second.position = base
	_check(runner._cond(extract.c), "Zwei beladene Lkw müssen genügen.")
	runner.flags.loaded = 0.0
	second.alive = false
	_check(runner.Missions.by_id("c3").lose.any(func(l): return runner._cond(l.c)), "Ein verbliebener Datenträger reicht nicht.")

func _test_posts() -> void:
	_reset_figures()
	runner._road = [Vector3(-200, 0, 0), Vector3(200, 0, 0)]
	var bearing := _goal("c4", "bearing")
	var posts: Array = runner._stations(bearing.c)
	var losses: Array = runner.Missions.by_id("c4").lose
	var west: Vector3 = runner._pos(posts[0].at)
	var east: Vector3 = runner._pos(posts[1].at)
	runner.done["counter"] = true
	_add("team", west)
	_add("team", west)
	_add("team", east)
	var fourth := _add("team", west)
	_check(not runner._cond(bearing.c.presence) and runner._objective_destination(bearing) == east, "Drei am Westufer ersetzen keinen zweiten Posten im Osten.")
	fourth.position = east
	_check(runner._cond(bearing.c.presence), "Beide Peilpunkte sind besetzt.")
	fourth.flying = true
	_check(not runner._cond(bearing.c.presence) and losses.any(func(l): return runner._cond(l.c)), "Mit nur drei Bodeneinheiten ist die Peilung unmöglich.")
	var lena := _add("lena", west)
	lena.owner_id = 1
	_check(not losses.any(func(l): return runner._cond(l.c)), "Lenas Helfer können noch eintreffen.")
	lena.alive = false
	runner.done["bearing"] = true
	_check(not losses.any(func(l): return runner._cond(l.c)), "Nach der Peilung sind vier Bodeneinheiten nicht mehr Pflicht.")

func _test_finale() -> void:
	_reset_figures()
	var mission: Dictionary = runner.Missions.by_id("c7")
	runner.Missions.apply_order(mission, {}, false, {"missionauto": true, "route": "mobile"})
	var relay: Dictionary = mission.objectives.filter(func(o): return o.id == "final_relay").front()
	var loss: Dictionary = mission.lose.back().c
	var at: Vector3 = runner._pos(relay.mark)
	_add("transport", at)
	var second := _add("transport", at)
	var third := _add("transport", at + Vector3(80, 0, 0))
	_check(runner._cond(relay.c.presence) and runner._objective_party(relay.c).size() == 3, "Zwei Wagen reichen, alle drei bleiben auswählbar.")
	_check(runner._objective_progress(relay).contains("2 von 3"), "Wagenzahl an der Zufahrt fehlt.")
	third.alive = false
	_check(not runner._cond(loss), "Ein verlorener Wagen ist zulässig.")
	second.position += Vector3(80, 0, 0)
	_check(not runner._cond(relay.c.presence), "Ein einzelner Wagen hält die Station nicht.")
	second.alive = false
	_check(runner._cond(loss), "Verlust von zwei Wagen muss den Transport beenden.")
	runner.flags.delivered = game.time
	_check(not runner._cond(loss), "Abgeschlossene Evakuierung muss gewertet bleiben.")

func _metro(id: String) -> Dictionary:
	_reset_figures()
	var m: Dictionary = runner.Missions.by_id(id)
	runner.Missions.apply_order(m, {}, false, {"missionauto": true})
	runner._objs = m.objectives
	return m.objectives.filter(func(o): return o.id == "final_station").front()

func _test_metro() -> void:
	var east := Vector3(100, 0, 20)
	game.sites["metro_ost"] = east
	var west := _metro("c7")
	runner.m = runner.Missions.by_id("c7")
	var rally: Dictionary = runner._objs.filter(func(o): return o.id == "final_return").front()
	for skip in west.c.ids:
		runner.done.clear()
		var count := 0
		for id in west.c.ids:
			if id != skip:
				runner.done[id] = true
				count += 1
				_check(runner._cond(west.c) == (count == 2), "Jedes Paar verschiedener Höfe muss genügen.")
		var summary: String = load("res://scripts/campaign_chronicle.gd").conclusion(runner)
		for stop in runner._objs.filter(func(o): return o.has("pickup")):
			_check(summary.contains(stop.pickup) == (stop.id != skip), "Die Chronik nennt einen falschen Hof.")
		_check(runner._completed_bonuses().is_empty(), "Die Abholung ist kein zusätzliches Bonusziel.")
	_add("transport", east)
	_add("transport", east)
	var third := _add("transport", Vector3.ZERO)
	_check(not runner._cond(rally.c), "Ein zurückgebliebener Wagen darf nicht zählen.")
	third.alive = false
	_check(runner._cond(rally.c), "Zwei überlebende Wagen müssen ausreichen.")

	var red := _metro("r7")
	var posts: Array = runner._stations(red.c)
	_check(posts.size() == 3, "Beide Pumpen und Metro müssen markiert sein.")
	for post in posts.slice(0, 2):
		for i in 3:
			_add("crew", runner._pos(post.at))
	var truck := _add("transport", east)
	truck.def = {"role": "harvester"}
	_check(not runner._cond(red.c.presence), "Ein Wagen erzeugt keinen Druck.")
	_add("transport", east).def = {"role": "harvester"}
	runner._update_station(red.c)
	_check(runner.flags.has("pressure") and not runner._cond(red.c), "Druckaufbau fehlt oder ist sofort fertig.")
	runner.flags.pressure_sample -= 20.0
	runner._update_station(red.c)
	var worker = runner.tags.crew[0]
	worker.position = runner._pos(posts[1].at)
	runner._update_station(red.c)
	_check(not runner.flags.has("pressure_sample") and runner._objective_destination(red) == runner._pos(posts[0].at), "Vier im Süden ersetzen keinen dritten Mann im Norden.")
	_check(runner.flags.pressure == 20.0 and runner._objective_progress(red).contains("0:25"), "Druckverlust bei pausierter Pumpe.")
	worker.position = runner._pos(posts[0].at)
	runner._update_station(red.c)
	_check(runner.flags.pressure == 20.0, "Stillstand darf nicht zum Druckaufbau zählen.")
	runner.flags.pressure_sample -= 25.0
	runner._update_station(red.c)
	_check(runner._cond(red.c), "Druckaufbau nach zweiter Schicht nicht abgeschlossen.")

	var shadow := _metro("s7")
	var at: Vector3 = runner._pos(shadow.mark)
	_add("crew", at).flying = true
	_check(not runner._cond(shadow.c.presence), "Ein Überflug darf kein Gespräch beginnen.")
	for i in 3:
		_add("crew", at)
		runner._update_station(shadow.c)
		_check(runner.flags.has(shadow.c.key), "Gespräch mit %d Personen muss möglich sein." % (i + 1))
	var fourth := _add("crew", at)
	runner._update_station(shadow.c)
	_check(not runner.flags.has(shadow.c.key) and runner._objective_progress(shadow).contains("Ziehe 1 ab"), "Die vierte Person muss das Gespräch unterbrechen.")
	fourth.position = Vector3.ZERO
	runner._update_station(shadow.c)
	runner.flags[shadow.c.key] -= 18.0
	_check(runner._cond(shadow.c), "Ein erneutes Gespräch muss zum Ziel führen.")
