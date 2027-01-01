extends "res://tools/naval_views.gd"
## --map=57 bzw. --map=59 --verify-motion, mit oder ohne Grafik.
var at: Vector3
var owners := {}
var t
var wakes
var axis := Vector3(1,0,1).normalized()
var river := false

func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.spectator = true
	game.time = 10.0
	t = game.terrain
	wakes = t.wakes
	at = Vector3(0,t.WATER_Y,0)
	view(at,24.0,1.67,-30)
	for faction in ["west","red","shadow"]:
		owners[faction] = game.add_player(faction,false,at).id
	river = t.spec.name=="Zwei Furten"
	_field()
	if river or t.spec.name=="Binnensee":
		_sail()
		if wakes!=null:
			await _surface()
	if current_scene.args.has("verify-motion") and (river or t.spec.name=="Binnensee"):
		check(game.motion_steps>1500,"Bewegungsvergleich aktiv")
	check(game.motion_errors==0,"C++ und Skript müssen identisch fahren")
	print("GEWÄSSER ",t.spec.name," Bewegung ",game.motion_steps," Differenzen ",game.motion_errors," Fehler ",errors)
	quit(1 if errors else 0)

func _field() -> void:
	var flow = t.current
	var peak := 0.0
	var dry := 0
	var moving := 0
	for i in flow.velocity.size():
		var v: Vector2 = flow.velocity[i]
		var x: int = (i%flow.n)*2+1
		var z: int = (i/flow.n)*2+1
		if t.heights[z*t.N+x]>=t.WATER_Y:
			dry += 1
			if v!=Vector2.ZERO:
				check(false,"Strömung auf Land")
				break
		elif v.length()>0.05:
			moving += 1
		peak = maxf(peak,v.length())
	check(peak<=2.001 and dry>0 and moving>0,"Plausible Tiefen und Geschwindigkeiten")
	var center: Vector2 = flow.sample(at)
	var short_hull := 0.0
	var long_hull := 0.0
	for i in 200:
		var small: Vector3 = flow.support(at,0.38,Vector2(0.45,1.2),i*0.1)
		var large: Vector3 = flow.support(at,0.38,Vector2(3.2,12.0),i*0.1)
		short_hull += small.length_squared()
		long_hull += large.length_squared()
	if river or t.spec.name=="Binnensee":
		check(long_hull<short_hull and long_hull>0.0,"Langer Rumpf dämpft kurze Wellen")
		print("SEEGANG kurz/lang ",short_hull," ",long_hull)
	check(flow.sample(Vector3.ONE*t.SIZE)==Vector2.ZERO,"Kartenrand")
	if river:
		var bank: Vector2 = flow.sample(at+Vector3(axis.x,0,-axis.z)*9.4)
		check(center.dot(Vector2(axis.x,axis.z))>1.3 and bank.length()<center.length()*0.72,"Flussmitte schneller als Ufer")
		check(flow.sample(at+axis*50.0).is_zero_approx(),"Keine Strömung über die Furt")
		print("FLUSS Mitte ",center.length()," Ufer ",bank.length())
	if t.spec.name=="Binnensee":
		check(center.length()<0.45,"Ruhiger See")
	if t._ctx.layout==3:
		for segment in t._ctx.segs:
			var start: Vector2 = segment[0]
			var end: Vector2 = segment[1]
			var mid := start.lerp(end,0.5)
			var v: Vector2 = flow.sample(Vector3(mid.x,0,mid.y))
			check(v.dot(start.direction_to(end))>0.15,"Durchgehende Strömung im Uferkanal "+str(mid))
	if t._ctx.layout==7:
		for i in 4:
			var angle := i*PI*0.5
			for point in [Vector2(29,41),Vector2(15,29)]:
				var pos: Vector2 = point.rotated(angle)*t._ctx.scale
				var v: Vector2 = flow.sample(Vector3(pos.x,0,pos.y))
				var axis_arm := Vector2.LEFT if point.x>20 else Vector2.UP
				check(v.dot(axis_arm.rotated(angle))>0.15,"Strömung entlang des Kanalbogens "+str(pos)+" "+str(v))
	print("FELD Zellen ",moving," Maximum ",peak)

func _ship(id: String,pos: Vector3,dir: Vector3):
	var u = game.spawn_unit(id,owners[id.get_slice("_",0)],pos)
	u.visible = true
	u.heading = atan2(dir.x,dir.z)
	u.rotation.y = u.heading
	u.stealthed = false
	return u

func _remove(u) -> void:
	game.remove_object(u)
	u.queue_free()

