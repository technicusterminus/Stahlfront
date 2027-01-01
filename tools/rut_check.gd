extends "res://tools/graphics_smoke.gd"
## --seed=41 --verify-motion. Sechs unabhängige Spuren auf dem Startplateau.
const Ruts = preload("res://scripts/track_ruts.gd")
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const DT := 1.0/60.0
var t
var base: Vector3
var owners := {}

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.time = 10.0
	game.spectator = true
	t = game.terrain
	var start: Vector2 = current_scene.starts_all[0]
	base = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	view(base,23.0,2.4,-30)
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,base).id
	var roads: PackedByteArray = t.road_cells.duplicate()
	var original: PackedFloat32Array = t.heights.duplicate()
	var biome: String = t.spec.get("biome","")
	t.road_cells.fill(0)
	for i in VEHICLES.size():
		_pass(VEHICLES[i],base+Vector3((i-2.5)*6.0,0,-8.0))
		await process_frame
	_exceptions()
	t.road_cells = roads
	t.spec.biome = biome
	check(t.heights==original,"Das grobe Höhenraster für Krater bleibt unverändert")
	_tiles()
	check(game.motion_errors==0,"C++ und Skript müssen identisch fahren")
	if current_scene.args.has("verify-motion"):
		check(game.motion_steps>1500,"Bewegungsvergleich aktiv")
	var saved: Dictionary = t.battle.ruts.capture()
	t.battle.advance(game.time+3600.0)
	check(t.battle.ruts.capture()==saved and not saved.is_empty(),"Spuren nach einer Stunde")
	print("SPUREN Modelle ",VEHICLES.size()," Kacheln ",saved.size()," Bewegung ",game.motion_steps," Differenzen ",game.motion_errors," Fehler ",errors)
	quit(1 if errors else 0)

func _drive(u,steps: int,speed: float) -> void:
	for tick in steps:
		game.time += DT
		game.refresh_unit_index(DT)
		u.want = Vector3.BACK*speed
		u._integrate(DT)
		u._animate(DT)

func _pass(id: String,pos: Vector3) -> void:
	game.rain = 0.0
	t.spec.biome = ""
	var u = game.spawn_unit(id,owners[id.get_slice("_",0)],pos)
	u.visible = true
	u.heading = 0
	var contact = u.model.field_drive.contact
	var gear = u.model.hull_motion._track
	_drive(u,18,4.0)
	check(is_zero_approx(contact.depth()),id+" trocken")
	game.rain = 1.0
	_drive(u,12,4.0)
	var first: float = contact.depth()
	_drive(u,114,4.0)
	var wet: float = contact.depth()
	check(first>0 and first<wet and wet>=0.12 and wet<=0.241,id+" allmähliche Setzung")
	check(is_equal_approx(u.body.position.y,-wet) and absf(u.speed_now-4.0)<0.001,id+" Boden und kein doppelter Regenabzug")
	var line := Vector2(pos.x,pos.z+3.0)
	for spring in gear.springs:
		var x: float = spring.x*u.body.scale.x
		var mark: Color = t.battle.ruts.sample(line+Vector2(x,0))
		check(mark.r>0.42 and mark.g>0.18,id+" linke und rechte Spur auf Kettenhöhe "+str(mark))
		check(is_equal_approx(spring.sink.x,wet),id+" Federn gleichen die Setzung nicht aus")
	check(t.battle.ruts.sample(line).r==0.0,id+" Mittelstreifen")
	var state: Dictionary = contact.snapshot()
	var copy = load("res://scripts/track_contact.gd").new(u.def.model)
	copy.restore(state)
	check(copy.snapshot()==state,id+" Bodenkontakt im Spielstand")
	copy.restore({})
	check(copy.depth()==0.0,id+" älterer Spielstand")
	game.rain = 0.0
	t.spec.biome = "marsh"
	_drive(u,66,4.0)
	var marsh: float = contact.depth()
	check(marsh>0.04 and marsh<wet and u.speed_now<3.96,id+" Rollwiderstand im Sumpf")
	var slow: float = u.speed_now
	t.road_cells.fill(1)
	game.rain = 1.0
	_drive(u,58,4.0)
	check(contact.depth()<0.001 and absf(u.speed_now-4.0)<0.001,id+" befestigte Straße")
	var paved: Dictionary = t.battle.ruts.capture()
	_drive(u,24,4.0)
	check(t.battle.ruts.capture()==paved,id+" kein Einfräsen auf der Straße")
	print("BODEN ",id," Regen ",wet," Moor ",marsh," Tempo ",slow," Straße ",contact.depth())
	t.road_cells.fill(0)
	game.remove_object(u)
	u.queue_free()

