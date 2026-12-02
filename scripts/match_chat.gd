extends PanelContainer
## Nachrichtenfenster für die menschlichen Teilnehmer eines LAN-Gefechts.

const HISTORY_LIMIT := 40
var toggle := Button.new()
var history := RichTextLabel.new()
var editor := LineEdit.new()
var messages: Array[String] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 12
	offset_right = 356
	offset_top = -246
	offset_bottom = -246
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	add_child(box)
	toggle.text = "Chat (Enter)"
	toggle.tooltip_text = "Nachrichten an alle Mitspieler"
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.pressed.connect(func(): _edit(not editor.visible))
	box.add_child(toggle)
	history.custom_minimum_size.y = 108
	history.scroll_following = true
	history.bbcode_enabled = false
	box.add_child(history)
	editor.max_length = Game.lockstep.CHAT_LIMIT
	editor.placeholder_text = "Enter sendet · Esc verwirft"
	editor.text_submitted.connect(_submit)
	box.add_child(editor)
	_edit(false)
	Game.lockstep.chat.connect(_receive)
	Game.lockstep.peer_lost.connect(func(_reason):
		if not Game.lockstep.online or multiplayer.get_peers().is_empty():
			hide())

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if editor.visible and event.keycode == KEY_ESCAPE:
		_edit(false)
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and (not editor.visible or not editor.has_focus()):
		if Game.hud.pause_panel.visible or Game.hud.help_panel.visible or Game.game_over:
			return
		_edit(true)
	else:
		return
	get_viewport().set_input_as_handled()

func _edit(open: bool) -> void:
	editor.visible = open
	history.visible = open
	if open:
		toggle.text = "Gefechtchat schließen"
		editor.grab_focus()
	else:
		editor.clear()
		editor.release_focus()
		toggle.text = "Chat (Enter)"
	reset_size()

func _submit(value: String) -> void:
	if not value.strip_edges().is_empty() and Game.lockstep.online:
		Game.lockstep.say("", value)
	_edit(false)

func _receive(who: String, message: String) -> void:
	var line := "%s: %s" % [who, message]
	messages.append(line)
	if messages.size() > HISTORY_LIMIT:
		messages.pop_front()
	history.text = "\n".join(messages)
	if not editor.visible:
		toggle.text = line
		toggle.tooltip_text = "%s\nEnter öffnet den Verlauf." % line
