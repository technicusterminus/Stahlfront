extends Node
## Lockstep wie in Generals: übers Netz gehen nur Befehle, jeder Rechner rechnet die Partie selbst.
##
## Ablauf je Physiktakt (läuft vor allen anderen Spielknoten, process_physics_priority sehr klein):
##   • Einzelspieler: Befehle wirken sofort (Game.issue führt sie direkt aus), hier läuft nur der Zeitplaner.
##   • Mehrspieler: eigene Befehle gehen mit DELAY Takten Vorlauf an alle; jeder Takt T darf erst laufen, wenn von
##     jedem Mitspieler das (ggf. leere) Befehlsbündel für T vorliegt. Fehlt eins, hält die Simulation an
##     (Game.running = false), Kamera und Oberfläche laufen weiter.
##   • Alle CHECK_EVERY Takte wird eine Prüfsumme über Einheiten, Gebäude und Rohstoffe getauscht; weichen
##     die Rechner ab, meldet das Spiel „Asynchron bei Takt …“.
## Zeitkritische Spiellogik (verzögerte Einschläge der Generalsfähigkeiten) läuft über after() im Takt statt
## über Szenen-Timer, die von der Bildrate abhängen.

signal peer_lost(reason: String)
signal desync(tick: int)
signal match_config(cfg: Dictionary)    # Gast: Host hat die Partie gestartet
signal guest_joined(peer_id: int, info: Dictionary)
signal chat(from_name: String, text: String)
signal lobby_state(state: Dictionary)   # Gast: Plätze, wie der Host sie sieht
signal refused(reason: String)          # Gast: Host nimmt ihn nicht auf
signal replay_done(ok: bool)

const Replay = preload("res://scripts/replay.gd")
const TPS := 60                         # Spieltakte je Sekunde, fest (auch bei schneller Wiederholung)
const CHAT_LIMIT := 240

const DELAY := 3            # Takte Vorlauf für eigene Befehle (bei 60 Takten/s = 50 ms)
const CHECK_EVERY := 120    # Prüfsumme alle 2 s
const LIVE_STEPS := 2       # höchstens so viele Takte je Bild im Einzelspiel; bei Überlast läuft das Spiel langsamer
const CATCH_UP_STEPS := 8   # Netz, Wiederholung und Zeitraffer dürfen aufholen
const WAIT_NOTE := 1.0      # ab dieser Wartezeit „Warte auf Mitspieler …“

var online := false          # Mehrspieler aktiv
var me := 0                  # eigene Spielernummer
var peers := {}              # Spielernummer -> ENet-Peer-ID
var tick := 0                # nächster auszuführender Takt
var _bundles := {}           # Takt -> {Spielernummer: Array[Befehl]}
var _outbox: Array = []      # eigene Befehle für den nächsten Versand
var _sent_upto := -1         # bis zu welchem Takt eigene Bündel verschickt sind
var _jobs: Array = []        # [Takt, Reihenfolge, Aktion, Argumente]
var _job_seq := 0
var _sums := {}              # Takt -> {Spielernummer: Prüfsumme}
var _gone := {}              # Spielernummer -> Takt, ab dem er ausgeschieden ist
var replaying := false
var _rec := {}               # laufende Aufnahme
var _play := {}              # abgespielte Aufnahme
var _play_i := 0
var _play_ok := true
var _wait_t := 0.0
var _waiting := false
var stalled_note := ""
var desynced := -1
var log_sums := false
var log_detail := false

## Diagnose (--netdump): Zustand jedes Objekts, um eine Asynchronität einzugrenzen.
func _dump() -> void:
	var lines: PackedStringArray = []
	for u in Game.units:
		if is_instance_valid(u) and u.alive:
			lines.append("U %d %s p%d %.3f %.3f hp%.2f %s rng%d" % [int(u.get_meta("nid", 0)), u.def["id"], u.owner_id, u.position.x, u.position.z, u.hp, String(u.order), Game.rng.state])
	for b in Game.buildings:
		if is_instance_valid(b) and b.alive:
			lines.append("B %d %s p%d hp%.2f q%d" % [int(b.get_meta("nid", 0)), b.def["id"], b.owner_id, b.hp, b.queue.size()])
	for p in Game.players:
		lines.append("P %d c%.2f %s" % [p["id"], p["credits"], str(p["res"])])
	var f := FileAccess.open("user://netdump_%d_%d.txt" % [me, tick], FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines))
