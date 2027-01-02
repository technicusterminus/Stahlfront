extends Node3D
## Zwei schwere Wandfelder kippen aus den Gebäudeecken. Der Boden liegt in
## Weltkoordinaten, damit sich die Trümmer nicht mit der Ruine mitdrehen.
const Rubble = preload("res://scripts/ruin_mesh.gd")
const MAX_SITES := 3
var panels: Array[RigidBody3D] = []
var age := 0.0
var landings := 0

static func launch(wreck) -> void:
	if wreck.half<3.0 or not Game.is_visible_cell(wreck.global_position):
		return
	# Die Ebenen 23–28 sind für die Felsbrocken belegt (nullbasiert).
	for slot in MAX_SITES:
		var group := "wall_fall_"+str(slot)
		if wreck.get_tree().has_group(group):
			continue
		var field = new()
		field.top_level = true
		wreck.add_child(field)
		field.add_to_group(group)
		field.add_to_group("wall_fall")
		field._release(wreck,1<<(29+slot))
		return

func _release(wreck,layer: int) -> void:
	var center: Vector3 = wreck.global_position
	global_position = Vector3(roundf(center.x),0.0,roundf(center.z))
	preload("res://scripts/debris_ground.gd").mount(self,Game.terrain,layer)
	var forward: Vector3 = (wreck.global_basis*wreck.front).normalized()
	var right := Vector3.UP.cross(forward)
	var s := clampf(wreck.half*0.22,0.69,1.14)
	var heavy: bool = wreck.faction=="red"
	for side in [-1,1]:
		var dir: Vector3 = (forward*(0.78 if side<0 else 0.42)+right*side).normalized()
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = layer
		body.mass = (440.0 if heavy else 112.0)*s*s
		body.continuous_cd = true
		body.physics_material_override = PhysicsMaterial.new()
		body.physics_material_override.bounce = 0.1 if heavy else 0.23
		body.physics_material_override.friction = 0.72
		body.position = center-global_position+(right*side*0.73+forward*0.62)*wreck.half
		body.position.y += maxf(1.13,wreck.roof*(0.54 if side<0 else 0.83))
		body.basis = Basis(Vector3.UP,atan2(dir.x,dir.z))*Basis(Vector3.RIGHT,1.27)
		body.linear_velocity = dir*(3.25 if heavy else 4.3)+Vector3.UP*(2.5+0.65*side)
		body.angular_velocity = Vector3.UP.cross(dir)*(2.1+side*0.56)+Vector3.UP*side*1.35
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.54,0.39,1.5)*s
		collision.shape = box
		body.add_child(collision)
		var piece := Rubble.new().panel(body,wreck.faction)
		piece.scale = Vector3.ONE*s
		body.contact_monitor = true
		body.max_contacts_reported = 2
		body.body_entered.connect(_land.bind(body),CONNECT_ONE_SHOT)
		add_child(body)
		panels.append(body)

func _land(_ground: Node,body: RigidBody3D) -> void:
	landings += 1
	if not body.visible or not Game.is_visible_cell(body.global_position):
		return
	var puff := Sprite3D.new()
	puff.texture = preload("res://models/strata/grit.res")
	puff.hframes = 4
	puff.vframes = 4
	puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	puff.pixel_size = 0.031
	puff.modulate = Color(0.74,0.63,0.49,0.8-Game.rain*0.47)
	puff.position = body.position+Vector3.UP*0.24
	add_child(puff)
	var tween := puff.create_tween()
	tween.tween_method(func(frame: int):
		puff.visible = Game.is_visible_cell(puff.global_position)
		puff.frame = frame
	,0,15,0.67)
	tween.tween_callback(puff.queue_free)

func _physics_process(delta: float) -> void:
	age += delta
	if age>=5.0:
		queue_free()
		return
	for body in panels:
		if not body.visible:
			continue
		var p := body.global_position
		var exposed: bool = maxf(absf(p.x),absf(p.z))<Game.HALF and Game.is_visible_cell(p)
		if not exposed or p.y<Game.terrain.WATER_Y or maxf(absf(body.position.x),absf(body.position.z))>15.5:
			if exposed and p.y<Game.terrain.WATER_Y and Game.terrain.wakes!=null:
				p.y = Game.terrain.WATER_Y
				Game.terrain.wakes.impact(p,0.68)
			body.visible = false
			body.freeze = true
		elif age>4.0:
			body.get_child(1).transparency = smoothstep(4.0,5.0,age)
