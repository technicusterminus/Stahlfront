extends "res://tools/graphics_smoke.gd"
## Echte Schadensaufrufe und Vergleich mit einem baugleichen, unversehrten Panzer.
var Impact
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
var render := DisplayServer.get_name()!="headless" and preload("res://scripts/art_surfaces.gd").active()

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	Impact = load("res://scripts/armor_impacts.gd")
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	view(at+Vector3.UP,10.5,1.1,-15)
	for id in VEHICLES:
		var f: String = id.get_slice("_",0)
		var enemy := "red" if f=="west" else "west"
		var u = game.spawn_unit(id,owners[f],at)
		var other = game.spawn_unit(id,owners[f],at+Vector3.LEFT*7)
		var src = game.spawn_unit(enemy+"_inf",owners[enemy],at+Vector3.RIGHT*10)
		u.heading = 1.7
		u._animate(0.03)
		u.visible = true
		u.shield = u.max_hp*0.125
		_strike(u,src,Vector3.LEFT,0.125)
		check(u.hp==u.max_hp and u.armor_impacts==null,id+" Schild")
		for side in 2:
			_flank(id,u,other,src,side)
		_turret(id,u,other,src)
		_repeat(id,u,src)
		print("EINSCHLAG ",id," Fehler ",errors)
		for obj in [u,other,src]:
			game.remove_object(obj)
			obj.queue_free()
		await process_frame
	print("TREFFERTEST Gesamtfehler ",errors)
	quit(1 if errors else 0)

func _strike(u,src,dir: Vector3,fraction: float) -> void:
	src.position = u.position+u.basis*dir*10.0
	u.take_damage(u.max_hp*fraction,src.owner_id,src)

func _reset(u) -> void:
	u.hp = u.max_hp
	u._animate_chassis(1.0/60)
	check(u.armor_impacts==null and u.model.sight.mesh==u.model.intact_sight,u.def.id+" vollständige Reparatur")

func _flank(id: String,u,other,src,side: int) -> void:
	var clean: Mesh = other.model.panels[side].mesh
	var plate: MeshInstance3D = u.model.panels[side]
	var x := 1.0 if side else -1.0
	u.turret.rotation.y = 0.0
	u.visible = false
	_strike(u,src,Vector3(x,0,-0.75),0.035)
	u.visible = true
	_strike(u,src,Vector3(x,0,0.69),0.24)
	var marks: Dictionary = u.armor_impacts.marks
	check(marks.size()==1 and marks.has(side),id+" betroffene Seite")
	var hits: Array = marks[side]
	check(hits.size()==2 and hits[0].z<0 and hits[1].z>0 and hits[0].w<hits[1].w,id+" Richtung und Stärke")
	check(other.armor_impacts==null and other.model.panels[side].mesh==clean,id+" anderes Fahrzeug intakt")
	check(u.model.panels[1-side].mesh==other.model.panels[1-side].mesh,id+" andere Seite intakt")
	if render:
		check(plate.mesh!=clean and plate.mesh.get_surface_count()==clean.get_surface_count(),id+" feinere Platte")
		check(plate.get_instance_shader_parameter("impact_a")==hits[0] and plate.get_instance_shader_parameter("impact_b")==hits[1],id+" Material")
		for i in plate.mesh.get_surface_count():
			check(plate.get_active_material(i)==other.model.panels[side].get_active_material(i),id+" Beschichtung")
	_reset(u)
	check(plate.mesh==clean,id+" unverformte Schürze nach Reparatur")
	if render:
		check(plate.get_instance_shader_parameter("impact_a")==Vector4.ZERO,id+" Blankstahl entfernt")

func _turret(id: String,u,other,src) -> void:
	var original: Mesh = other.model.sight.mesh
	var point: Vector3 = u.aim_point()
	u.turret.rotation.y = PI
	_strike(u,src,Vector3.BACK,0.22)
	check(u.armor_impacts.marks.has(Impact.NOSE) and not u.armor_impacts.broken,id+" Bug bei abgewandtem Turm")
	u.turret.rotation.y = 0.0
	_strike(u,src,Vector3.FORWARD,0.20)
	check(u.armor_impacts.marks.has(Impact.REAR) and not u.armor_impacts.broken,id+" Heck")
	u.turret.rotation.y = -PI/2
	_strike(u,src,Vector3.LEFT,0.14)
	var damage = u.armor_impacts
	check(damage.broken and damage.marks.has(Impact.TURRET),id+" Querschuss auf Turm")
	check(u.model.sight.mesh!=original and other.model.sight.mesh==original and u.aim_point()==point,id+" Optik getrennt und Zielpunkt fest")
	check(u.model.sight.get_parent()==u.turret and u.model.sight.get_aabb().has_volume(),id+" beschädigter Einsatz")
	var state: Dictionary = damage.snapshot(u._track_side)
	_reset(u)
	u.hp = u.max_hp*0.44
	u.armor_impacts = Impact.new()
	u.armor_impacts.restore(u,state)
	check(u.armor_impacts.snapshot(u._track_side)==state and u.model.sight.mesh!=original,id+" Wiederherstellung")
	u.hp = u.max_hp*0.72
	u._animate_chassis(1.0/60)
	check(u.model.sight.mesh==original and not u.armor_impacts.marks.is_empty(),id+" neue Optik, alte Dellen")
	_reset(u)

func _repeat(id: String,u,src) -> void:
	u.turret.rotation.y = 0.0
	var damage = Impact.new()
	damage._stamp(u,Impact.RIGHT,Vector3(0.108,0.02,0.2),0.10)
	damage._stamp(u,Impact.RIGHT,Vector3(0.108,0.01,0.2),0.08)
	check(damage.marks[Impact.RIGHT].size()==1 and damage.marks[Impact.RIGHT][0].w>0.10,id+" vertiefte Delle")
	damage.repair(u)
	for i in 12:
		_strike(u,src,Vector3(1,0,i*0.15-0.8),0.012)
	check(u.armor_impacts.marks[Impact.RIGHT].size()==3,id+" begrenzte Spuren bei Dauerfeuer")
	_reset(u)
