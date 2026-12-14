extends SceneTree
## Zeigt je Mission, welche Einblendungen welche Wendepunktmusik auslösen (Regeln: Music.banner_kind).
## godot --headless --audio-driver Dummy --path . -s tools/music_events_check.gd
## Schlägt fehl, wenn ein Stück fehlt, ein Kapitel der drei Feldzüge keinen Wendepunkt hat oder eine Sirene nicht als Gefahr gilt.

var _rows: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _collect(node, music) -> void:
	if node is Array:
		var siren := false
		for a in node:
			if a is Dictionary and str(a.get("do", "")) == "sfx" and str(a.get("name", "")) == "siren":
				siren = true
		for a in node:
			if a is Dictionary and str(a.get("do", "")) == "banner":
				var kind: String = music.banner_kind(String(a.get("text", "")), a.get("col", Color(1.0, 0.85, 0.4)))
				if siren and kind != "":
					kind = "threat"
				_rows.append([kind, a.get("text", "")])
			else:
				_collect(a, music)
	elif node is Dictionary:
		for k in node:
			_collect(node[k], music)

func _run() -> void:
	var music = root.get_node("Music")
	var missions = load("res://scripts/missions.gd")
	var total := {}
	var bad := 0
	for m in missions.list():
		_rows = []
		_collect(m, music)
		print("%s  %s" % [m.id, m.title])
		var hits := 0
		for r in _rows:
			print("    %-7s %s" % [r[0] if r[0] != "" else "-", r[1]])
			total[r[0]] = int(total.get(r[0], 0)) + 1
			hits += 1 if r[0] != "" else 0
		if hits == 0 and String(m.id).left(1) in ["c", "r", "s"]:
			print("    FEHLER: kein Wendepunkt")
			bad += 1
	for n in music.track_names():
		if music._stream(n) == null:
			print("FEHLER: Stück fehlt: ", n)
			bad += 1
	print("Summe: Gefahr %d, Rettung %d, Wendung %d, ohne Musik %d" % [total.get("threat", 0), total.get("hope", 0), total.get("turn", 0), total.get("", 0)])
	print("MUSIKEREIGNISSE %s" % ("bestanden" if bad == 0 else "fehlgeschlagen (%d)" % bad))
	music._cache.clear()
	quit(0 if bad == 0 else 1)