var cmd_count := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000

func reset() -> void:
	tick = 0
	_bundles.clear()
	_outbox.clear()
	_sent_upto = -1
	_jobs.clear()
	_job_seq = 0
	_sums.clear()
	_gone.clear()
	_play_i = 0
	_play_ok = true
	_waiting = false
	desynced = -1
	cmd_count = 0

# ---------------------------------------------------------------- Befehle

## Eigener Befehl. Einzelspieler: sofort. Mehrspieler: Versand, Ausführung bei Takt + DELAY auf allen Rechnern.
func issue(cmd: Array) -> void:
	if replaying:
		return   # in der Wiederholung gibt es nur die aufgezeichneten Befehle
	if not online:
		_run_cmd(me, cmd)
		return
	_outbox.append(cmd)

func waiting_for_peer() -> bool:
	return online and _waiting

func _flush_outbox() -> void:
	# Bündel für Takt (tick + DELAY) und alle davor, die noch nicht verschickt sind (mindestens leer)
	var target := tick + DELAY
	if _sent_upto >= target:
		return
	while _sent_upto < target:
		_sent_upto += 1
		var cmds: Array = _outbox if _sent_upto == target else []
		_store(_sent_upto, me, cmds)
		_rpc_bundle.rpc(_sent_upto, me, cmds)
	_outbox = []

func _store(t: int, pid: int, cmds: Array) -> void:
	if not _bundles.has(t):
		_bundles[t] = {}
	_bundles[t][pid] = cmds

@rpc("any_peer", "call_remote", "reliable")
func _rpc_bundle(t: int, pid: int, cmds: Array) -> void:
	if t < tick:
		return
	_store(t, pid, cmds)

func _ready_for(t: int) -> bool:
	if t < DELAY:
		return true   # die ersten Takte sind für alle leer
	var b: Dictionary = _bundles.get(t, {})
	for pid in peers.keys():
		if not b.has(pid) and not (_gone.has(pid) and t >= int(_gone[pid])):
			return false
	return b.has(me)

# ---------------------------------------------------------------- Takt

## Bei Überlast würde Godot bis zu 8 Takte je Bild nachholen: Die Bildrate bricht dann auf wenige Bilder
## ein. Im Einzelspiel mit normalem Tempo wird stattdessen die Spielzeit gedehnt.
func step_cap() -> int:
	return LIVE_STEPS if not online and not replaying and Engine.time_scale == 1.0 else CATCH_UP_STEPS

func _physics_process(delta: float) -> void:
	if _match_on and not replaying:   # die Wiederholung setzt ihr Tempo selbst (set_replay_speed)
		Engine.max_physics_steps_per_frame = step_cap()
	if Game.game_over and not online and not replaying:
		_close_record()
		return
	if replaying:
		if not _match_on:
			return
		Game.running = not _replay_paused
		if _replay_paused:
			return
		if tick >= int(_play["ticks"]):
			_replay_finish()
			return
		if _replay_pause_at >= 0 and tick >= _replay_pause_at:
			set_replay_speed(0)
			Game.running = false
			return
		var cmds: Array = _play["cmds"]
		while _play_i < cmds.size() and int(cmds[_play_i][0]) <= tick:
			Game.exec_cmd(int(cmds[_play_i][1]), cmds[_play_i][2])
			_play_i += 1
	elif online:
		if not _running_match():
			return
		_flush_outbox()
		if not _ready_for(tick):
			_wait_t += delta
			_waiting = true
			Game.running = false
			if _wait_t > WAIT_NOTE and stalled_note == "":
				stalled_note = "Warte auf Mitspieler …"
				Game.notify(stalled_note, Color(1, 0.85, 0.4))
			return
		_wait_t = 0.0
		stalled_note = ""
		if _waiting:
			_waiting = false
		Game.running = true
		var b: Dictionary = _bundles.get(tick, {})
		var pids: Array = b.keys()
		pids.sort()
		for pid in pids:
			if _gone.has(pid) and tick >= int(_gone[pid]):
				continue
			for cmd in b[pid]:
				cmd_count += 1
				_run_cmd(int(pid), cmd)
		_bundles.erase(tick)
		for pid in _gone:
			if int(_gone[pid]) == tick:
				# Ausgeschiedener gibt auf allen Rechnern im selben Takt auf
				_run_cmd(int(pid), ["surrender"])
	elif not Game.running or get_tree().paused:
		return
	_run_jobs()
	if replaying and tick % CHECK_EVERY == 0 and tick > 0:
		var want = _play["sums"].get(tick)
		if want != null and _play_ok and int(want) != checksum():
			_play_ok = false
			print("REPLAY ABWEICHUNG Takt ", tick)
			Game.notify("Wiederholung: Der Verlauf weicht ab hier vom Original ab.", Color(1, 0.5, 0.4))
	if (online or not _rec.is_empty()) and tick % CHECK_EVERY == 0 and tick > 0:
		var s := checksum()
		if not _rec.is_empty():
			_rec["sums"][tick] = s
		if online:
			_add_sum(tick, me, s)
			_rpc_sum.rpc(tick, me, s)
			if log_sums:
				print("NETSUM %d %d %d" % [me, tick, s])
			if log_detail:
				_dump()
	tick += 1
	if not _rec.is_empty():
		_rec["ticks"] = tick
		if tick % (TPS * 20) == 0 or (Game.game_over and not _rec.get("closed", false)):
			_rec["closed"] = Game.game_over
			Replay.save(_rec)   # regelmäßig sichern, damit auch ein Absturz nichts kostet

