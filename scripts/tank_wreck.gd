extends Node3D
## Lokale, rein visuelle Nachbildung für sichtbare Panzerabschüsse.
## Die Einheit kann sofort verschwinden. Alles bleibt Kind des Wracks.
const FX = preload("res://scripts/fx.gd")
const Models = preload("res://scripts/models.gd")
const Detail = preload("res://scripts/faction_detail.gd")
const Flight = preload("res://scripts/wreck_flight.gd")
const Track = preload("res://scripts/wreck_track.gd")
const DT := 1.0/60.0
var chain := Track.new()
var flights := []
var hull: Node3D
var turret: Node3D
var model: String
var faction: String
var sc: float
var side: int
var outward: Vector3
var forward: Vector3
var seat: Vector3
var blasts := 0
var ignition: int
var tick := 0
var accumulator := 0.0
var rng := RandomNumberGenerator.new()

func setup(u,killer,ember: ShaderMaterial) -> Vector3:
	name = "TankWreck"
	hull = u.body
	turret = u.turret
	faction = u.def.faction
	model = u.def.model
	sc = hull.global_basis.x.length()
	rng.seed = int(u.get_meta("nid",0))*733 + model.hash()
	top_level = true
	hull.add_child(self)
	global_transform = Transform3D.IDENTITY
	forward = u.global_basis.z.normalized()
	var right: Vector3 = u.global_basis.x.normalized()
	var incoming: Vector3 = right*(2*u._track_side-1)
	if is_instance_valid(killer) and killer is Node3D and killer.is_inside_tree():
		incoming = killer.global_position-u.global_position
	side = int(incoming.dot(right)>=0.0)
	var end := 1.0 if incoming.dot(forward)>=0.0 else -1.0
	var sx := side*2-1
	outward = right*sx
	ignition = rng.randi_range(34,46)
	# Beim Westbund brennt die Heckkassette, beim Skorpion das Seitenfach.
	# Beim Bären und Koloss bricht der Turm aus dem Ring.
	seat = hull.to_local(turret.global_position)
	if faction=="west":
		seat = Vector3(sx*0.52,1.28,-1.23 if model=="tank" else -0.83)
	elif model=="flame_tank":
		seat = Vector3(sx*0.68,1.28,-1.38)
	elif faction=="shadow":
		seat = Vector3(sx*1.04,1.05,0.43*end)
	ember.set_shader_parameter("seat",hull.to_global(seat))
	ember.set_shader_parameter("span",sc)
	ember.set_shader_parameter("variant",rng.randf())
	ember.set_shader_parameter("paint",preload("res://scripts/bodywork.gd").PAINT[faction])
	for part in hull.find_children("*","GeometryInstance3D",true,false):
		if part is MeshInstance3D or part is MultiMeshInstance3D:
			part.material_overlay = null
			part.material_override = ember
	if u.model.has("pennant"):
		u.model.pennant.hide()
	if u.model.has("panels"):
		_break_skirt(u.model.panels[side],sx,end)
	chain.tear(u.model,side,end,outward,forward,sc)
	var jolt := hull.create_tween().set_trans(Tween.TRANS_QUAD)
	var y := hull.position.y
	jolt.tween_property(hull,"position:y",y+0.18*sc,0.12).set_ease(Tween.EASE_OUT)
	jolt.parallel().tween_property(hull,"rotation:z",hull.rotation.z-sx*0.055,0.27)
	jolt.tween_property(hull,"position:y",y-0.045*sc,0.18).set_ease(Tween.EASE_IN)
	return seat-Vector3.UP

