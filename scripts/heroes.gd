extends RefCounted
## Spielbare Helden: je Fraktion eine Figur aus der Rahmenhandlung (docs/story/), einmalig, aus der Kaserne.
## Jeder Held hat eine aktive Fähigkeit (Taste D, dann Ziel anklicken) mit Abklingzeit und eigene Sprachzeilen.
##   Mira Tanaka (Westbund)        Kopfschuss: Infanterie fällt sofort, Fahrzeuge nehmen schweren Schaden
##   Dmitri „Funke“ Karpow (Rot)    Sprengladung an Gebäude oder Fahrzeug, zündet nach 5 s; repariert Fahrzeuge in der Nähe
##   Asha Karim (Schattenfront)     Überzeugen: ein feindliches Fahrzeug wechselt nach kurzem Zureden die Seite
## Ist das Ziel zu weit weg, läuft der Held hin und setzt die Fähigkeit selbst ein, sobald er nah genug ist.
## Die Zeilen in LINES sind so geschrieben, dass tools/audio/make_lines.py sie findet (radio(...)) und vertont.

const FX = preload("res://scripts/fx.gd")
const C_MIRA := Color(0.85, 0.8, 1.0)
const C_FUNKE := Color(1.0, 0.85, 0.45)
const C_ASHA := Color(0.75, 0.95, 0.7)
const CAST := {"mira": "west_hero", "funke": "red_hero", "asha": "shadow_hero"}
const PORTRAITS := {"west_hero": "p_mira", "red_hero": "p_funke", "shadow_hero": "p_asha"}

static func character_for(d: Dictionary, story_tag: String) -> String:
	if d.hero:
		return d.id
	var character: String = CAST.get(story_tag, "")
	if character == String(d.faction) + "_hero" and d.model == "inf":
		return character
	return ""

const ABILITY := {
	"headshot": {"name": "Kopfschuss", "key": "D", "cooldown": 18.0, "range": 40.0,
		"desc": "Ein gezielter Schuss: Infanterie fällt sofort, leichte Fahrzeuge verlieren 320, schwere 200 Trefferpunkte."},
	"charge": {"name": "Sprengladung", "key": "D", "cooldown": 30.0, "range": 4.5,
		"desc": "Funke legt eine Ladung an ein Gebäude oder Fahrzeug. Nach 5 s: 1400 Schaden am Ziel und Druckwelle ringsum."},
	"persuade": {"name": "Überzeugen", "key": "D", "cooldown": 60.0, "range": 14.0,
		"desc": "Asha redet 3 s auf die Besatzung eines feindlichen Fahrzeugs ein. Danach kämpft es für die Schattenfront. Nicht bei Helden und Flugzeugen."},
}

static func radio(who: String, _col: Color, text: String) -> Array:
	return [who, text]

static func lines() -> Dictionary:
	return {
		"west_hero": {"who": "Mira Tanaka",
			"select": [radio("Mira Tanaka", C_MIRA, "Tanaka."), radio("Mira Tanaka", C_MIRA, "Ich sehe es."), radio("Mira Tanaka", C_MIRA, "Sprich.")],
			"move": [radio("Mira Tanaka", C_MIRA, "Unterwegs."), radio("Mira Tanaka", C_MIRA, "Ich nehme die Dächer.")],
			"attack": [radio("Mira Tanaka", C_MIRA, "Im Visier."), radio("Mira Tanaka", C_MIRA, "Ein Schuss reicht.")],
			"ability": [radio("Mira Tanaka", C_MIRA, "Atmen. Schießen."), radio("Mira Tanaka", C_MIRA, "Ziel erfasst.")],
			"ready": radio("Mira Tanaka", C_MIRA, "Tanaka meldet sich. Gebt mir eine Richtung.")},
		"red_hero": {"who": "Dmitri Karpow",
			"select": [radio("Dmitri Karpow", C_FUNKE, "Funke hier, Chef!"), radio("Dmitri Karpow", C_FUNKE, "Was brennt heute?"), radio("Dmitri Karpow", C_FUNKE, "Zange und Feuer, beides bereit.")],
			"move": [radio("Dmitri Karpow", C_FUNKE, "Bin schon weg!"), radio("Dmitri Karpow", C_FUNKE, "Niemand geht allein!")],
			"attack": [radio("Dmitri Karpow", C_FUNKE, "Dann wird es warm!"), radio("Dmitri Karpow", C_FUNKE, "Ich mach ihnen Feuer unterm Hintern!")],
			"ability": [radio("Dmitri Karpow", C_FUNKE, "Ladung sitzt. Alle zurück!"), radio("Dmitri Karpow", C_FUNKE, "Fünf Sekunden, dann ist da ein Loch!")],
			"ready": radio("Dmitri Karpow", C_FUNKE, "Funke ist da! Wo soll ich anpacken?")},
		"shadow_hero": {"who": "Asha Karim",
			"select": [radio("Asha Karim", C_ASHA, "Ich höre."), radio("Asha Karim", C_ASHA, "Die Runde wartet."), radio("Asha Karim", C_ASHA, "Wohin?")],
			"move": [radio("Asha Karim", C_ASHA, "Leise."), radio("Asha Karim", C_ASHA, "Ich gehe vor.")],
			"attack": [radio("Asha Karim", C_ASHA, "Wenn es sein muss."), radio("Asha Karim", C_ASHA, "Nebel zuerst, Kugeln zuletzt.")],
			"ability": [radio("Asha Karim", C_ASHA, "Steigt aus. Oder setzt euch zu uns."), radio("Asha Karim", C_ASHA, "Ihr müsst nicht für sie sterben.")],
			"ready": radio("Asha Karim", C_ASHA, "Asha ist hier. Wir sind viele Fehler, und wir sitzen zusammen.")},
	}

