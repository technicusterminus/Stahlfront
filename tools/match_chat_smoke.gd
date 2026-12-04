extends SceneTree
## Zwei Instanzen mit --host und --join=127.0.0.1 (oder --lobby=host/--lobby=join:127.0.0.1).
## Für acht verbundene Plätze: --eight-humans --netlog mit --lobby=host8 und siebenmal --lobby=join:127.0.0.1.

func _initialize() -> void:
	_run.call_deferred()

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func _check(ok: bool, why: String) -> bool:
	if not ok:
		push_error(why)
		quit(1)
	return ok

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = root.get_node("Game")
	var eight_humans: bool = current_scene.args.has("eight-humans")
	var deadline := Time.get_ticks_msec() + (240000 if eight_humans else 90000)
	var eight: bool = current_scene.args.has("eight-seats")
	if eight and current_scene.args.get("lobby", "") == "host":
		var lobby = game.hud.get_node_or_null("Lobby")
		while lobby == null:
			if not _check(Time.get_ticks_msec() < deadline, "LAN-Lobby wurde nicht geöffnet."):
				return
			await process_frame
			lobby = game.hud.get_node_or_null("Lobby")
		for i in 6:
			lobby._add_bot()
	while game.hud == null or game.hud.match_chat == null or game.time < 2.0:
		if not _check(Time.get_ticks_msec() < deadline, "Kein LAN-Gefecht gestartet."):
			return
		await process_frame
	var parties: Array = game.players.filter(func(p): return not p.get("neutral", false))
	if eight or eight_humans:
		if not _check(parties.size() == 8 and current_scene.map_spec.get("seats") == 8, "Das LAN-Gefecht braucht acht Parteien."):
			return
		if eight_humans and not _check(parties.all(func(p): return not p.ai) and game.lockstep.peers.size() == 7, "Alle acht Plätze müssen über das LAN besetzt sein."):
			return
	var builders_before := {}
	if eight_humans:
		for player in parties:
			builders_before[player.id] = _builders(game, player.id)
		var hq = game.buildings.filter(func(b): return b.owner_id == game.human and b.def.role == "hq")[0]
		var builder: String = root.get_node("Defs").dozer_of(game.players[game.human].faction)
		game.issue(["train", game.nid(hq), builder])
	var chat = game.hud.match_chat
	_key(KEY_ENTER)
	if not _check(chat.editor.has_focus(), "Enter öffnet die Eingabe nicht."):
		return
	chat.editor.text = "Verwerfen"
	_key(KEY_ESCAPE)
	if not _check(not chat.editor.visible and not game.hud.pause_panel.visible, "Esc muss nur den Chat schließen."):
		return
	_key(KEY_ENTER)
	chat.editor.text = "Grüße von Platz %d [b]" % game.human
	_key(KEY_ENTER)
	var participants: Array = game.lockstep.peers.keys()
	participants.append(game.human)
	while chat.messages.size() < participants.size():
		if not _check(Time.get_ticks_msec() < deadline, "Im Chat fehlen Nachrichten."):
			return
		await process_frame
	for slot in participants:
		var who: String = game.lockstep.chat_name(slot)
		if not _check(chat.messages.has("%s: Grüße von Platz %d [b]" % [who, slot]), "Falscher Absender oder Inhalt: %s" % str(chat.messages)):
			return
	_key(KEY_ENTER)
	if not _check(chat.history.visible and chat.history.text.contains("[b]"), "Der Verlauf muss beim erneuten Öffnen lesbar sein."):
		return
	_key(KEY_ESCAPE)
	print("LAN-CHAT OK Platz %d, %d Nachrichten im Verlauf." % [game.human, chat.messages.size()])
	if eight_humans:
		while game.lockstep.tick <= 1200:
			if not _check(Time.get_ticks_msec() < deadline, "Das volle LAN-Gefecht erreichte Takt 1200 nicht."):
				return
			await process_frame
		for player in parties:
			if not _check(_builders(game, player.id) == builders_before[player.id] + 1, "Der Ausbildungsbefehl von Platz %d fehlt." % player.id):
				return
		print("LAN-BEFEHLE OK Platz %d, 8 Bautrupps ausgebildet." % game.human)
	await create_timer(2.0, true, false, true).timeout
	quit()

func _builders(game, pid: int) -> int:
	return game.units.filter(func(u): return u.alive and u.owner_id == pid and u.def.role == "dozer").size()