func _break_skirt(panel: MeshInstance3D,sx: int,end: float) -> void:
	panel.hide()
	var count := 5 if faction=="shadow" else 6
	var pitch: float = Models.VEH[model].len*0.88/count
	var torn := rng.randi_range(2,4 if count==6 else 3)
	for i in count:
		var j := count-1-i if end>0.0 else i
		var piece := MeshInstance3D.new()
		piece.mesh = Detail.wreck_plate(faction,sx,count,i,pitch)
		var dy := 0.055*sin(4.0*i) if faction=="shadow" else 0.0
		var local := Vector3(sx*0.036,dy,pitch*(i-(count-1.0)*0.5))
		var pose := panel.global_transform*Transform3D(Basis.IDENTITY,local)
		if j>=torn:
			# Die letzte Befestigung gibt nur teilweise nach.
			hull.add_child(piece)
			piece.global_transform = pose
			if j==torn:
				piece.translate_object_local(Vector3(sx*0.14,-0.13,0))
				piece.rotate_object_local(Vector3.UP,sx*end*0.56)
				piece.rotate_object_local(Vector3.BACK,-sx*0.49)
			continue
		add_child(piece)
		piece.global_transform = pose
		if j==0:
			piece.add_to_group("loose_panel")
		var splay := (1.1-j)*end*1.45
		var v := outward*rng.randf_range(1.65,3.55)+Vector3.UP*rng.randf_range(4.8,7.5)+forward*splay
		var spin := forward*rng.randf_range(6.0,12.0)*sx+Vector3.UP*rng.randf_range(-6.0,6.0)
		var face := sx if j%2==0 else -sx
		var flat := Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Vector3.BACK,face*PI/2)
		flights.append(Flight.new(piece,v*sqrt(sc),spin,flat.scaled(pose.basis.get_scale()),0.11,false))

func _ignite() -> void:
	blasts += 1
	FX.cookoff(hull.to_global(seat),faction,model,blasts==1)
	if blasts!=1:
		return
	var sx := side*2-1
	if faction=="red" and model!="flame_tank":
		turret.reparent(self,true)
		# Die Besatzung weicht schräg nach vorn aus. Der Turm schlägt
		# hinter dem Fahrzeug auf, das Rohr quer zum Fluchtweg.
		var v := outward*2.35+Vector3.UP*7.65-forward*rng.randf_range(2.42,3.08)
		var spin := forward*sx*4.3+Vector3.UP*2.7
		var rest := Basis(Vector3.UP,atan2(forward.x,forward.z)+sx*2.12)
		rest = rest*Basis(Vector3.BACK,-sx*0.58)*Basis(Vector3.RIGHT,-0.08)
		flights.append(Flight.new(turret,v*sqrt(sc),spin,rest.scaled(turret.global_basis.get_scale()),0.33,true))
		_open_ring()
	else:
		var slump := turret.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var tilt := Vector3(0.14,0.24*sx,-0.075*sx)
		if faction=="shadow":
			tilt = Vector3(0.20,-0.64*sx,-0.29*sx)
		elif model=="flame_tank":
			tilt = Vector3(-0.18,0.52*sx,0.19*sx)
		slump.tween_property(turret,"rotation",turret.rotation+tilt,0.45)
		slump.parallel().tween_property(turret,"position:y",-0.12,0.42).as_relative()

func _open_ring() -> void:
	var steel := Models.mat(Color("#625044"),0.64,0.73)
	var black := Models.mat(Color("#0c0a08"),0.19,0.94)
	var r := 1.07 if model=="heavy_tank" else 0.86
	Models.cyl(hull,r,r,0.21,seat,steel,Vector3.ZERO,28)
	Models.cyl(hull,r*0.84,r*0.84,0.025,seat+Vector3.UP*0.11,black,Vector3.ZERO,28)
	for i in 8:
		var a := i*TAU/8
		var p := seat+Vector3(sin(a)*r*0.93,0.16,cos(a)*r*0.93)
		Models.cyl(hull,0.04,0.06,rng.randf_range(0.11,0.28),p,steel,Vector3(0,a,0.22),6)

func _process(delta: float) -> void:
	accumulator += minf(delta,0.25)
	while accumulator>=DT:
		accumulator -= DT
		tick += 1
		if tick==ignition or (model=="heavy_tank" and tick==ignition+24):
			_ignite()
		for piece in flights:
			piece.step()
		if tick<=144:
			chain.step()
	if tick<=160:
		chain.publish()
	if tick>=210:
		# Jetzt sinken auch die ruhenden Teile mit der Wanne ins Erdreich.
		var tf := global_transform
		top_level = false
		global_transform = tf
		set_process(false)
