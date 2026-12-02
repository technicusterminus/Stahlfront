extends SceneTree
## Zwei Instanzen mit --host und --join=127.0.0.1 (oder --lobby=host/--lobby=join:127.0.0.1).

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
	var deadline := Time.get_ticks_msec() + 90000
	while game.hud == null or game.hud.match_chat == null or game.time < 2.0:
		if not _check(Time.get_ticks_msec() < deadline, "Kein LAN-Gefecht gestartet."):
			return
		await process_frame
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
		if not _check(Time.get_ticks_msec() < deadline, "Eine der beiden Nachrichten fehlt."):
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
	await create_timer(2.0, true, false, true).timeout
	quit()
