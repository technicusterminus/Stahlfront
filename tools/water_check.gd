extends "res://tools/furrow_check.gd"
## Gefälle, Überlauf zwischen Mulden, Trockenheit, Speicherung und Bugwellen.
const Water = preload("res://scripts/surface_water.gd")
var Field: GDScript

func _run() -> void:
	# Ohne Renderloop endet der Versuch direkt nach dem ersten Menübild.
	# Kein Musikstück erst beim Beenden asynchron starten.
	if DisplayServer.get_name()=="headless":
		root.get_node("Music").set_process(false)
	_hydraulics()
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.time = 10.0
	game.spectator = true
	t = game.terrain
	field = t.furrows
	Field = field.get_script()
	var p: Vector2 = current_scene.starts_all[0]
	base = game.cell_center(game.world_to_cell(Vector3(p.x,0,p.y)))
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,base).id
	var road: PackedByteArray = t.road_cells.duplicate()
	t.road_cells.fill(0)
	_flow()
	_legacy()
	_pool()
	_drive_through()
	t.road_cells = road
	t.battle.advance(game.time+1)
	await process_frame
	if DisplayServer.get_name()!="headless":
		check(field.shown._texture!=null,"Wasserkarte geladen")
		var fx = game.fx_root.get_node_or_null("WheelSpray")
		check(fx!=null,"Tropfen sichtbar")
		if fx!=null:
			_drops(fx)
	if current_scene.args.has("verify-motion"):
		check(game.motion_steps>=6*95,"Bewegungsvergleich aktiv")
	check(game.motion_errors==0,"C++ und Skript identisch")
	print("WASSER Bewegung ",game.motion_steps," Differenzen ",game.motion_errors," Fehler ",errors)
	quit(1 if errors else 0)

func _amount(w: Water) -> int:
	var n := 0
	for c in w.cells:
		check(c.water>=0 and c.water<=Water.MAX_WATER,"Pegel im Intervall")
		n += c.water
	return n

func _hydraulics() -> void:
	var w := Water.new()
	w.width = 64
	var high := w.bed(4,4,0.0,17000)
	var wall := w.bed(5,4,0.25,0)
	var low := w.bed(6,4,-0.05,15000)
	high.water = 16000
	w.volume = high.water
	for i in 12:
		w.step(0.0,false)
	check(wall.water==0 and low.water==0 and high.water==16000,"Geschlossener Damm")
	w.bed(5,4,0.0,12000)
	for i in 32:
		w.step(0.0,false)
		check(_amount(w)==16000,"Exakte Bilanz")
	check(absi(high.bottom+high.water-low.bottom-low.water)<=2,"Ruhespiegel trotz Höhenunterschied")
	check(low.water>high.water and high.water>0,"Tieferes Becken hält mehr")
	var side := w.bed(63,5,0.0,0)
	var next := w.bed(0,6,-1.0,0)
	side.water = 5000
	w.volume += 5000
	for i in 8:
		w.step(0.0,false)
	check(next.water==0,"Kein Überlauf am Kartenrand")
	print("DAMM nach Öffnung ",high.water," + ",wall.water," + ",low.water," = ",_amount(w)-5000," Einheiten")
	for sign_z in [-1,1]:
		var stream := Water.new()
		stream.width = 64
		for i in 19:
			stream.bed(3,27+i*sign_z,1.0-i*0.022,23000)
		stream.cells[0].water = 28000
		stream.volume = 28000
		stream.step(0.0,false)
		check(stream.cells[3].water==0,"Begrenzte Ausbreitung")
		for i in 80:
			stream.step(0.0,false)
		# Das Wasser staut sich am Ende über mehrere Zellen zurück.
		check(stream.cells[-1].water>9000 and stream.cells[-6].water==0 and _amount(stream)==28000,"Abfluss in beide Richtungen")

func _flow() -> void:
	var p := Vector2(48.0-game.HALF,base.z)
	var h: PackedFloat32Array = t.heights.duplicate()
	for z in range(-4,5):
		for x in range(-6,7):
			var k := int((p.y+game.HALF+z)*t.N+p.x+game.HALF+x)
			t.heights[k] = base.y-0.058*x
	var a := p-Vector2(2.5,0)
	var b := p+Vector2(2.5,0)
	field.cut(t,a-Vector2(0,0.6),a+Vector2(0,0.6),2.2,0.25,true)
	_wait(30.0,1.0)
	var top: Vector2 = field.sample(a.x,a.y)
	field.cut(t,b-Vector2(0,0.5),b+Vector2(0,0.5),1.2,0.14,true)
	_wait(1.0,0.0)
	check(field.sample(b.x,b.y).y==0.0,"Getrennte Mulde bleibt trocken")
	field.cut(t,a,b,0.67,0.16,true)
	_wait(1.03,0.0)
	var state: Dictionary = field.capture()
	check(Field.valid(state,t.SIZE),"Strömung speicherbar")
	var copy = Field.new()
	copy.setup(t.SIZE)
	copy.restore(t,state)
	var split = Field.new()
	split.setup(t.SIZE)
	split.restore(t,state)
	for tick in 80:
		split.advance(state.time+(tick+1)*0.1,0.0)
	copy.advance(state.time+8.0,0.0)
	_wait(8.0,0.0)
	check(copy.water.capture().values==field.water.capture().values and copy.field.capture()==field.field.capture(),"Fortsetzung nach dem Laden")
	check(split.water.capture().values==copy.water.capture().values,"Unabhängig von der Bildrate")
	state.water.values[1] = -1
	check(not Field.valid(state,t.SIZE),"Negatives Wasser abgelehnt")
	var end: Vector2 = field.sample(b.x,b.y)
	check(end.y>0.008 and top.y>field.sample(a.x,a.y).y,"Wasser fließt ohne Regen über die Kachelgrenze")
	check(field.sample(p.x-0.0001,p.y).distance_to(field.sample(p.x+0.0001,p.y))<0.001,"Wasser ohne Texturnaht")
	print("GEFÄLLE oben ",top.y," -> ",field.sample(a.x,a.y).y," unten 0 -> ",end.y," Meter")
	t.heights = h
	_wait(140,0.0)
	check(field.water.volume==0,"Abtrocknen")

