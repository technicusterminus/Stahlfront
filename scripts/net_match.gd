extends Node
## Mehrspieler-Partie aufbauen: Host wartet auf einen Gast, schickt ihm die Partieeinstellungen, dann starten
## beide gleichzeitig. Testaufruf ohne Lobby:
##   godot --path . -- --host[=PORT] --faction=west [--map=N --seed=N]
##   godot --path . -- --join=127.0.0.1[:PORT] --faction=red
## Mit --netai übernehmen auf beiden Rechnern die KIs beide Seiten (Dauertest für Asynchronität), --netlog gibt
## die Prüfsummen aus, --netdump den Zustand jedes Objekts. --netscript lässt jeden Rechner nach festem Ablauf echte
## Spielerbefehle über die Befehlsschicht absetzen (Bauen, Ausbilden, Sammelpunkt, Bewegen, Angreifen, Stoppen,
## Verkaufen) – prüft den Weg, den auch Mausklicks nehmen.

const PORT := 24680

var main_node: Node
var args: Dictionary
var my_faction := "west"
var is_host := false
var status := ""
var guests: Array = []       # [Peer-ID, Fraktion] in der Reihenfolge der Anmeldung

func setup(m: Node, a: Dictionary) -> void:
	main_node = m
	args = a
	my_faction = String(a.get("faction", "west"))
	var ls = Game.lockstep
	ls.log_sums = a.has("netlog")
	ls.log_detail = a.has("netdump")
	if a.has("maxfps"):
		Engine.max_fps = int(a["maxfps"])   # Härtetest: wenige Bilder, viele Spieltakte je Bild
	ls.match_config.connect(_on_config)
	ls.peer_lost.connect(func(why): Game.notify(why, Color(1, 0.45, 0.35)); print("NETLOST ", why))
	ls.desync.connect(func(t): Game.notify("Mehrspieler: Spielstand weicht ab (Takt %d)." % t, Color(1, 0.4, 0.3)))
	if a.has("host"):
		is_host = true
		var port := int(a["host"]) if String(a["host"]).is_valid_int() and int(a["host"]) > 1024 else PORT
		var err: String = ls.host(port)
		status = err if err != "" else "Warte auf Mitspieler (Port %d) …" % port
		print("NETHOST ", status)
		multiplayer.peer_connected.connect(_on_guest)
	elif a.has("join"):
		var addr := String(a["join"])
		var port := PORT
		if addr.contains(":"):
			port = int(addr.get_slice(":", 1))
			addr = addr.get_slice(":", 0)
		var err2: String = ls.join(addr, port)
		status = err2 if err2 != "" else "Verbinde mit %s …" % addr
		print("NETJOIN ", status)
		multiplayer.connected_to_server.connect(func():
			print("NETJOIN verbunden")
			ls._rpc_hello.rpc_id(1, {"faction": my_faction}))
	ls.guest_joined.connect(_on_hello)

func _on_guest(id: int) -> void:
	print("NETHOST Gast verbunden: ", id)

## Host: Gast hat sich gemeldet → Einstellungen festlegen und beiden schicken.
func _on_hello(peer_id: int, info: Dictionary) -> void:
	if not is_host:
		return
	guests.append([peer_id, String(info.get("faction", "red"))])
	var want := clampi(int(args.get("netplayers", "2")), 2, 8)      # Menschen
	var bots := clampi(int(args.get("netbots", "0")), 0, 8 - want)  # zusätzliche KI-Plätze
	print("NETHOST %d von %d Plätzen besetzt" % [guests.size() + 1, want])
	if guests.size() + 1 < want:
		return
	var facs: Array = [my_faction]
	var humans: Array = [0]
	for g in guests:
		humans.append(facs.size())
		facs.append(g[1])
	for k in bots:
		facs.append(["red", "shadow", "west"][k % 3])
	var seed_v := int(args.get("seed", str(randi() % 100000)))
	var base := {
		"faction": my_faction, "enemies": facs.size() - 1, "difficulty": int(args.get("difficulty", "1")), "spectate": false,
		"unit_cap": int(args.get("unitcap", str(Game.UNIT_CAP_DEFAULT))),
		"hour": float(args.get("hour", "9")), "daycycle": float(args.get("daycycle", "0")),
		"map": main_node.map_spec,
		"net": {"factions": facs, "humans": humans, "seed": seed_v, "ai": args.has("netai")},
	}
	Game.lockstep.start_all(base, guests.map(func(g): return g[0]))

## Gast: Einstellungen vom Host erhalten.
func _on_config(cfg: Dictionary) -> void:
	_start(cfg)

func _start(cfg: Dictionary) -> void:
	var net: Dictionary = cfg["net"]
	guests_total = (net["humans"] as Array).size()
	var ls = Game.lockstep
	ls.take_seats(net)
	print("NETSTART ich=%d seed=%d %s" % [ls.me, int(net["seed"]), str(net["factions"])])
	main_node.start_match(cfg)

