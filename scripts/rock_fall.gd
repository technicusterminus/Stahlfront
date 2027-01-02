extends Node3D
## Cosmetic local Jolt simulation. No contacts with units or other strikes.
const PIECES := 9
var bodies: Array[RigidBody3D] = []
var spray: Sprite3D
var age := 0.0
var contacts := 0
var splashes := 0

func launch(field,t,at: Vector3,n: Vector3,power: float,channel: int) -> void:
	position = Vector3(roundf(at.x),0.0,roundf(at.z))
	var layer := 1 << (23+channel)
	var bed := StaticBody3D.new()
	bed.collision_layer = layer
	bed.collision_mask = 0
	add_child(bed)
	var ground := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	const SIDE := 33
	shape.map_width = SIDE
	shape.map_depth = SIDE
	var heights := PackedFloat32Array()
	heights.resize(SIDE*SIDE)
	for z in SIDE:
		for x in SIDE:
			heights[z*SIDE+x] = t.height_at(position.x+x-SIDE/2,position.z+z-SIDE/2)
	shape.map_data = heights
	ground.shape = shape
	bed.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(at.x*10),roundi(Game.time*60),roundi(at.z*10)))
	var energy := clampf(sqrt(power),0.9,1.58)
	var point := at-position
	point.y = t.height_at(at.x,at.z)
	var along := Vector3(n.z,0,-n.x).normalized()
	for i in PIECES:
		var r := rng.randf_range(0.085,0.245)*energy
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = layer
		body.position = point+n*(r+0.29)+along*rng.randf_range(-0.56,0.56)
		body.mass = r*r*r*1500.0
		body.continuous_cd = true
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.32
		body.physics_material_override.friction = 0.72
		body.linear_velocity = (n*rng.randf_range(0.7,3.8)+along*rng.randf_range(-3.2,3.2)+Vector3.UP*rng.randf_range(1.0,4.7))*energy
		body.angular_velocity = Vector3(rng.randf_range(-9,9),rng.randf_range(-8,8),rng.randf_range(-7,7))
		var hull := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.1,1.14,1.6)*r
		hull.shape = box
		body.add_child(hull)
		var rock := MeshInstance3D.new()
		rock.mesh = field.ROCKS[i%field.ROCKS.size()]
		rock.material_override = field.loose
		rock.scale = box.size*1.1
		body.add_child(rock)
		body.contact_monitor = true
		body.max_contacts_reported = 1
		body.body_entered.connect(_contact)
		add_child(body)
		bodies.append(body)
	spray = Sprite3D.new()
	spray.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spray.texture = preload("res://models/strata/grit.res")
	spray.hframes = 4
	spray.vframes = 4
	spray.pixel_size = 0.034*energy
	spray.position = point+n*0.68+Vector3.UP*0.65
	spray.modulate = Color(0.71,0.69,0.64)
	add_child(spray)

func _contact(_ground: Node) -> void:
	contacts += 1

func _physics_process(delta: float) -> void:
	age += delta
	if age>=4.5:
		queue_free()
		return
	spray.visible = age<0.7 and Game.is_visible_cell(spray.global_position)
	if spray.visible:
		spray.frame = mini(15,int(age*20.0))
	for body in bodies:
		if not body.visible:
			continue
		var pos := body.global_position
		var submerged: bool = pos.y<Game.terrain.WATER_Y and Game.terrain.height_at(pos.x,pos.z)<Game.terrain.WATER_Y
		if not Game.is_visible_cell(pos) or submerged:
			if submerged and splashes<2 and Game.terrain.wakes!=null and Game.is_visible_cell(pos):
				pos.y = Game.terrain.WATER_Y
				Game.terrain.wakes.impact(pos,0.23)
				splashes += 1
			body.visible = false
			body.freeze = true
		if body.visible and age>3.7:
			body.get_child(1).transparency = smoothstep(3.7,4.5,age)
