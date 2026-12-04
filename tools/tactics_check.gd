extends SceneTree
## Prüft die Regeln aus scripts/tactics.gd mit Attrappen: Flanke, Höhe, Niederhalten.
## godot --headless --script res://tools/tactics_check.gd

const Tactics = preload("res://scripts/tactics.gd")

class Dummy:
	var is_unit = true
	var is_vehicle = false
	var flying = false
	var heading = 0.0
	var position = Vector3.ZERO
	var def = {"hero": false}
	var garrison = -1
	var hp = 100.0
	var max_hp = 100.0
	var suppress = 0.0
	var pinned = false
	var last_hit_t = -99.0

var fails := 0

func check(name: String, got: float, want: float) -> void:
	var ok := absf(got - want) < 0.001
	if not ok:
		fails += 1
	print("%s %s: %.3f (erwartet %.3f)" % ["OK  " if ok else "FEHL", name, got, want])

func _init() -> void:
	var tank := Dummy.new()
	tank.is_vehicle = true
	var shooter := Dummy.new()
	# heading 0 = Blick nach +z
	shooter.position = Vector3(0, 0, 20)
	check("Panzer von vorn", Tactics.position_mod(tank, shooter, "shell"), 1.0)
	shooter.position = Vector3(20, 0, 0)
	check("Panzer von der Seite", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_SIDE)
	shooter.position = Vector3(0, 0, -20)
	check("Panzer von hinten", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_REAR)
	check("Artillerie ohne Flanke", Tactics.position_mod(tank, shooter, "artillery"), 1.0)
	shooter.position = Vector3(0, 4, 20)
	check("Panzer von vorn, von oben", Tactics.position_mod(tank, shooter, "shell"), Tactics.HIGH)
	shooter.position = Vector3(0, -4, -20)
	check("Panzer von hinten, von unten", Tactics.position_mod(tank, shooter, "shell"), Tactics.FLANK_REAR * Tactics.LOW)
	var soldier := Dummy.new()
	shooter.position = Vector3(0, 0, -20)
	check("Infanterie ohne Flanke", Tactics.position_mod(soldier, shooter, "bullet"), 1.0)
	shooter.flying = true
	shooter.position = Vector3(0, 30, 0)
	check("Flieger ohne Höhenbonus", Tactics.position_mod(soldier, shooter, "bullet"), 1.0)
	check("ohne Angreifer", Tactics.position_mod(soldier, null, "bullet"), 1.0)

	Tactics.press(soldier, 20.0, "bullet")
	check("Druck nach 20 % Schaden", soldier.suppress, 0.5)
	check("noch nicht niedergehalten", float(soldier.pinned), 0.0)
	Tactics.press(soldier, 20.0, "bullet")
	check("niedergehalten nach 40 %", float(soldier.pinned), 1.0)
	Tactics.press(soldier, 50.0, "bullet")
	check("Druck gedeckelt", soldier.suppress, 1.5)
	var hero := Dummy.new()
	hero.def = {"hero": true}
	Tactics.press(hero, 90.0, "bullet")
	check("Held bleibt standhaft", hero.suppress, 0.0)
	var sapper := Dummy.new()
	Tactics.press(sapper, 90.0, "shell")
	check("Kanone hält nicht nieder", sapper.suppress, 0.0)
	print("TACTICS %s" % ("ok" if fails == 0 else "%d Fehler" % fails))
	quit(1 if fails else 0)
