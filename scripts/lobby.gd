extends Node
## Mehrspieler-Lobby (lokales Netz, 1 gegen 1): Spiel eröffnen oder per IP-Adresse beitreten, Name und Fraktion
## wählen, Chat, Host startet die Partie mit der im Hauptmenü gewählten Karte und Tageszeit.
## Danach läuft alles über den Lockstep (scripts/lockstep.gd).

const PORT := 24680
const FACTIONS := ["west", "red", "shadow"]
const FACTION_NAMES := ["Westbund", "Rote Allianz", "Schattenfront"]

var hud
var layer: Control
var name_edit: LineEdit
var fac_pick: OptionButton
var ip_edit: LineEdit
var host_btn: Button
var join_btn: Button
var start_btn: Button
var status: Label
var players_lbl: Label
var chat_log: RichTextLabel
var chat_edit: LineEdit
var is_host := false
var connected := false
var guest_id := 0
var guest_info := {}

var auto_start := false

static func open(h, test := "") -> void:
	var l = load("res://scripts/lobby.gd").new()
	l.name = "Lobby"
	h.add_child(l)
	l._build(h)
	if test == "host":
		l.auto_start = true
		l._host()
	elif test.begins_with("join:"):
		l.ip_edit.text = test.substr(5)
		l._join()

func _build(h) -> void:
	hud = h
	layer = h._dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	var p = h._center_panel(layer, 760)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(h._label("Mehrspieler im lokalen Netz", 26, Color(1, 1, 1)))
	v.add_child(h._label("Ein Rechner eröffnet, der andere tritt mit dessen IP-Adresse bei. Karte und Tageszeit kommen aus dem Hauptmenü des Eröffners.", 13, Color(0.7, 0.78, 0.88)))
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	g.add_child(h._label("Dein Name", 15))
	name_edit = LineEdit.new()
	name_edit.text = OS.get_environment("USERNAME") if OS.get_environment("USERNAME") != "" else "General"
	name_edit.max_length = 20
	name_edit.custom_minimum_size = Vector2(260, 32)
	g.add_child(name_edit)
	g.add_child(h._label("Fraktion", 15))
	fac_pick = OptionButton.new()
	for n in FACTION_NAMES:
		fac_pick.add_item(n)
	fac_pick.selected = maxi(0, FACTIONS.find(String(h._cfg.get("faction", "west"))))
	fac_pick.item_selected.connect(func(_i): _send_hello(); _refresh())
	g.add_child(fac_pick)
	v.add_child(HSeparator.new())
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	host_btn = h._button("Spiel eröffnen", _host, Vector2(170, 40))
	row.add_child(host_btn)
	row.add_child(h._label("oder", 14, Color(0.6, 0.68, 0.78)))
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP-Adresse, z. B. 192.168.1.20"
	ip_edit.custom_minimum_size = Vector2(250, 36)
	ip_edit.text_submitted.connect(func(_t): _join())
	row.add_child(ip_edit)
	join_btn = h._button("Beitreten", _join, Vector2(120, 40))
	row.add_child(join_btn)
	status = h._label("Noch nicht verbunden.", 14, Color(0.85, 0.9, 1.0))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	players_lbl = h._label("", 15, Color(1, 1, 1))
	v.add_child(players_lbl)
	chat_log = RichTextLabel.new()
	chat_log.custom_minimum_size = Vector2(0, 140)
	chat_log.scroll_following = true
	chat_log.bbcode_enabled = false
	v.add_child(chat_log)
	var crow = HBoxContainer.new()
	v.add_child(crow)
	chat_edit = LineEdit.new()
	chat_edit.placeholder_text = "Nachricht an den Mitspieler"
	chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_edit.text_submitted.connect(func(_t): _send_chat())
	crow.add_child(chat_edit)
	crow.add_child(h._button("Senden", _send_chat, Vector2(100, 34)))
	v.add_child(HSeparator.new())
	var brow = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	v.add_child(brow)
	start_btn = h._button("PARTIE STARTEN", _start_match, Vector2(260, 50))
	start_btn.theme_type_variation = "PrimaryButton"
	start_btn.disabled = true
	start_btn.tooltip_text = "Nur der Eröffner startet, sobald ein Mitspieler da ist."
	brow.add_child(start_btn)
	brow.add_child(h._button("Zurück", _close, Vector2(120, 44)))
	var ls = Game.lockstep
	ls.guest_joined.connect(_on_hello)
	ls.match_config.connect(_on_config)
	ls.chat.connect(func(who, text): chat_log.append_text("%s: %s\n" % [who, text]))
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.server_disconnected.connect(func(): _on_gone(1))
	multiplayer.connection_failed.connect(func(): _set_status("Verbindung fehlgeschlagen. Stimmt die Adresse, und hat der Eröffner das Spiel offen?", true))
	_refresh()

func _faction() -> String:
	return FACTIONS[fac_pick.selected]

func _set_status(t: String, warn := false) -> void:
	status.text = t
	status.add_theme_color_override("font_color", Color(1, 0.6, 0.45) if warn else Color(0.85, 0.9, 1.0))

