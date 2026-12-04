extends RefCounted
## Taktische Lage beim Treffer: Flanke, Höhe, Niederhalten. Läuft in der Spiellogik (Game.apply_damage) ohne Zufall,
## damit Mehrspieler und Wiederholungen gleich rechnen.
##   Flanke        Fahrzeuge nehmen von der Seite 15 %, von hinten 35 % mehr Schaden (direktes Feuer, keine Flächenwaffen).
##   Höhe          Bodentruppen, die mindestens 2,5 m höher stehen, treffen 15 % härter; von unten 10 % schwächer.
##   Niederhalten  Infanterie unter Gewehr-, MG-, Flammen- oder Artilleriefeuer duckt sich, wenn der Druck groß wird:
##                 40 % langsamer und 40 % längere Feuerpause, bis das Feuer nachlässt. Helden und Truppen in Häusern
##                 sind ausgenommen.

const FLANK_SIDE := 1.15
const FLANK_REAR := 1.35
const HIGH := 1.15
const LOW := 0.9
const HEIGHT_STEP := 2.5
const AREA := ["artillery", "bomb", "toxin", "demolition"]
const SUPPRESSING := ["bullet", "gatling", "flame", "artillery"]
const PIN_SLOW := 0.6        # Tempo niedergehalten
const PIN_FIRE := 1.4        # Feuerpause niedergehalten
const PIN_GAIN := 2.5        # Druck je Anteil verlorener Lebenspunkte
const PIN_DECAY := 0.35      # Abbau je Sekunde ohne Treffer

## Testschalter --notactics schaltet alle drei Regeln ab (Balance-Vergleich, wie --nooutposts).
static var off := OS.get_cmdline_user_args().has("--notactics")
static var ai_faces_threats := true

## Schadensfaktor aus Flanke und Höhe.
static func position_mod(t, attacker, wtype: String) -> float:
	# Tote Schützen zählen nicht: ihr Aufräumen hängt an der Darstellung und darf das Ergebnis nicht ändern.
	if off or attacker == null or not is_instance_valid(attacker) or not attacker.is_unit or not t.is_unit or attacker.hp <= 0.0:
		return 1.0
	var f := 1.0
	if not t.flying and not attacker.flying:
		var dy: float = attacker.position.y - t.position.y
		if dy >= HEIGHT_STEP:
			f *= HIGH
		elif dy <= -HEIGHT_STEP:
			f *= LOW
	if t.is_vehicle and not t.flying and not AREA.has(wtype):
		var to := Vector3(attacker.position.x - t.position.x, 0, attacker.position.z - t.position.z)
		if to.length() > 0.5:
			var fwd := Vector3(sin(t.heading), 0, cos(t.heading))
			var d := fwd.dot(to.normalized())
			if d < -0.5:
				f *= FLANK_REAR
			elif d < 0.5:
				f *= FLANK_SIDE
	return f

## Druck auf Infanterie nach einem Treffer (dmg = tatsächlicher Schaden).
static func press(t, dmg: float, wtype: String) -> void:
	if off or not t.is_unit or t.is_vehicle or t.flying or t.def.get("hero", false) or t.garrison >= 0 or not SUPPRESSING.has(wtype):
		return
	t.suppress = minf(1.5, t.suppress + dmg / maxf(t.max_hp, 1.0) * PIN_GAIN)
	if t.suppress >= 1.0 and not t.pinned:
		t.pinned = true

## Je Takt aus unit.gd: Druck baut sich ab, wenn eine Weile kein Treffer kam.
static func relax(t, delta: float, now: float) -> void:
	if t.suppress <= 0.0:
		return
	if now - float(t.last_hit_t) > 1.5:
		t.suppress = maxf(0.0, t.suppress - PIN_DECAY * delta)
	if t.pinned and t.suppress < 0.4:
		t.pinned = false
