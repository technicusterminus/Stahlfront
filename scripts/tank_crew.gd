extends Node3D
## Flucht aus einem sichtbaren Wrack. Reine Darstellung ohne Eintrag in
## Einheitenlisten, Sicht, Zielwahl, Erfahrung und Siegbedingungen.
const Models = preload("res://scripts/models.gd")
const LIMIT := 10
var clock := 0.0
var hatch: Vector3
var landing: Vector3
var end: Vector3
var player: AnimationPlayer
var pieces: Array
var run_time: float

static func evacuate(tank) -> void:
	if not tank.visible or not Game.is_visible_cell(tank.position) or Game.cam==null \
			or DisplayServer.get_name()=="headless" or Game.cam.cam.global_position.distance_squared_to(tank.position)>90.0*90.0:
		return
	var fwd := Vector3(sin(tank.heading),0,cos(tank.heading))
	var right := Vector3(fwd.z,0,-fwd.x)
	for side in [-1,1]:
		if tank.get_tree().get_node_count_in_group("tank_crew")>=LIMIT:
			break
		var crew := new()
		var direction: Vector3 = (right*side+fwd*(0.39 if side<0 else 0.22)).normalized()
		if not crew.plan(tank,direction):
			crew.free()
			continue
		Game.fx_root.add_child(crew)
		crew.add_to_group("tank_crew")
		crew.spawn(tank,direction,0.12 if side<0 else 0.4)

func plan(tank, direction: Vector3) -> bool:
	var start: Vector3 = tank.position
	var cell := Game.world_to_cell(start)
	var span: float = tank.radius+0.55
	hatch = start+direction*0.62+Vector3.UP*float(tank.def.scale)*1.48
	for i in 12:
		var point := start+direction*(span+i*0.64)
		var next := Game.world_to_cell(point)
		if absf(point.x)>Game.HALF-1 or absf(point.z)>Game.HALF-1 or not Game.is_free(next) or not Game.line_clear(cell,next):
			break
		point.y = Game.terrain.ground_y(point.x,point.z)
		if absf(point.y-start.y)>1.5:
			break
		if i==0:
			landing = point
		end = point
		run_time = i*0.64/3.6
	return run_time>=0.5

func spawn(tank, direction: Vector3, delay: float) -> void:
	var model := Models.build_unit("inf",Game.players[tank.owner_id].color,tank.def.faction)
	add_child(model.root)
	player = model.get("anim")
	if player==null:
		queue_free()
		return
	if player.has_meta("formation"):
		var detail = player.get_meta("formation")
		detail.stow_weapon(true)
	pieces = model.root.find_children("*","MeshInstance3D",true,false)
	position = hatch
	rotation.y = atan2(direction.x,direction.z)
	clock = -delay
	player.play("Crouch")
	hide()

func _process(delta: float) -> void:
	clock += delta
	if clock<0:
		return
	if clock<0.7:
		var t := clock/0.7
		position = hatch.lerp(landing,t)+Vector3.UP*(2.85*t*(1.0-t))
	elif clock<0.88:
		position = landing
	elif clock<0.88+run_time:
		if player.current_animation!=&"field/Escape":
			player.play("field/Escape",0.10)
			player.speed_scale = 2.14
		position = landing.lerp(end,(clock-0.88)/run_time)
	else:
		if player.current_animation!=&"field/Brace":
			player.speed_scale = 1.0
			player.play("field/Brace",0.18)
		var fade := clampf((clock-1.6-run_time)/0.9,0.0,1.0)
		if fade>=1.0:
			queue_free()
			return
		for part in pieces:
			part.transparency = fade
	visible = Game.is_visible_cell(position)