func _run_cmd(pid: int, cmd: Array) -> void:
	if not _rec.is_empty():
		_rec["cmds"].append([tick, pid, cmd])
	Game.exec_cmd(pid, cmd)

# ---------------------------------------------------------------- Aufnahme und Wiederholung

func record(cfg: Dictionary) -> void:
	var c := cfg.duplicate(true)
	_rec = {"cfg": c, "cmds": [], "sums": {}, "drops": [], "ticks": 0, "date": Time.get_datetime_string_from_system().replace("T", " ").substr(0, 16)}

var _replay_paused := false
var _replay_pause_at := -1

func start_replay(d: Dictionary) -> void:
	leave()
	_play = d
	replaying = true
	_replay_paused = false

## Tempo 0 = Pause. Die Schrittweite der Spiellogik bleibt 1/60 s: mehr Takte je Sekunde bei gleichem Zeitfaktor.
func set_replay_speed(k: int) -> void:
	_replay_pause_at = -1
	_replay_paused = k == 0
	var f := maxi(1, k)
	Engine.physics_ticks_per_second = TPS * f
	Engine.max_physics_steps_per_frame = 8 * f
	Engine.time_scale = float(f)

func replay_forward_to(seconds: int) -> void:
	var target := mini(seconds * TPS, int(_play.get("ticks", 0)))
	if not replaying or not _match_on or target <= tick:
		return
	set_replay_speed(8)
	_replay_pause_at = target

func _replay_finish() -> void:
	_replay_paused = true
	_match_on = false
	set_replay_speed(1)
	Game.running = false
	print("REPLAY ENDE Takt %d %s" % [tick, "identisch" if _play_ok else "ABWEICHUNG"])
	Game.notify("Ende der Wiederholung.", Color(1, 0.85, 0.4))
	replay_done.emit(_play_ok)

var _match_on := false

func _running_match() -> bool:
	return _match_on

func begin_match() -> void:
	reset()
	_match_on = true
	Engine.max_physics_steps_per_frame = CATCH_UP_STEPS if replaying else step_cap()

func end_match() -> void:
	_match_on = false
	Engine.max_physics_steps_per_frame = CATCH_UP_STEPS

# ---------------------------------------------------------------- Zeitplaner im Spieltakt

## Eine Gefechtsaktion nach der angegebenen Spielzeit im Simulationstakt ausführen.
func after(sec: float, action: StringName, args: Array) -> void:
	var ticks := maxi(1, int(round(sec * float(TPS))))
	_job_seq += 1
	_jobs.append([tick + ticks, _job_seq, action, args])

func _run_jobs() -> void:
	if _jobs.is_empty():
		return
	var due: Array = []
	var keep: Array = []
	for j in _jobs:
		if int(j[0]) <= tick:
			due.append(j)
		else:
			keep.append(j)
	if due.is_empty():
		return
	_jobs = keep
	due.sort_custom(func(a, b): return a[1] < b[1])
	for j in due:
		Game.powers.run_scheduled(j[2], j[3])

