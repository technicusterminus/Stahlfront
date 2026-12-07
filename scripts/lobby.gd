extends Node
## Mehrspieler-Lobby (lokales Netz, zwei bis acht Plätze, freie Plätze oder feste Teams): Spiel eröffnen oder per IP-Adresse
## beitreten, Name und Fraktion wählen, freie Plätze mit KI füllen, Chat. Der Host startet die Partie mit der im
## Hauptmenü gewählten Karte und Tageszeit.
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
var seat_names: Array[Label] = []
var team_picks: Array[OptionButton] = []
var host_team := 0
var chat_log: RichTextLabel
var chat_edit: LineEdit
var is_host := false
var connected := false
var guests: Array = []        # [{"peer", "name", "faction"}] in der Reihenfolge des Beitritts
var bots: Array = []          # Fraktion und Team je KI-Platz
var remote: Array = []        # Gast: Plätze, wie der Host sie sieht
var bot_row: HBoxContainer
const Replay = preload("res://scripts/replay.gd")
const SEATS := 8

var auto_start := 0          # Test: starten, sobald so viele Menschen da sind

static func open(h, test := "") -> void:
	var l = load("res://scripts/lobby.gd").new()
	l.name = "Lobby"
	h.add_child(l)
	l._build(h)
	if test.begins_with("host"):
		l.auto_start = maxi(2, int(test.trim_prefix("host")))
		l._host()
	elif test.begins_with("join:"):
		l.ip_edit.text = test.substr(5)
		l._join()

func _build(h) -> void:
	hud = h
	layer = h._dim_layer()
	layer.color = Color(0, 0, 0, 0.6)
	var p = h._center_panel(layer, 900)
	var v: VBoxContainer = p.get_child(0)
	v.add_child(h._label("Mehrspieler im lokalen Netz", 26, Color(1, 1, 1)))
	var help: Label = h._label("Tritt per IP-Adresse bei oder eröffne eine Partie. Der Eröffner kann KI hinzufügen und Teams einteilen. Teammitglieder teilen ihre Sicht und gewinnen gemeinsam.", 13, Color(0.7, 0.78, 0.88))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)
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
	var roster := GridContainer.new()
	roster.columns = 4      # zwei Plätze je Zeile, damit acht auf den Schirm passen
	roster.add_theme_constant_override("h_separation", 10)
	v.add_child(roster)
	for k in SEATS:
		var seat: Label = h._label("", 15)
		seat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		roster.add_child(seat)
		seat_names.append(seat)
		var pick := OptionButton.new()
		pick.add_item("Ohne Team")
		for n in range(1, SEATS + 1):
			pick.add_item("Team %d" % n)
		pick.item_selected.connect(_change_team.bind(k))
		roster.add_child(pick)
		team_picks.append(pick)
	bot_row = HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	bot_row.visible = false
	v.add_child(bot_row)
	bot_row.add_child(h._button("KI hinzufügen", _add_bot, Vector2(150, 34)))
	bot_row.add_child(h._button("KI entfernen", _remove_bot, Vector2(150, 34)))
	chat_log = RichTextLabel.new()
	chat_log.custom_minimum_size = Vector2(0, 100)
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
	ls.lobby_state.connect(func(st): remote = st.get("seats", []); _refresh())
	ls.refused.connect(func(why): _refused(why))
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
	_set_status("Spiel eröffnet. Deine Mitspieler treten mit dieser Adresse bei: %s" % _local_ips())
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
		Game.lockstep._rpc_hello.rpc_id(1, {"name": name_edit.text, "faction": _faction(), "version": Replay.version()})

func _on_hello(peer_id: int, info: Dictionary) -> void:
	if not is_host:
		return
	var f := String(info.get("faction", "red"))
	var entry := {"peer": peer_id, "name": String(info.get("name", "Gast")).substr(0, 20), "faction": f if FACTIONS.has(f) else "red"}
	for g in guests:
		if int(g["peer"]) == peer_id:
			g.merge(entry, true)   # Name oder Fraktion geändert
			_refresh()
			return
	if String(info.get("version", "")) != Replay.version():
		_refuse(peer_id, "Die Spielfassungen sind verschieden. Beide Rechner brauchen denselben Stand.")
		return
	if 1 + guests.size() + bots.size() >= SEATS and not bots.is_empty():
		bots.pop_back()            # ein Mensch verdrängt eine KI
	if 1 + guests.size() >= SEATS:
		_refuse(peer_id, "Die Partie ist voll.")
		return
	entry["team"] = 0
	guests.append(entry)
	chat_log.append_text("%s ist beigetreten.\n" % entry["name"])
	_set_status("%d Mitspieler da. Du kannst die Partie starten." % guests.size())
	_refresh()
	if auto_start > 0 and 1 + guests.size() >= auto_start:
		_start_match.call_deferred()

func _refuse(peer_id: int, why: String) -> void:
	Game.lockstep._rpc_refuse.rpc_id(peer_id, why)
	get_tree().create_timer(0.5).timeout.connect(func():
		if Game.lockstep.peer != null and multiplayer.get_peers().has(peer_id):
			Game.lockstep.peer.disconnect_peer(peer_id))

