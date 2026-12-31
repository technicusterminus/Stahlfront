extends RefCounted
## Lokale, kurzlebige Effekte ohne Kollision oder Simulationszufall.
const Models = preload("res://scripts/models.gd")
const FX = preload("res://scripts/fx.gd")
const MAX_GEAR := 32
const MAX_FIRES := 10
const BURN_TIME := 22.0
const COOL_TIME := 5.0

static func scatter(at: Vector3, away: Vector3, faction: String, serial: int) -> void:
	if Game.cam == null or Game.cam.cam.global_position.distance_squared_to(at) > 65.0*65.0:
		return
	var tint: Color = {"west":Color("#606e78"),"red":Color("#74724e"),"shadow":Color("#987047")}.get(faction,Color("#756950"))
	var strap := Models.mat(Color("#352f27"),0.08,0.87)
	var steel := Models.mat(Color("#a69d86"),0.72,0.38)
	var canvas := Models.mat(tint,0.02,0.91)
	for i in 2:
		if Game.fx_root.get_tree().get_node_count_in_group("field_gear") >= MAX_GEAR:
			return
		var piece := Node3D.new()
		Game.fx_root.add_child(piece)
		piece.add_to_group("field_gear")
		if i == 0:
			# Umhängetasche mit Laschen, Überschlag und Schließe.
			Models.box(piece,Vector3(0.35,0.23,0.15),Vector3.ZERO,canvas)
			Models.box(piece,Vector3(0.36,0.11,0.17),Vector3.UP*0.07,canvas)
			for side in [-1,1]:
				Models.box(piece,Vector3(0.037,0.25,0.18),Vector3.RIGHT*side*0.102,strap)
			Models.box(piece,Vector3(0.06,0.055,0.025),Vector3(0,0.017,0.087),steel)
		else:
			Models.sph(piece,0.125,Vector3.ZERO,canvas,Vector3(0.9,1.14,0.55))
			Models.cyl(piece,0.047,0.048,0.07,Vector3.UP*0.15,steel)
			Models.cyl(piece,0.055,0.055,0.034,Vector3.UP*0.19,strap)
		var side := 1.0 if (serial+i)%2 == 0 else -1.0
		var speed := 2.8+float((serial*7+i*3)%11)*0.19
		var dir := away.rotated(Vector3.UP,side*(0.66+0.12*(serial%5)))
		var start := at+Vector3.UP*(1.12+0.15*i)
		var end := at+dir*(1.8+0.39*i+speed*0.43)
		end.y = Game.terrain.ground_y(end.x,end.z)+(0.09 if i==0 else 0.065)
		var duration := (speed+sqrt(maxf(0.0,speed*speed+19.62*(start.y-end.y))))/9.81
		_throw(piece,start,end,side,duration)

static func _throw(piece: Node3D, start: Vector3, end: Vector3, side: float, duration: float) -> void:
	piece.global_position = start
	var spin := Vector3(PI*2.5,side*4.2,side*TAU)
	var flight := piece.create_tween()
	flight.tween_method(func(t: float):
		var pos := start.lerp(end,t)
		pos.y += 4.905*duration*duration*t*(1.0-t)
		piece.global_position = pos
		piece.rotation = spin*t
	,0.0,1.0,duration)
	flight.tween_property(piece,"global_position",end+Vector3.UP*0.15,0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flight.parallel().tween_property(piece,"rotation:y",spin.y+0.44*side,0.15)
	flight.tween_property(piece,"global_position",end,0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_interval(6.0)
	flight.tween_property(piece,"scale",Vector3.ONE*0.001,0.7)
	flight.tween_callback(piece.queue_free)

## Nach dem ersten Brand bleiben kleinere Flammen und eine Rauchfahne.
## Der zusätzliche Nachlauf ist begrenzt, auch bei vielen Abschüssen.
static func burn(body: Node3D, height: float, long_fire: bool,offset := Vector3.ZERO) -> void:
	if not long_fire:
		FX.fire_burn(body,Vector3.UP*height+offset)
		return
	var fire := Node3D.new()
	body.add_child(fire)
	var flame := FX.fire_burn(fire,Vector3.UP*height+offset)
	var fade := fire.create_tween()
	fade.tween_interval(9.0)
	fade.tween_property(flame,"amount_ratio",0.2,BURN_TIME-9.0)
	for child in fire.get_children():
		if child is OmniLight3D:
			fade.parallel().tween_property(child,"omni_range",0.1,BURN_TIME-9.0)
	fade.tween_callback(func():
		for child in fire.get_children():
			if child is GPUParticles3D:
				child.emitting = false
			elif child is OmniLight3D:
				child.queue_free()
	)