func _local_ips() -> String:
	var out: PackedStringArray = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return ", ".join(out) if not out.is_empty() else "unbekannt"

func _host() -> void:
	var err: String = Game.lockstep.host(PORT)
	if err != "":
		_set_status(err, true)
		return
	is_host = true
	host_btn.disabled = true
	join_btn.disabled = true
	ip_edit.editable = false
	_set_status("Spiel eröffnet. Dein Mitspieler tritt mit dieser Adresse bei: %s" % _local_ips())
	_refresh()

func _join() -> void:
	var addr := ip_edit.text.strip_edges()
	if addr == "":
		_set_status("Bitte die IP-Adresse des Eröffners eintragen.", true)
		return
	var port := PORT
	if addr.contains(":"):
		port = int(addr.get_slice(":", 1))
		addr = addr.get_slice(":", 0)
	var err: String = Game.lockstep.join(addr, port)
	if err != "":
		_set_status(err, true)
		return
	host_btn.disabled = true
	join_btn.disabled = true
	_set_status("Verbinde mit %s …" % addr)
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)

func _on_connected() -> void:
	connected = true
	_set_status("Verbunden. Der Eröffner startet die Partie.")
	_send_hello()
	_refresh()

func _send_hello() -> void:
	if connected and not is_host:
		Game.lockstep._rpc_hello.rpc_id(1, {"name": name_edit.text, "faction": _faction()})

func _on_hello(peer_id: int, info: Dictionary) -> void:
	if not is_host:
		return
	if guest_id == 0:
		chat_log.append_text("%s ist beigetreten.\n" % String(info.get("name", "Gast")))
	guest_id = peer_id
	guest_info = info
	_set_status("Mitspieler ist da. Du kannst die Partie starten.")
	_refresh()
	if auto_start:
		_start_match.call_deferred()

func _on_gone(_id: int) -> void:
	if layer == null:
		return
	if is_host:
		guest_id = 0
		guest_info = {}
		_set_status("Der Mitspieler hat die Lobby verlassen.", true)
	else:
		connected = false
		_set_status("Verbindung zum Eröffner getrennt.", true)
		host_btn.disabled = false
		join_btn.disabled = false
	_refresh()

func _refresh() -> void:
	var lines: PackedStringArray = []
	if is_host:
		lines.append("1. %s – %s (Eröffner)" % [name_edit.text, FACTION_NAMES[fac_pick.selected]])
		if guest_id != 0:
			var gf := FACTIONS.find(String(guest_info.get("faction", "red")))
			lines.append("2. %s – %s" % [String(guest_info.get("name", "Gast")), FACTION_NAMES[maxi(0, gf)]])
		else:
			lines.append("2. (frei)")
	elif connected:
		lines.append("Du: %s – %s" % [name_edit.text, FACTION_NAMES[fac_pick.selected]])
	players_lbl.text = "\n".join(lines)
	start_btn.disabled = not (is_host and guest_id != 0)
	start_btn.modulate = Color(1, 1, 1, 1) if not start_btn.disabled else Color(1, 1, 1, 0.4)

func _send_chat() -> void:
	var t := chat_edit.text.strip_edges()
	if t == "" or Game.lockstep.peer == null:
		return
	Game.lockstep.say(name_edit.text, t)
	chat_edit.text = ""

func _start_match() -> void:
	if not is_host or guest_id == 0:
		return
	var base := {
		"faction": _faction(), "enemies": 1, "difficulty": 1, "spectate": false,
		"hour": float(hud._cfg.get("hour", 9.0)), "daycycle": float(hud._cfg.get("daycycle", 0.0)),
		"map": hud._cfg["map"],
		"net": {"factions": [_faction(), String(guest_info.get("faction", "red"))], "seed": randi() % 1000000, "ai": false,
				"names": [name_edit.text, String(guest_info.get("name", "Gast"))]},
	}
	var cg: Dictionary = base.duplicate(true)
	cg["net"]["me"] = 1
	cg["net"]["peer"] = 1
	Game.lockstep._rpc_start.rpc_id(guest_id, cg)
	var ch: Dictionary = base.duplicate(true)
	ch["net"]["me"] = 0
	ch["net"]["peer"] = guest_id
	_go(ch)

func _on_config(cfg: Dictionary) -> void:
	if layer != null:
		_go(cfg)

func _go(cfg: Dictionary) -> void:
	var net: Dictionary = cfg["net"]
	var ls = Game.lockstep
	ls.online = true
	ls.log_sums = OS.get_cmdline_user_args().has("--netlog")
	ls.me = int(net["me"])
	ls.peers.clear()
	ls.peers[1 - int(net["me"])] = int(net["peer"])
	layer.queue_free()
	layer = null
	if hud.menu_layer != null:
		hud.menu_layer.queue_free()
		hud.menu_layer = null
	hud.start_requested.emit(cfg)
	queue_free()

func _close() -> void:
	Game.lockstep.leave()
	if layer != null:
		layer.queue_free()
		layer = null
	queue_free()
