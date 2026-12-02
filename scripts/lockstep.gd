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

const DELAY := 3            # Takte Vorlauf für eigene Befehle (bei 60 Takten/s = 50 ms)
const CHECK_EVERY := 120    # Prüfsumme alle 2 s
const WAIT_NOTE := 1.0      # ab dieser Wartezeit „Warte auf Mitspieler …“

var online := false          # Mehrspieler aktiv
var me := 0                  # eigene Spielernummer
var peers := {}              # Spielernummer -> ENet-Peer-ID
var tick := 0                # nächster auszuführender Takt
var _bundles := {}           # Takt -> {Spielernummer: Array[Befehl]}
var _outbox: Array = []      # eigene Befehle für den nächsten Versand
var _sent_upto := -1         # bis zu welchem Takt eigene Bündel verschickt sind
var _jobs: Array = []        # [Takt, Reihenfolge, Callable]
var _job_seq := 0
var _sums := {}              # Takt -> {Spielernummer: Prüfsumme}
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
		f.store_string("
".join(lines))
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
	_waiting = false
	desynced = -1
	cmd_count = 0

# ---------------------------------------------------------------- Befehle

## Eigener Befehl. Einzelspieler: sofort. Mehrspieler: Versand, Ausführung bei Takt + DELAY auf allen Rechnern.
func issue(cmd: Array) -> void:
	if not online:
		Game.exec_cmd(me, cmd)
		return
	_outbox.append(cmd)

func _flush_outbox() -> void:
	# Bündel für Takt (tick + DELAY) und alle davor, die noch nicht verschickt sind (mindestens leer)
	var target := tick + DELAY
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
		if not b.has(pid):
			return false
	return b.has(me)

# ---------------------------------------------------------------- Takt

func _physics_process(delta: float) -> void:
	if Game.game_over and not online:
		return
	if online:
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
			for cmd in b[pid]:
				cmd_count += 1
				Game.exec_cmd(int(pid), cmd)
		_bundles.erase(tick)
	elif not Game.running or get_tree().paused:
		return
	_run_jobs()
	if online and tick % CHECK_EVERY == 0 and tick > 0:
		var s := checksum()
		_add_sum(tick, me, s)
		_rpc_sum.rpc(tick, me, s)
		if log_sums:
			print("NETSUM %d %d %d" % [me, tick, s])
		if log_detail:
			_dump()
	tick += 1

var _match_on := false

func _running_match() -> bool:
	return _match_on

func begin_match() -> void:
	reset()
	_match_on = true

func end_match() -> void:
	_match_on = false

# ---------------------------------------------------------------- Zeitplaner im Spieltakt

## cb nach sec Spielsekunden aufrufen, gezählt in Simulationstakten (hält mit an, wenn auf das Netz gewartet wird).
func after(sec: float, cb: Callable) -> void:
	var ticks := maxi(1, int(round(sec * float(Engine.physics_ticks_per_second))))
	_job_seq += 1
	_jobs.append([tick + ticks, _job_seq, cb])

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
		var cb: Callable = j[2]
		if cb.is_valid():
			cb.call()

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
	for b in Game.buildings:
		if not is_instance_valid(b) or not b.alive:
			continue
		h = _mix(h, int(b.get_meta("nid", 0)))
		h = _mix(h, int(round(b.hp * 16.0)))
		h = _mix(h, b.queue.size())
		h = _mix(h, int(round(b.research_t * 16.0)))
	for p in Game.players:
		h = _mix(h, p["upgrades"].size())
		h = _mix(h, int(round(float(p["credits"]) * 4.0)))
		for k in ["iron", "oil", "gold", "steel", "wood"]:
			h = _mix(h, int(round(float(p["res"].get(k, 0.0)) * 4.0)))
	h = _mix(h, Game.rng.state & 0x7fffffff)
	return h

static func _mix(h: int, v: int) -> int:
	return (h * 1000003 + v) & 0x7fffffffffff

func _add_sum(t: int, pid: int, s: int) -> void:
	if not _sums.has(t):
		_sums[t] = {}
	_sums[t][pid] = s
	var d: Dictionary = _sums[t]
	if d.size() < peers.size() + 1:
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
	var err := peer.create_server(port, 3)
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
	_on_peer_gone(1)

# ---------------------------------------------------------------- Lobby-Nachrichten

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(info: Dictionary) -> void:
	guest_joined.emit(multiplayer.get_remote_sender_id(), info)

@rpc("authority", "call_remote", "reliable")
func _rpc_start(cfg: Dictionary) -> void:
	match_config.emit(cfg)

@rpc("any_peer", "call_local", "reliable")
func _rpc_chat(from_name: String, text: String) -> void:
	chat.emit(from_name, text)

func say(from_name: String, text: String) -> void:
	if peer != null:
		_rpc_chat.rpc(from_name, text)

func _on_peer_gone(_id: int) -> void:
	if _match_on:
		# Partie läuft allein weiter (die Einheiten des Mitspielers bleiben stehen), statt einzufrieren
		_match_on = false
		online = false
		Game.running = not Game.game_over
		peer_lost.emit("Verbindung zum Mitspieler verloren – die Partie läuft allein weiter.")

func leave() -> void:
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
	if net is ENetMultiplayerPeer:
		var peer = net.get_peer(id)
		if peer != null:
			peer.set_timeout(0, 60000, 120000)
