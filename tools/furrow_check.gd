extends "res://tools/rut_check.gd"
## Echte Durchfahrten, zunächst über unberührtes Gelände, dann dieselbe Spur.
var field

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.time = 10.0
	game.spectator = true
	game.rain = 0.94
	game.set_rain(game.rain)
	t = game.terrain
	field = t.furrows
	var p: Vector2 = current_scene.starts_all[0]
	base = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	view(base,28.0,2.1,-28)
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,base).id
	var road: PackedByteArray = t.road_cells.duplicate()
	t.road_cells.fill(0)
	for i in VEHICLES.size():
		var at := base+Vector3((i-2.5)*6.0,0,-8)
		_pair(VEHICLES[i],at)
		await process_frame
	_wheels()
	_limits()
	_drainage()
	_speed_limit()
	t.road_cells = road
	t.battle.advance(game.time+1.0)
	if DisplayServer.get_name()!="headless":
		await process_frame
		check(field.surface._grid.subdivide_width==63 and field.surface._active!=null,"Feines Geländenetz")
		check(t.mat.get_shader_parameter("furrow_map")==field.shown._texture,"Furchen mit Gelände verbunden")
	if current_scene.args.has("verify-motion"):
		check(game.motion_steps>2200,"C++ aktiv")
	check(game.motion_errors==0,"C++ und Skript müssen identisch fahren")
	print("FURCHEN 6 Paare, Lkw, Wasser und Kartenränder, Bewegung ",game.motion_steps," Differenzen ",game.motion_errors," Fehler ",errors)
	quit(1 if errors else 0)

func _spawn(id: String,pos: Vector3):
	var u = game.spawn_unit(id,owners[id.get_slice("_",0)],pos)
	u.visible = true
	u.heading = 0
	u.rotation.y = 0
	return u

func _remove(u) -> void:
	game.remove_object(u)
	u.queue_free()

func _wait(seconds: float,rain: float) -> void:
	game.time += seconds
	game.rain = rain
	game.set_rain(rain)
	game.refresh_unit_index(DT)

func _pair(id: String,pos: Vector3) -> void:
	var lead = _spawn(id,pos)
	var gear = lead.model.hull_motion._track
	var x: float = pos.x+gear.springs[0].x*lead.body.scale.x
	var z := pos.z+3.0
	_drive(lead,210,4.2)
	var distance: float = lead.position.z-pos.z
	var first: float = -lead.body.position.y
	var dry: Vector2 = field.sample(x,z)
	check(distance>14.45 and dry.x>0.065 and dry.y<0.021,id+" erste Fahrt "+str(dry))
	check(field.sample(pos.x,z)==Vector2.ZERO,id+" unversehrter Mittelstreifen")
	_remove(lead)
	_wait(28.8,0.94)
	var full: Vector2 = field.sample(x,z)
	check(is_equal_approx(full.x,dry.x) and full.y>dry.y+0.006 and full.y<=full.x,id+" Regenwasser "+str(full))
	var second = _spawn(id,pos)
	_drive(second,128,4.2)
	var speed: float = second.speed_now
	var drop: float = -second.body.position.y
	check(speed<4.02 and drop>first+0.012,id+" Folgefahrzeug reagiert")
	_drive(second,82,4.2)
	var deeper: Vector2 = field.sample(x,z)
	check(deeper.x>dry.x and deeper.y<full.y,id+" Vertiefung und Verdrängung "+str(deeper))
	check(second.position.z-pos.z<distance-0.8,id+" weniger Strecke in gleicher Zeit")
	print("FOLGE ",id," Tiefe ",dry.x," Wasser ",full.y," danach ",deeper," Wanne ",first," -> ",drop," Tempo ",speed)
	_remove(second)
	_wait(140.0,0.0)
	var empty: Vector2 = field.sample(x,z)
	check(is_equal_approx(empty.x,deeper.x) and empty.y<0.007,id+" nach Trockenphase")
	_wait(22.0,0.94)