func _exceptions() -> void:
	var u = game.spawn_unit("west_tank",owners.west,base+Vector3(0,0,9))
	var contact = u.model.field_drive.contact
	var gear = u.model.hull_motion._track
	var roads: PackedByteArray = t.road_cells
	var center: Vector2i = game.world_to_cell(u.position)
	for row in range(center.y-3,center.y+4):
		roads[row*game.GRID+center.x-1] = 1
	u.heading = 0
	u.visible = false
	var before: Dictionary = t.battle.ruts.capture()
	_drive(u,90,0.0)
	check(contact.sink.x==0 and contact.sink.z>0.16 and u.global_basis.y.x>0.04,"Eine Kette auf dem Straßenrand")
	roads.fill(0)
	_drive(u,48,3.8)
	check(contact.depth()>0.17 and t.battle.ruts.capture()==before,"Verdeckter Panzer verrät sich nicht")
	u.visible = true
	game.spectator = false
	game.fog_vis.fill(0)
	_drive(u,24,3.8)
	check(t.battle.ruts.capture()==before,"Keine Spur durch den Kriegsnebel")
	game.spectator = true
	gear.set_damage(2,0)
	_drive(u,62,3.8)
	var p: Vector2 = contact._previous[1]
	check(not contact._previous[0].is_finite() and p.is_finite(),"Gerissene Kette")
	check(t.battle.ruts.sample(p-Vector2(0,0.6)).r>0.45,"Intakte Kette")
	check(t.battle.ruts.sample(p-Vector2(2.612,0.6)).r==0.0,"Fehlende Kette ohne Spur")
	var water := Vector3.ZERO
	for z in range(-100,101,4):
		if t.height_at(10,z)<t.WATER_Y:
			water = Vector3(10,0,z)
			break
	check(water!=Vector3.ZERO and contact._pressure(water,"marsh")==0,"Wasser")
	check(contact.snow_cover(9,"alpine")>0.95 and contact.wetness(0.0,0.0,"")>0.8,"Schnee und Ufer")
	game.remove_object(u)
	u.queue_free()

func _tiles() -> void:
	for size in [256,448,640]:
		var map := Ruts.new()
		map.setup(size)
		var border: float = 48.0-size*0.5
		var p := Vector2(border,border)
		map.stroke(p-Vector2.ONE*0.42,p+Vector2.ONE*0.42,0.65,0.2,0.6)
		var data := map.capture()
		check(data.size()==4 and Ruts.valid(data,size),"Vier Kacheln am Eck")
		var limit: int = map._span
		for i in 2:
			var a: Color = map._tiles[0].get_pixel(limit+i,limit)
			var b: Color = map._tiles[1].get_pixel(i,limit)
			check(a==b and a.r>0.2,"Nahtloser Übergang")
		map.restore(data)
		check(map.capture()==data,"Unveränderte Kacheldaten")
		for i in 500:
			map.stroke(p-Vector2.ONE*0.42,p+Vector2.ONE*0.42,0.65,0.2,0.6)
		check(map.capture()==data,"Kein Wachstum durch wiederholte Überfahrten")