## Testläufe (--verbose, --duel=…) protokollieren jeden Fähigkeitseinsatz.
static func _log_on() -> bool:
	for x in OS.get_cmdline_user_args():
		if x == "--verbose" or x.begins_with("--duel="):
			return true
	return false

static func is_hero(u) -> bool:
	return u != null and is_instance_valid(u) and bool(u.def.get("hero", false))

static func ability_of(u) -> Dictionary:
	if not is_hero(u):
		return {}
	var id: String = u.def.get("ability", "")
	return ABILITY.get(id, {})

## Restliche Abklingzeit in Sekunden (0 = bereit).
static func cooldown_left(u) -> float:
	return maxf(0.0, float(u.ability_ready_t) - Game.time)

## Taugt dieses Ziel für die Fähigkeit? Leerer Text = ja, sonst der Grund.
static func why_not(u, t) -> String:
	if not is_hero(u) or not u.alive:
		return "Kein Held ausgewählt"
	if cooldown_left(u) > 0.0:
		return "Noch %d s bis zum nächsten Einsatz" % int(ceil(cooldown_left(u)))
	if t == null or not is_instance_valid(t) or not t.alive or not Game.enemies(u.owner_id, t.owner_id):
		return "Feindliches Ziel anklicken"
	match String(u.def["ability"]):
		"headshot":
			if not t.is_unit:
				return "Nur Einheiten"
			if t.flying:
				return "Keine Flugzeuge"
		"charge":
			if t.is_unit and (t.flying or not t.is_vehicle):
				return "Nur Gebäude und Bodenfahrzeuge"
		"persuade":
			if not t.is_unit or not t.is_vehicle or t.flying:
				return "Nur feindliche Bodenfahrzeuge und Schiffe"
			if is_hero(t):
				return "Helden lassen sich nicht überzeugen"
	if t.is_unit and not t.detectable_from(u.position):
		return "Ziel ist getarnt"
	return ""

## Befehl vom Spieler oder der KI: Fähigkeit auf ein Ziel. Liefert leeren Text bei Erfolg, sonst den Grund.
static func order(u, t) -> String:
	var why := why_not(u, t)
	if why != "":
		return why
	u.ability_target = t
	u.ability_state = "approach"
	return ""

## Jede Physik-Runde aus unit.gd: Anlauf, Einsatz, Kanalisieren, Zünder, passive Wirkung.
static func tick(u, delta: float) -> void:
	_passive(u, delta)
	match String(u.ability_state):
		"approach":
			var t = u.ability_target
			if why_not(u, t) != "":
				u.ability_state = ""
				return
			var rng: float = float(ability_of(u)["range"])
			var d: float = Game.flat_dist(u.position, t.position) - (t.radius if t.is_building else 0.0)
			if d > rng:
				if u.order != "move" or Game.flat_dist(u.dest, t.position) > 3.0:
					u.cmd_move(t.position)
				return
			u.cmd_move(u.position)
			_fire(u, t)
		"channel":
			# Asha redet: bleibt sie stehen und das Ziel in Reichweite, läuft es über
			var t = u.ability_target
			if t == null or not is_instance_valid(t) or not t.alive or Game.flat_dist(u.position, t.position) > float(ability_of(u)["range"]) + 4.0:
				u.ability_state = ""
				return
			if Game.time >= float(u.ability_t):
				u.ability_state = ""
				_convert(t, u.owner_id)