func _wheels() -> void:
	var at := base+Vector3(0,0,10)
	var truck = _spawn("west_harv",at)
	var x: float = at.x+truck.radius*0.5
	var saved: Dictionary = field.shown.capture()
	var state: int = game.rng.state
	field.cut(t,Vector2(x,at.z-1),Vector2(x,at.z+5),0.7,0.20,false)
	_wait(28,1.0)
	# Der Pegel in sichtbaren Rillen ändert sich weiterhin. Das Tiefenprofil
	# darf sich durch eine verdeckte Fahrt auf keiner Kachel verändern.
	var unchanged := true
	for index in field.shown._tiles:
		var data: PackedByteArray = field.shown._tiles[index].get_data()
		var previous: PackedByteArray = saved.get(index,PackedByteArray())
		for i in range(0,data.size(),4):
			if data[i]!=(previous[i] if not previous.is_empty() else 0):
				unchanged = false
				break
	check(unchanged and field.shown.sample(Vector2(x,at.z)).g8==0,"Verdeckte Spur bleibt unsichtbar")
	_drive(truck,40,4.2)
	check(truck.speed_now<4.04 and truck.body.position.y<-0.035 and truck.global_basis.y.x>0.02,"Lkw mit zwei Rädern in der Furche")
	check(state==game.rng.state,"Kein Simulationszufall")
	print("LKW ",truck.speed_now," Absenkung ",truck.body.position.y," Seitenneigung ",truck.global_basis.y.x)
	_remove(truck)

func _limits() -> void:
	var at := base+Vector3(9,0,10)
	var p := Vector2(at.x,at.z)
	var before: Dictionary = field.field.capture()
	t.road_cells.fill(1)
	field.cut(t,p,p+Vector2.DOWN,0.9,0.18,true)
	t.road_cells.fill(0)
	field.cut(t,p,p+Vector2.DOWN,0.9,0.0,true)
	check(before==field.field.capture(),"Asphalt und trockene Fahrt erzeugen keine Mulde")
	for i in 12:
		_wait(3,0.94)
		field.cut(t,p,p+Vector2.DOWN,0.9,0.22,true)
	var bottom: Vector2 = field.sample(p.x,p.y+0.5)
	check(bottom.x>0.28 and bottom.x<0.301,"Begrenzte Tiefe")
	var boundary := 48.0-float(game.HALF)
	field.cut(t,Vector2(boundary-1.0,p.y),Vector2(boundary+1.0,p.y),0.66,0.22,true)
	var a: Vector2 = field.sample(boundary-0.0001,p.y)
	var b: Vector2 = field.sample(boundary+0.0001,p.y)
	check(a.x>0.1 and a.distance_to(b)<0.001,"Naht zwischen Texturen")
	var cfg: Dictionary = field.capture()
	check(field.valid(cfg,t.SIZE) and field.valid({},t.SIZE),"Gespeicherte Daten")
	cfg.bed = {0:PackedByteArray([1])}
	check(not field.valid(cfg,t.SIZE),"Defekte Tiefendaten ablehnen")

func _drainage() -> void:
	var at := base+Vector3(-11,0,10)
	var p := Vector2(at.x,at.z)
	var original: PackedFloat32Array = t.heights.duplicate()
	for z in range(-2,4):
		for x in range(-2,3):
			var j := int((at.z+game.HALF+z)*t.N+at.x+game.HALF+x)
			t.heights[j] = at.y+0.5*x
	field.cut(t,p,p+Vector2.DOWN,0.82,0.19,true)
	_wait(30,1.0)
	var slope: Vector2 = field.sample(at.x,at.z+0.5)
	check(slope.x>0.11 and slope.y==0.0,"Hang entwässert")
	t.heights = original

func _speed_limit() -> void:
	var at := base+Vector3(-4,0,10)
	var u = _spawn("west_tank",at)
	for i in 3:
		for spring in u.model.hull_motion._track.springs:
			var line := Vector2(at.x+spring.x,at.z)
			field.cut(t,line-Vector2.DOWN,line+Vector2.DOWN,0.94,0.30,true)
		_wait(30.0,1.0)
	# Frisch beendeter Regen, noch stehendes Wasser und voll eingesunken.
	game.rain = 0.0
	u.model.field_drive.contact.sink = Vector4.ONE*0.30
	u.want = Vector3.BACK*4.0
	u._slope()
	check(is_equal_approx(u.want.length(),2.6),"Schlamm und Wasser bremsen zusammen höchstens um 35 Prozent")
	_remove(u)