func _sail() -> void:
	var fleet := ["west_carrier","west_corvette","west_cruiser","west_lander",
		"red_gunboat","red_speedboat","red_submarine","red_battleship","red_lander",
		"shadow_skiff","shadow_jetski","shadow_minisub","shadow_frigate","shadow_lander"]
	for id in fleet:
		var distances := Vector2.ZERO
		for i in 2:
			var dir := axis if i==0 else -axis
			var start := at-dir*4.5
			var u = _ship(id,start,dir)
			var before: int = game.rng.state
			var previous: int = wakes.trail.size() if wakes!=null else 0
			for tick in 22:
				_move(u,dir*minf(8.0,u.def.speed))
			check(game.rng.state==before,id+" unabhängiger Zufall")
			distances[i] = start.distance_to(u.position)
			if wakes!=null:
				check(wakes.trail.size()>previous,id+" Kielwasser")
				var footprint: Vector2 = wakes.trail[-1].half_hull
				check(footprint.y>=footprint.x and footprint.x>0.0,id+" Rumpfabmessungen")
				game.time += 6.0
				wakes.advance(game.time)
			var stop: Vector3 = u.position
			_move(u,Vector3.ZERO)
			check(stop==u.position,id+" Hält Position")
			_remove(u)
		check(distances.y>2.9 and (not river or distances.x>distances.y+0.9),id+" mit und gegen den Strom "+str(distances))
		if id=="west_corvette":
			print("KORVETTE 1,1 s mit/gegen ",distances)
	print("FLOTTE ",fleet.size()," Typen, je zwei Richtungen")

func _surface() -> void:
	var sub = _ship("red_submarine",at-axis*3.0,axis)
	sub.stealthed = true
	for i in 8:
		_move(sub,axis*6.0)
	check(wakes.trail.is_empty(),"Getaucht ohne Spur")
	sub.stealthed = false
	sub.visible = false
	for i in 8:
		_move(sub,axis*6.0)
	check(wakes.trail.is_empty(),"Verdecktes Schiff ohne Spur")
	_remove(sub)
	var u = _ship("west_corvette",at-axis*6.0,axis)
	for i in 26:
		_move(u,axis.rotated(Vector3.UP,i*0.015)*8.0)
	wakes.advance(game.time)
	var oldest: Vector2 = wakes.trail[0].pos
	check(wakes.trail[0].forward.distance_to(wakes.trail[-1].forward)>0.20,"Kurvenfahrt")
	var pose: Transform2D = wakes._batch.get_instance_transform_2d(0)
	wakes.advance(game.time)
	check(pose==wakes._batch.get_instance_transform_2d(0),"Pause")
	_move(u,Vector3.ZERO)
	game.time += 0.35
	wakes.advance(game.time)
	check(oldest==wakes.trail[0].pos and pose.origin!=wakes._batch.get_instance_transform_2d(0).origin,"Strömung versetzt das Kielwasser")
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = wakes._target.get_texture().get_image()
	check(img.get_used_rect().has_area() and wakes._used>0,"Schaumkarte gezeichnet")
	_remove(u)
	game.time += 7.0
	wakes.advance(game.time)
	check(wakes._used==0 and wakes.trail.is_empty() and wakes._air.bursts.is_empty(),"Schaum und Tropfen abgeklungen")
	var fx = load("res://scripts/fx.gd")
	game.spectator = false
	game.fog_vis.fill(0)
	fx.explosion(at,1.65)
	check(wakes.hits.is_empty(),"Verdeckter Einschlag")
	game.spectator = true
	fx.explosion(at+Vector3.UP*7.0,0.5,false,"",false)
	check(wakes.hits.is_empty(),"Lufttreffer ohne Wassersäule")
	var shell = load("res://scripts/projectile.gd").new()
	game.fx_root.add_child(shell)
	shell.w = {"type":"torpedo","splash":0.0}
	shell.tpos = at+Vector3.UP*1.6
	shell._impact()
	check(wakes.hits.size()==1,"Torpedo an der Wasserlinie")
	fx.explosion(at,1.7)
	game.time += 0.55
	wakes.advance(game.time)
	check(wakes._air.columns.size()==2 and wakes._air._jets.visible_instance_count==2,"Wassersäulen")
	await process_frame
	await RenderingServer.frame_post_draw
	img = wakes._target.get_texture().get_image()
	var center := img.get_size()/2
	var value := img.get_pixelv(center)
	check(value.r>0.08 and value.b>0,"Schaum und Wellentrog am Einschlag "+str(value))
	game.time += 0.9
	wakes.advance(game.time)
	var radius_before: float = wakes._batch.get_instance_transform_2d(0).x.length()
	game.time += 0.16
	wakes.advance(game.time)
	check(wakes._batch.get_instance_transform_2d(0).x.length()>radius_before,"Druckwelle läuft nach außen")
	for i in 40:
		wakes.impact(at,1.0)
	var boat = _ship("red_gunboat",at,axis)
	boat.speed_now = 6.0
	for i in 800:
		wakes.record(boat)
	_remove(boat)
	wakes.advance(game.time+0.01)
	check(wakes._air.bursts.size()<=224 and wakes._air.columns.size()<=20 and wakes._used<=2180,"Begrenzte Effektzahl")
	game.time += 8.0
	wakes.advance(game.time)
	check(wakes._used==0 and wakes._air._jets.visible_instance_count==0 and wakes._air._drops.visible_instance_count==0,"Alle Effekte freigegeben")
	print("GRAFIK Kurve, Tarnung, Torpedo, Wassersäule, Belastung, Abklingen ",errors)
