extends SceneTree
## Prüft Partiebericht, Rückmeldung und Versandpaket. Isoliertes APPDATA (Ordnername stahlfront-spielertest) setzen.
## Freies Gefecht: -- --autostart --map=41 --noevents --spielertest   Mission: -- --mission=c1 --missionauto --spielertest
## Mit --bild=<Ordner> statt --headless (über tools/godot_still.ps1) entstehen Aufnahmen von Tafel und Hauptmenü.

var Playtest   # erst zur Laufzeit laden: die Autoloads gibt es beim Übersetzen dieses Skripts noch nicht
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FEHLER ", what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func picture(folder: String, name_of_file: String) -> void:
	if folder == "":
		return
	await frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/" + name_of_file)

func _run() -> void:
	if not OS.get_user_data_dir().contains("stahlfront-spielertest"):
		push_error("Ein isoliertes APPDATA setzen.")
		quit(2)
		return
	var folder := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bild="):
			folder = a.trim_prefix("--bild=")
	Playtest = load("res://scripts/playtest.gd")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await frames(60)
	var game = root.get_node("Game")
	var node = current_scene.get_node_or_null("Spielertest")
	check(node != null, "Aufzeichnung läuft")
	if node == null:
		quit(1)
		return
	var first: Dictionary = Playtest.read(node.path)
	check(first.get("ausgang") == "nicht beendet", "Bericht steht schon zu Beginn auf der Platte")
	check(String(first.rechner.prozessor) != "" and String(first.fassung) != "", "Rechner und Spielfassung stehen im Bericht")
	node._warmup = 0.0
	node._left = 0.5
	await frames(400)
	var samples: Array = Playtest.read(node.path).get("bildrate", [])
	check(not samples.is_empty() and samples[0].fps > 0.0 and samples[0].einheiten > 0, "Bildrate aufgezeichnet %s" % [samples])
	if game.mission != null:
		game.mission._finish(false, "Test")
	else:
		game.game_over = true
		game.match_ended.emit(false)
	await frames(90)
	var done: Dictionary = Playtest.read(node.path)
	check(done.ausgang == "Niederlage", "Ausgang gespeichert: " + Playtest.describe(done))
	if game.mission == null:
		check(not done.verlauf.is_empty(), "Gefechtsverlauf gespeichert")
	await picture(folder, "spielertest_ende.png")
	Playtest.open(game.hud)
	await frames(3)
	var layer = game.hud.get_node("Spielertest")
	var pick: OptionButton = layer.find_child("staerke", true, false)
	pick.select(3)
	pick.item_selected.emit(3)
	var note: TextEdit = layer.find_child("Notiz", true, false)
	note.text = "Grüße aus dem Test"
	note.text_changed.emit()
	var answers: Dictionary = Playtest.read(node.path).rueckmeldung
	check(answers.get("staerke") == "passend" and answers.get("notiz") == "Grüße aus dem Test", "Antworten sofort gespeichert")
	await picture(folder, "spielertest_tafel.png")
	layer.free()
	Playtest.open(game.hud)
	await frames(3)
	layer = game.hud.get_node("Spielertest")
	check(layer.find_child("staerke", true, false).selected == 3 and layer.find_child("Notiz", true, false).text != "", "Antworten beim erneuten Öffnen vorhanden")
	layer.free()
	DirAccess.make_dir_recursive_absolute("user://logs")
	var log_file := FileAccess.open("user://logs/probe.log", FileAccess.WRITE)
	log_file.store_string("Pfad %s" % OS.get_environment("USERPROFILE"))
	log_file.close()
	var zip: String = Playtest.pack(OS.get_user_data_dir())
	var reader := ZIPReader.new()
	check(zip != "" and reader.open(zip) == OK, "Paket erstellt")
	var names := reader.get_files()
	check(Array(names).any(func(n): return n.begins_with("spielertest/")) and Array(names).has("logs/probe.log"), "Paketinhalt %s" % [names])
	check(not reader.read_file("logs/probe.log").get_string_from_utf8().contains(OS.get_environment("USERPROFILE")), "Benutzerordner aus Protokoll entfernt")
	reader.close()
	# Abbruch: neue Partie beginnen und die Szene verlassen
	var second = Playtest.new()
	current_scene.add_child(second)
	second.begin({}, false)
	var second_path: String = second.path
	reload_current_scene()
	await scene_changed
	check(Playtest.read(second_path).ausgang == "abgebrochen", "Abbruch gespeichert")
	if folder != "":
		game.hud.show_menu()
		await picture(folder, "spielertest_menue.png")
	print("SPIELERTEST Fehler ", fails)
	quit(1 if fails > 0 else 0)