func _legacy() -> void:
	var bed = Field.new()
	bed.setup(t.SIZE)
	var x := 32
	var y := 26
	var old := Color8(204,204,0,0)
	bed._store(bed.field,x,y,old)
	bed._store(bed.shown,x,y,old)
	var data: Dictionary = bed.capture()
	data.erase("water")
	data.time = 50.0
	data.wet = 1.0
	var copy = Field.new()
	copy.setup(t.SIZE)
	copy.restore(t,data)
	var p := Vector2((x+0.5)/4-game.HALF,(y+0.5)/4-game.HALF)
	check(copy.sample(p.x,p.y).distance_to(Vector2(0.24,0.18))<0.002,"Alte Wasserhöhe übernommen")

func _pool() -> void:
	var original: PackedFloat32Array = t.heights.duplicate()
	var at := base+Vector3(10,0,10)
	for z in range(-4,5):
		for x in range(-4,5):
			var j := int((at.z+game.HALF+z)*t.N+at.x+game.HALF+x)
			t.heights[j] = at.y-0.13*(1.0-smoothstep(0.0,1.5,Vector2(x,z).length()))
	var p := Vector2(at.x,at.z)
	field._survey(t,p,true)
	_wait(22.0,1.0)
	var rain: Vector2 = field.sample(p.x,p.y)
	check(rain.x==0 and rain.y>0.035,"Echte Pfütze ohne Kettenspuren")
	field.cut(t,p-Vector2(0,3.8),p,0.7,0.20,true)
	_wait(6.0,0.0)
	check(field.sample(p.x,p.y-2.0).y>0.001,"Wasser läuft aus der Senke in die neue Spur")
	t.heights = original
	var point := Vector2i(p+Vector2.ONE*game.HALF)
	field.terrain_changed(t,Rect2i(point-Vector2i.ONE*3,Vector2i.ONE*7))
	var c = field.water.grid[point.y*4*field._width+point.x*4]
	check(c.bottom==roundi(field._bottom(t,point.x*4,point.y*4)*Water.M),"Einschlag ändert den Boden des Wasserfelds")
	print("Pfütze ",rain," Rinne ",field.sample(p.x,p.y-2.0))

func _drive_through() -> void:
	_wait(140.0,0.0)
	var pos := base-Vector3(0,0,6)
	view(pos+Vector3(0,0.5,3),13.0,0.83,-20)
	var dry = _spawn("west_tank",pos)
	_drive(dry,35,4.2)
	check(game.fx_root.get_node_or_null("WheelSpray")==null,"Kein Spritzwasser bei Trockenheit")
	_remove(dry)
	for id in ["west_tank","red_tank","shadow_tank","west_harv","red_heavy","red_flame","west_laser"]:
		var p := Vector2(pos.x,pos.z)
		field.cut(t,p,p+Vector2(0,11),5.0,0.18,true)
		_wait(29.0,1.0)
		var u = _spawn(id,pos)
		var random_before: int = game.rng.state
		u.speed_now = 4.2
		var initial: int = _amount(field.water)
		var before: PackedInt32Array = field.water.capture().values
		field.cross(u)
		check(field.water.capture().values!=before and _amount(field.water)==initial,id+" verdrängt Wasser ohne Verlust")
		_drive(u,96,4.2)
		if DisplayServer.get_name()!="headless":
			var fx = game.fx_root.get_node_or_null("WheelSpray")
			check(fx!=null and fx.count>0,id+" spritzt")
			if fx!=null:
				fx.advance(game.time+3.0,t)
				check(fx.count==0,"Vorrat frei")
		check(game.rng.state==random_before,id+" Kein Eingriff in Spielzufall")
		_remove(u)
	var invisible = _spawn("west_tank",pos)
	invisible.visible = false
	invisible.speed_now = 4.2
	var old_values: PackedInt32Array = field.water.capture().values
	field.cross(invisible)
	check(field.water.capture().values!=old_values,"Auch verdeckte Fahrten verdrängen Wasser")
	var spray = game.fx_root.get_node_or_null("WheelSpray")
	check(spray==null or spray.count==0,"Verdeckte Fahrt erzeugt keine sichtbaren Spritzer")
	_remove(invisible)

func _drops(fx) -> void:
	var pos := base+Vector3.UP*0.1
	for i in 32:
		fx.scatter(pos,Vector3.BACK,Vector3.RIGHT,5,0.12,true,game.time)
	check(fx.count==fx.CAP,"Begrenzter Tropfenvorrat")
	fx.advance(game.time+0.10,t)
	var d = fx.drops[0]
	var expected: Vector3 = d.pos+d.velocity*0.10-Vector3.UP*0.04905
	check(fx.multimesh.get_instance_transform(0).origin.distance_to(expected)<0.0001,"Flugbahn mit Schwerkraft")
	fx.advance(game.time+2.0,t)
	check(fx.count==0 and not fx.is_processing(),"Alle Spritzer abgeklungen")
