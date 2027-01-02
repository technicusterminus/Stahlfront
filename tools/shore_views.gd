extends "res://tools/graphics_smoke.gd"
## Identische Kameras für beide Spielversionen. Die Landschaft bestimmt die Position.
func _run() -> void:
	root.get_node("Music").set_process(false)
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.hud.hide()
	game.daynight.configure(15.2,0.0)
	game.rng.seed = 41
	game.spectator = true
	game.time = 21.0
	game.set_rain(0.0)
	var t = game.terrain
	prefix = current_scene.args.get("prefix","shore_")
	if current_scene.args.has("rock-check"):
		check(t.rocks.polygons>0 and t.rocks.guarded>0,"Recast")
		check(t.rocks.count>0 and t.rocks.count<=t.rocks.LIMIT,"Felsbudget")
		var unsafe := 0
		for batch in t.rocks.get_children():
			if batch is MultiMeshInstance3D:
				for k in batch.multimesh.instance_count:
					var pos: Vector3 = batch.multimesh.get_instance_transform(k).origin
					if not t.rocks._edge_free(t,pos):
						unsafe += 1
		check(unsafe==0,"Felsen auf Straße oder passierbarem Untergrund "+str(unsafe))
	var best := [-INF,-INF]
	var sites := [Vector3.ZERO,Vector3.ZERO]
	for z in range(-t.SIZE/2+32,t.SIZE/2-32,2):
		for x in range(-t.SIZE/2+32,t.SIZE/2-32,2):
			var h: float = t.height_at(x,z)
			if h<0.0 or h>8.0:
				continue
			var n: Vector3 = t.normal_at(x,z)
			if n.y>0.88:
				continue
			var dir := Vector2(n.x,n.z).normalized()
			var low: float = t.height_at(x+dir.x*10,z+dir.y*10)
			var shore := 0 if low<t.WATER_Y else 1
			var score: float = -n.y-0.025*abs(h-2.0)-0.0007*Vector2(x,z).length()+0.1*dir.y
			if low>h+1.0:
				continue
			if score>best[shore]:
				best[shore] = score
				sites[shore] = Vector3(x,h,z)
	for i in 2:
		if best[i]==-INF:
			continue
		var at: Vector3 = sites[i]
		var n: Vector3 = t.normal_at(at.x,at.z)
		var az := atan2(n.x,n.z)
		print("UFER ",i," ",at," ",n)
		for j in 2:
			view(at+Vector3.UP*0.57,22.0 if j==0 else 37.0,az+(0.42 if j==0 else -0.5),-15 if j==0 else -29)
			for k in 6:
				await process_frame
			await shot(str(i)+"_"+str(j))
		if i==0:
			view(at+Vector3.UP*0.6,22.0,az+0.42,-15)
			var state: int = game.rng.state
			load("res://scripts/fx.gd").explosion(at,1.52)
			if current_scene.args.has("rock-check"):
				check(t.rocks.falls.size()==1,"Ausbruch nach Einschlag")
				check(state==game.rng.state,"Getrennte Zufallsfolgen")
			for frame in 65:
				game.time += 1.0/60.0
				await process_frame
				if frame in [18,43,64]:
					await shot("blast"+str(frame))
			if current_scene.args.has("rock-check") and t.rocks.falls.has(0):
				var fall = t.rocks.falls[0]
				check(fall.bodies.size()==9 and not fall.spray.visible,"Effekseer und Splitter")
				print("Trümmer ",fall.bodies.size()," Bodenkontakte ",fall.contacts," Wassereintritt ",fall.splashes)
				if t.spec.name=="Zwei Furten":
					check(fall.splashes>0 and fall.splashes<=2,"Steinschlag im Wasser")
				check(fall.bodies[0].angular_velocity.is_finite(),"Drehung")
				game.spectator = false
				game.fog_vis.fill(0)
				t.rocks.strike(t,at,1.55)
				check(t.rocks.falls.size()==1,"Verdeckter Einschlag")
				game.spectator = true
				for k in 10:
					t.rocks.strike(t,at,1.55)
				check(t.rocks.falls.size()==6,"Belastungsgrenze")
				for slot in t.rocks.falls.values():
					slot.age = 4.49
				await physics_frame
				await process_frame
				await process_frame
				check(t.rocks.falls.is_empty(),"Freigabe der Trümmer")
	check(best[0]>-INF,"Kein Prüfufer gefunden")
	print("BILDER Fehler ",errors)
	quit(1 if errors else 0)