static func _say(u, kind: String) -> void:
	var l: Dictionary = lines().get(u.def["id"], {})
	if not l.has(kind):
		return
	var pick = l[kind]
	if pick is Array and not pick.is_empty() and pick[0] is Array:
		pick = pick[randi() % pick.size()]
	if u.owner_id == Game.human or Game.is_visible_cell(u.position):
		Audio.hero_line(String(pick[1]), u.position)

static func _fire(u, t) -> void:
	var a: Dictionary = ability_of(u)
	u.ability_ready_t = Game.time + float(a["cooldown"])
	_say(u, "ability")
	if _log_on():
		print("HELD ", u.def["id"], " setzt ", a["name"], " ein gegen ", t.def["id"], " bei t=", int(Game.time))
	match String(u.def["ability"]):
		"headshot":
			var from: Vector3 = u.muzzle_pos()
			FX.muzzle(from, Color(1, 0.9, 0.6), 1.2)
			FX.tracer(from, t.aim_point(), Color(1.0, 0.95, 0.7))
			Audio.at("shot_shell", from, 0.7)
			var dmg := 9999.0 if t.def["armor"] == "inf" else (320.0 if t.def["armor"] == "light" else 200.0)
			t.take_damage(dmg, u.owner_id, u)
			u.ability_state = ""
		"charge":
			var pos: Vector3 = t.position
			FX.weld(pos + Vector3(0, 1.0, 0))
			Game.notify_player(t.owner_id, "Sprengladung an %s!" % t.def["name"], Color(1, 0.5, 0.3))
			u.ability_state = ""
			Game.lockstep.after(5.0, &"_charge_hit", [Game.nid(t), pos, u.owner_id])
		"persuade":
			u.ability_state = "channel"
			u.ability_t = Game.time + 3.0
			FX.sparkle(t.position + Vector3(0, 2.5, 0), Color(0.75, 0.95, 0.7))
			Game.notify_player(t.owner_id, "Asha Karim redet auf die Besatzung von %s ein!" % t.def["name"], Color(1, 0.6, 0.4))

## Fahrzeug wechselt die Seite: gleiche Truppe, gleicher Zustand, neue Farbe.
static func _convert(t, pid: int) -> void:
	var old: int = t.owner_id
	var frac: float = t.hp / maxf(t.max_hp, 1.0)
	var pos: Vector3 = t.position
	var heading: float = t.heading
	var id: String = t.def["id"]
	t.alive = false
	t.set_selected(false)
	Game.remove_object(t)
	t.queue_free()
	var n = Game.spawn_unit(id, pid, pos)
	n.heading = heading
	n.hp = n.max_hp * frac
	FX.sparkle(pos + Vector3(0, 2.5, 0), Color(0.75, 0.95, 0.7))
	Game.notify_player(old, "%s ist zur Schattenfront übergelaufen!" % n.def["name"], Color(1, 0.45, 0.35))
	Game.notify_player(pid, "%s kämpft jetzt für uns." % n.def["name"], Color(0.7, 1.0, 0.6))
	Game.players[old]["losses"] += 1
	if _log_on():
		print("HELD Überlaufen: %s von P%d zu P%d" % [id, old, pid])

static func _passive(u, delta: float) -> void:
	# Funke repariert eigene Bodenfahrzeuge im Umkreis von 10 m (12 TP je Sekunde, nicht im Gefecht)
	if u.def["ability"] == "charge" and Game.time - float(u.last_hit_t) > 3.0:
		for o in Game.units_near(u.position, 10.0):
			if o != u and o.owner_id == u.owner_id and o.alive and o.is_vehicle and not o.flying and o.hp < o.max_hp:
				o.hp = minf(o.max_hp, o.hp + 12.0 * delta)
				if randf() < delta * 0.8:
					FX.weld(o.aim_point())

## KI: Fähigkeit einsetzen, wenn sich ein gutes Ziel bietet.
static func ai_use(u) -> void:
	if cooldown_left(u) > 0.0 or u.ability_state != "":
		return
	var best = null
	var best_s := -1e9
	var r: float = 40.0 if u.def["ability"] == "headshot" else 26.0
	for o in Game.units_near(u.position, r):
		if why_not(u, o) != "":
			continue
		var s: float = float(o.def["cost"]) - Game.flat_dist(u.position, o.position) * 8.0
		if s > best_s:
			best_s = s
			best = o
	if u.def["ability"] == "charge":
		for b in Game.buildings:
			if b.alive and Game.flat_dist(u.position, b.position) < r and why_not(u, b) == "":
				var s: float = float(b.def["cost"]) * 0.8 - Game.flat_dist(u.position, b.position) * 8.0
				if s > best_s:
					best_s = s
					best = b
	if best != null:
		order(u, best)
