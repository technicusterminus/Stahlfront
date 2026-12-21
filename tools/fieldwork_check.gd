extends "res://tools/graphics_smoke.gd"
## Belag und Richtantrieb mit und ohne Renderer. Bei Vulkan zusätzlich
## prüfen, dass die Instanzen auch mit Kettenschaden getrennt bleiben.
const VEHICLES = preload("res://tools/armor_check.gd").VEHICLES
const Finish = preload("res://scripts/art_surfaces.gd")

func _run() -> void:
	seed(41)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game = root.get_node("Game")
	game.cam.set_process(false)
	game.spectator = true
	game.time = 10.0
	var start: Vector2 = current_scene.starts_all[0]
	var at: Vector3 = game.cell_center(game.world_to_cell(Vector3(start.x,0,start.y)))
	var owners := {}
	for f in ["west","red","shadow"]:
		owners[f] = game.add_player(f,false,at).id
	view(at+Vector3.UP,10.0,0.93,-13.0)
	for id in VEHICLES:
		var pid: int = owners[id.get_slice("_",0)]
		var u = game.spawn_unit(id,pid,at)
		var other = game.spawn_unit(id,pid,at+Vector3.RIGHT*8)
		u.visible = true
		var drive = u.model.field_drive
		var copy = other.model.field_drive
		_soil(id,drive,copy)
		_mechanics(id,u,other)
		await process_frame
		if DisplayServer.get_name()!="headless" and Finish.active():
			_materials(id,u,other)
		print("FAHRTEST ",id," Fehler bisher ",errors)
		for unit in [other,u]:
			game.remove_object(unit)
			unit.queue_free()
		await process_frame
	print("FAHRTEST sechs Typen, Gesamtfehler ",errors)
	quit(1 if errors else 0)

func _soil(id: String,d,other) -> void:
	var clean: Dictionary = d.snapshot()
	d.collect(24,120,0,false,2,"steppe")
	check(d.residue.x>0.88 and other.residue==Vector4.ZERO,id+" trockene Steppe")
	other.collect(24,120,0,true,2,"steppe")
	check(other.residue.x<0.13,id+" befestigte Straße")
	d.collect(22,110,1,false,2,"")
	other.collect(22,110,1,true,2,"")
	check(d.residue.x<0.03 and d.residue.y>0.8 and d.residue.z>0.9,id+" Regenfahrt")
	check(other.residue.y<0.08 and other.residue.z>0.9,id+" nasse Straße")
	var wet: Dictionary = d.snapshot()
	d.collect(20,0,1,false,2,"")
	check(d.residue.y<wet.coat.y and d.residue.y>0.4,id+" Regen im Stand")
	d.collect(65,0,0,false,2,"")
	check(d.residue.z<0.11 and d.residue.y>0.4,id+" angetrocknete Erde")
	d.restore(clean,0)
	d.collect(25,112,0,false,9,"alpine")
	check(d.residue.w>0.9 and d.residue.x<0.01,id+" Schnee")
	d.collect(60,0,0,false,2,"")
	check(d.residue.w<0.2,id+" Tauwetter")
	d.restore(wet,0)
	check(d.snapshot()==wet,id+" Belag wiederherstellen")
	other.restore(clean,0)

func _mechanics(id: String,u,other) -> void:
	var d = u.model.field_drive
	game.rain = 0.96
	u.speed_now = u.def.speed
	for tick in 8:
		u._animate(0.05)
	other.position = u.position+u.turret.global_basis.z.normalized()*12.0+Vector3.UP*5.0
	var initial: Vector3 = u.muzzle_pos()
	u.target = other
	for tick in 32:
		u._animate_chassis(0.05)
	check(d.engine_load>0.7 and d.heat>0.2 and d.angle>0.0,id+" Last und Kühlung")
	check(u.muzzle_pos().y>initial.y+0.12,id+" Höhenrichtung")
	check(u.muzzle_pos().is_equal_approx(u.model.barrel.global_position),id+" erhöhte Mündung")
	if u.model.has("second_barrel"):
		check(u.muzzle_pos(true).is_equal_approx(u.model.second_barrel.global_position),id+" zweite Mündung")
	check(other.model.field_drive.elevation==0.0,id+" unabhängige Rohrwiege")
	u.target = null
	u.speed_now = 0.0
	var hot: float = d.heat
	for tick in 32:
		u._animate_chassis(0.05)
	check(d.engine_load<0.02 and d.heat>0.6*hot and d.heat<hot,id+" Lüfternachlauf")
	check(d.elevation==0.0,id+" Ruhelage")
	u.visible = false
	u.speed_now = u.def.speed
	var before: Vector4 = d.residue
	game.rain = 0.0
	for tick in 20:
		u._animate_chassis(0.05)
	check(d.residue!=before,id+" außerhalb der Sicht")
	u.visible = true
	u._animate_chassis(0.05)

func _materials(id: String,u,other) -> void:
	var d = u.model.field_drive
	var pack: MeshInstance3D = d.engine
	var tags: PackedVector2Array = pack.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var vents := false
	var fan := false
	var pulley := false
	for tag in tags:
		vents = vents or tag.y>0.5 and tag.x>0.0
		fan = fan or tag.y< -0.5
		pulley = pulley or tag.x< -2.5
	check(vents and fan==id.begins_with("west") and pulley==(id=="shadow_tank"),id+" Drehachsen")
	var mechanism = pack.get_instance_shader_parameter("mechanism")
	check(mechanism!=null and is_equal_approx(mechanism.x,d.angle),id+" Motorparameter")
	check(pack.mesh==other.model.field_drive.engine.mesh and d.surfaces.size()>5,id+" geteilte Geometrie")
	var expected: Vector4 = d.residue.snapped(Vector4.ONE*d.STEP)
	for health in [0.21,1.0]:
		u.hp = u.max_hp*health
		u._update_damage_fx()
		check(u._damage_stage==(2 if health<0.25 else 0),id+" Schadenszustand")
		for panel in u.model.panels:
			check(panel.get_instance_shader_parameter("field_coat")==expected,id+" Schürze nach Treffer und Reparatur")
	check(other.model.panels[0].get_instance_shader_parameter("field_coat")==Vector4.ZERO,id+" saubere Nachbarwanne")