# ---------------------------------------------------------------- Prüfsumme

func checksum() -> int:
	var h := 17
	for u in Game.units:
		if not is_instance_valid(u) or not u.alive:
			continue
		h = _mix(h, int(u.get_meta("nid", 0)))
		h = _mix(h, int(round(u.position.x * 64.0)))
		h = _mix(h, int(round(u.position.z * 64.0)))
		h = _mix(h, int(round(u.hp * 16.0)))
		h = _mix(h, u.garrison + 1)
		for rider in u.passengers:
			h = _mix(h, int(rider.get_meta("nid", 0)))
			h = _mix(h, int(round(rider.hp * 16.0)))
	for b in Game.buildings:
		if not is_instance_valid(b) or not b.alive:
			continue
		h = _mix(h, int(b.get_meta("nid", 0)))
		h = _mix(h, int(round(b.hp * 16.0)))
		h = _mix(h, b.queue.size())
		h = _mix(h, int(round(b.research_t * 16.0)))
		h = _mix(h, b.owner_id * 1024 + int(round(b.cap_t * 16.0)))
	for s in Game.strongholds:
		h = _mix(h, int(round(float(s["hp"]) * 16.0)))
	for p in Game.players:
		h = _mix(h, p["upgrades"].size() * 16 + p["unlocked"].size())
		h = _mix(h, int(p["points"]))
		h = _mix(h, p.team)
		h = _mix(h, int(round(float(p["credits"]) * 4.0)))
		for k in ["iron", "oil", "gold", "steel", "wood"]:
			h = _mix(h, int(round(float(p["res"].get(k, 0.0)) * 4.0)))
	if Game.outposts != null and is_instance_valid(Game.outposts):
		for s in Game.outposts.sites:
			h = _mix(h, int(s["owner"]) + 2)
			h = _mix(h, int(round(float(s["t"]) * 10.0)))
	h = _mix(h, Game.rng.state & 0x7fffffff)
	return h

static func _mix(h: int, v: int) -> int:
	return (h * 1000003 + v) & 0x7fffffffffff

func _add_sum(t: int, pid: int, s: int) -> void:
	if not _sums.has(t):
		_sums[t] = {}
	_sums[t][pid] = s
	var d: Dictionary = _sums[t]
	var need := 1
	for p in peers.keys():
		if not (_gone.has(p) and t >= int(_gone[p])):
			need += 1
	if d.size() < need:
		return
	var first = d.values()[0]
	for v in d.values():
		if v != first:
			if desynced < 0:
				desynced = t
				push_warning("Lockstep: asynchron bei Takt %d" % t)
				print("NETDESYNC %d" % t)
				desync.emit(t)
			break
	_sums.erase(t)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_sum(t: int, pid: int, s: int) -> void:
	_add_sum(t, pid, s)

# ---------------------------------------------------------------- Verbindung

var peer: ENetMultiplayerPeer = null

func host(port: int) -> String:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 7)
	if err != OK:
		peer = null
		return "Server konnte nicht starten (Port %d belegt?)." % port
	multiplayer.multiplayer_peer = peer
	if not multiplayer.peer_connected.is_connected(_patient):
		multiplayer.peer_connected.connect(_patient)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_gone):
		multiplayer.peer_disconnected.connect(_on_peer_gone)
	return ""

func join(address: String, port: int) -> String:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		peer = null
		return "Verbindung zu %s:%d fehlgeschlagen." % [address, port]
	multiplayer.multiplayer_peer = peer
	if not multiplayer.peer_connected.is_connected(_patient):
		multiplayer.peer_connected.connect(_patient)
	if not multiplayer.server_disconnected.is_connected(_on_server_gone):
		multiplayer.server_disconnected.connect(_on_server_gone)
	return ""

func _on_server_gone() -> void:
	if not _match_on or not online or replaying:
		return
	# Nach server_disconnected ist die ENet-Identität nicht mehr verfügbar.
	online = false
	_waiting = false
	stalled_note = ""
	peers.clear()
	peer = null
	multiplayer.set_deferred("multiplayer_peer", null)
	Game.running = not Game.game_over
	_close_record()
	peer_lost.emit("Verbindung zum Eröffner verloren – die Partie läuft allein weiter.")