# ---------------------------------------------------------------- Testablauf mit echten Spielerbefehlen

var _step := 0
var _gave_up := false
var guests_total := 0
var _sold := false

func _physics_process(_delta: float) -> void:
	# Test: --netsurrender=SEK lässt den letzten Menschen aufgeben, sein Rechner bleibt verbunden und rechnet weiter
	if args.has("netsurrender") and Game.running and not _gave_up and Game.time > float(args["netsurrender"]) and Game.human == guests_total - 1 and Game.human > 0:
		_gave_up = true
		Game.issue(["surrender"])
	if not args.has("netscript") or not Game.running or Game.players.is_empty():
		return
	var me: int = Game.human
	var f: String = Game.faction_of(me)
	var first_bld: String = f + ("_supply" if f == "shadow" else "_power")   # die Schattenfront hat kein Kraftwerk
	var mine_u: Array = Game.units.filter(func(u): return u.alive and u.owner_id == me)
	var mine_b: Array = Game.buildings.filter(func(b): return b.alive and b.owner_id == me)
	var t: float = Game.time
	if _step == 0 and t > 3.0:
		# Kraftwerk mit allen Bauarbeitern errichten
		var dz: Array = mine_u.filter(func(u): return u.def["role"] == "dozer")
		var c := _free_spot(first_bld, Game.players[me]["start"])
		if c != Vector2i(-1, -1):
			Game.issue(["place", first_bld, c, Game.nids(dz)])
			print("NETSCRIPT %d baut Kraftwerk bei %s" % [me, c])
		_step = 1
	elif _step == 1 and t > 8.0:
		var hq = _first(mine_b, "hq")
		if hq != null:
			Game.issue(["rally", Game.nid(hq), hq.position + Vector3(10, 0, 10)])
			Game.issue(["train", Game.nid(hq), Defs.dozer_of(f)])
			Game.issue(["train", Game.nid(hq), Defs.dozer_of(f)])
			Game.issue(["cancel", Game.nid(hq), 1])
		_step = 2
	elif _step == 2 and t > 30.0:
		var dz2: Array = mine_u.filter(func(u): return u.def["role"] == "dozer")
		var c2 := _free_spot(f + "_barracks", Game.players[me]["start"] + Vector3(-12, 0, 6))
		if c2 != Vector2i(-1, -1):
			Game.issue(["place", f + "_barracks", c2, Game.nids(dz2.slice(0, 1))])
			print("NETSCRIPT %d baut Kaserne bei %s" % [me, c2])
		_step = 3
	elif _step == 3 and t > 70.0:
		var bk = _first(mine_b, "barracks")
		if bk != null and bk.complete:
			for uid in bk.def["produces"].slice(0, 2):
				for k in 3:
					Game.issue(["train", Game.nid(bk), uid])
			print("NETSCRIPT %d bildet aus" % me)
		_step = 4
	elif _step == 4 and t > 120.0:
		var army: Array = mine_u.filter(func(u): return u.def["role"] == "combat")
		if not army.is_empty():
			var goal: Vector3 = Game.players[me]["start"].lerp(Vector3.ZERO, 0.5)
			var goals: Array = []
			for i in army.size():
				goals.append(goal + Vector3((i % 4) * 3.0, 0, (i / 4) * 3.0))
			Game.issue(["move", Game.nids(army), goals, true])
			print("NETSCRIPT %d marschiert mit %d" % [me, army.size()])
		_step = 5
	elif _step == 5 and t > 150.0:
		var army2: Array = mine_u.filter(func(u): return u.def["role"] == "combat")
		Game.issue(["stop", Game.nids(army2)])
		var enemy_hq = null
		for b in Game.buildings:
			if b.alive and b.owner_id != me and b.def["role"] == "hq":
				enemy_hq = b
		if enemy_hq != null and not army2.is_empty():
			Game.issue(["attack", Game.nids(army2), Game.nid(enemy_hq)])
			print("NETSCRIPT %d greift an" % me)
		_step = 6
	elif _step == 6 and t > 200.0 and not _sold:
		var pw = _first(mine_b, "supply" if f == "shadow" else "power")
		if pw != null:
			Game.issue(["sell", Game.nid(pw)])
			print("NETSCRIPT %d verkauft Kraftwerk" % me)
		_sold = true

func _first(arr: Array, role: String):
	for o in arr:
		if o.def["role"] == role:
			return o
	return null

func _free_spot(did: String, near: Vector3) -> Vector2i:
	var c0: Vector2i = Game.world_to_cell(near)
	for r in range(6, 26, 2):
		for k in 16:
			var a := k * TAU / 16.0
			var c := c0 + Vector2i(int(round(cos(a) * r)), int(round(sin(a) * r)))
			if Game.can_place(did, c, -1) == "":
				return c
	return Vector2i(-1, -1)