func _refused(why: String) -> void:
	Game.lockstep.leave()
	connected = false
	host_btn.disabled = false
	join_btn.disabled = false
	_set_status(why, true)
	_refresh()

func _add_bot() -> void:
	if 1 + guests.size() + bots.size() < SEATS:
		bots.append({"faction": FACTIONS[(fac_pick.selected + 1 + bots.size()) % 3], "team": 0})
	_refresh()

func _remove_bot() -> void:
	if not bots.is_empty():
		bots.pop_back()
	_refresh()

func _on_gone(id: int) -> void:
	if layer == null:
		return
	if is_host:
		for g in guests.duplicate():
			if int(g["peer"]) == id:
				guests.erase(g)
				_set_status("%s hat die Lobby verlassen." % g["name"], true)
	elif id == 1:
		connected = false
		remote = []
		_set_status("Verbindung zum Eröffner getrennt.", true)
		host_btn.disabled = false
		join_btn.disabled = false
	_refresh()

## Plätze: [Name, Fraktion, KI?, Team], erst der Eröffner, dann die Gäste, dann die KIs.
func _seats() -> Array:
	var out: Array = [[name_edit.text, _faction(), false, host_team]]
	for g in guests:
		out.append([g["name"], g["faction"], false, g.team])
	for k in bots.size():
		out.append(["KI %d" % (k + 1), bots[k].faction, true, bots[k].team])
	return out

func _change_team(team: int, slot: int) -> void:
	if not is_host:
		return
	if slot == 0:
		host_team = team
	elif slot <= guests.size():
		guests[slot - 1].team = team
	elif slot <= guests.size() + bots.size():
		bots[slot - 1 - guests.size()].team = team
	_refresh()

func _can_start(seats: Array) -> bool:
	return is_host and not guests.is_empty() and seats.any(func(s): return s[3] == 0 or s[3] != host_team)

func _refresh() -> void:
	if layer == null:
		return
	var seats: Array = _seats() if is_host else remote
	for k in SEATS:
		var occupied := k < seats.size()
		seat_names[k].visible = occupied or is_host
		team_picks[k].visible = occupied or is_host
		team_picks[k].disabled = not is_host or not occupied
		if occupied:
			var seat: Array = seats[k]
			seat_names[k].text = "%d. %s – %s%s" % [k + 1, seat[0], FACTION_NAMES[FACTIONS.find(seat[1])], " (Eröffner)" if k == 0 else ""]
			team_picks[k].select(seat[3] if seat.size() > 3 else 0)
		else:
			seat_names[k].text = "%d. (frei)" % (k + 1)
			team_picks[k].select(0)
	if is_host:
		for g in guests:
			Game.lockstep._rpc_lobby.rpc_id(int(g["peer"]), {"seats": seats})
	bot_row.visible = is_host
	start_btn.disabled = not _can_start(seats)
	start_btn.tooltip_text = "Mindestens zwei gegnerische Seiten werden benötigt." if is_host and not guests.is_empty() and start_btn.disabled else "Der Eröffner startet die Partie, sobald ein Mitspieler da ist."
	start_btn.modulate = Color(1, 1, 1, 1) if not start_btn.disabled else Color(1, 1, 1, 0.4)

func _send_chat() -> void:
	var t := chat_edit.text.strip_edges()
	if t == "" or Game.lockstep.peer == null:
		return
	Game.lockstep.say(name_edit.text, t)
	chat_edit.text = ""

func _start_match() -> void:
	var seats := _seats()
	if not _can_start(seats):
		return
	var base := {
		"faction": _faction(), "enemies": seats.size() - 1, "difficulty": int(hud._cfg.get("difficulty", 1)), "spectate": false,
		"unit_cap": int(hud._cfg.get("unit_cap", Game.UNIT_CAP_DEFAULT)),
		"hour": float(hud._cfg.get("hour", 9.0)), "daycycle": float(hud._cfg.get("daycycle", 0.0)),
		"map": hud._cfg["map"],
		"net": {"factions": seats.map(func(x): return x[1]), "humans": range(1 + guests.size()), "seed": randi() % 1000000, "ai": false,
				"names": seats.map(func(x): return x[0]), "teams": seats.map(func(x): return x[3])},
	}
	Game.lockstep.start_all(base, guests.map(func(g): return g["peer"]))

func _on_config(cfg: Dictionary) -> void:
	if layer != null:
		_go(cfg)

func _go(cfg: Dictionary) -> void:
	var net: Dictionary = cfg["net"]
	var ls = Game.lockstep
	ls.take_seats(net)
	ls.log_sums = OS.get_cmdline_user_args().has("--netlog")
	ls.peer_lost.connect(func(why): Game.notify(why, Color(1, 0.6, 0.4)))
	ls.desync.connect(func(t): Game.notify("Mehrspieler: Spielstand weicht ab (Takt %d)." % t, Color(1, 0.4, 0.3)))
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