# ---------------------------------------------------------------- Lobby-Nachrichten

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(info: Dictionary) -> void:
	guest_joined.emit(multiplayer.get_remote_sender_id(), info)

@rpc("authority", "call_remote", "reliable")
func _rpc_start(cfg: Dictionary) -> void:
	match_config.emit(cfg)

@rpc("any_peer", "call_local", "reliable")
func _rpc_chat(from_name: String, text: String) -> void:
	text = text.strip_edges().replace("\n", " ").replace("\r", " ").left(CHAT_LIMIT)
	if text.is_empty():
		return
	if online:
		var sender := multiplayer.get_remote_sender_id()
		var slot := me
		if sender != 0 and sender != multiplayer.get_unique_id():
			if not peers.values().has(sender):
				return
			slot = int(peers.find_key(sender))
		if slot < 0 or slot >= Game.players.size():
			return
		from_name = chat_name(slot)
	chat.emit(from_name, text)

func chat_name(slot: int) -> String:
	var name_in_game := String(Game.players[slot]["name"])
	var display := name_in_game.replace("\n", " ").replace("\r", " ").strip_edges().left(32)
	if display.is_empty():
		return "Spieler %d" % (slot + 1)
	if Game.players.any(func(p): return p.id != slot and p.name == name_in_game):
		return "%s · Platz %d" % [display, slot + 1]
	return display

func say(from_name: String, text: String) -> void:
	if peer != null:
		_rpc_chat.rpc(from_name, text)

func _on_peer_gone(id: int) -> void:
	if not _match_on or replaying:
		return
	if multiplayer.is_server():
		# Der Host leitet alle Bündel weiter: er kennt den letzten Takt des Ausgeschiedenen und legt ihn für alle fest
		for pid in peers.keys():
			if int(peers[pid]) == id and not _gone.has(pid):
				var t := tick
				while _bundles.get(t, {}).has(pid) or t < DELAY:
					t += 1
				_drop(int(pid), t)
				_rpc_drop.rpc(int(pid), t)

## Host: allen dieselben Einstellungen schicken, jedem mit seiner Platznummer; guest_ids in Platzreihenfolge (Platz 1, 2, 3).
func start_all(cfg: Dictionary, guest_ids: Array) -> void:
	var seats := {0: 1}
	for k in guest_ids.size():
		seats[k + 1] = int(guest_ids[k])
	cfg["net"]["seats"] = seats
	for pid in seats:
		var c := cfg.duplicate(true)
		c["net"]["me"] = pid
		if pid == 0:
			match_config.emit.call_deferred(c)
		else:
			_rpc_start.rpc_id(int(seats[pid]), c)

func take_seats(net: Dictionary) -> void:
	online = true
	me = int(net["me"])
	peers.clear()
	for pid in net["seats"]:
		if int(pid) != me:
			peers[int(pid)] = int(net["seats"][pid])

func _drop(pid: int, t: int) -> void:
	_gone[pid] = t
	print("NETDROP P%d ab Takt %d" % [pid, t])
	peer_lost.emit("%s hat die Partie verlassen." % String(Game.players[pid]["name"]))

@rpc("authority", "call_remote", "reliable")
func _rpc_drop(pid: int, t: int) -> void:
	_drop(pid, t)

@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(state: Dictionary) -> void:
	lobby_state.emit(state)

@rpc("authority", "call_remote", "reliable")
func _rpc_refuse(reason: String) -> void:
	refused.emit(reason)

func _close_record() -> void:
	if not _rec.is_empty() and int(_rec["ticks"]) > TPS * 5:
		Replay.save(_rec)
	_rec = {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_close_record()

func leave() -> void:
	_close_record()
	if replaying:
		set_replay_speed(1)
	replaying = false
	_play = {}
	_match_on = false
	online = false
	peers.clear()
	if peer != null:
		peer.close()
		peer = null
	multiplayer.multiplayer_peer = null

## Der Kartenaufbau kann viele Sekunden dauern, in denen ein Rechner nicht antwortet. Darum erst spät aufgeben.
func _patient(id: int) -> void:
	var net = multiplayer.multiplayer_peer
	if net is ENetMultiplayerPeer and (multiplayer.is_server() or id == 1):
		var peer = net.get_peer(id)
		if peer != null:
			peer.set_timeout(0, 60000, 120000)
