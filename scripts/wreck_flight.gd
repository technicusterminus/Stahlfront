extends RefCounted
## Ballistische Trümmer für die Nahansicht. Die Drehung läuft im Weltraum
## unabhängig vom Ruck der Wanne weiter. Lagen nach dem Aufprall folgen
## der Geländenormalen. Es entstehen keine Hindernisse für Einheiten.
const FX = preload("res://scripts/fx.gd")
const DT := 1.0/60.0
var node: Node3D
var velocity: Vector3
var spin: Vector3
var rest: Basis
var clearance: float
var sc: float
var impacts := 0
var settled := false
var heavy: bool

func _init(piece: Node3D,v: Vector3,omega: Vector3,ground_pose: Basis,height: float,large: bool) -> void:
	node = piece
	velocity = v
	spin = omega
	rest = ground_pose
	sc = node.global_basis.x.length()
	clearance = height*sc
	heavy = large

func step() -> void:
	if settled or not is_instance_valid(node):
		return
	var tf := node.global_transform
	velocity.y -= 13.8*DT
	tf.origin += velocity*DT
	if impacts==0:
		tf.basis = Basis(spin.normalized(),spin.length()*DT)*tf.basis
	else:
		var rotation := tf.basis.orthonormalized().slerp(rest.orthonormalized(),0.23)
		tf.basis = rotation.scaled(rest.get_scale())
	var floor_y: float = Game.terrain.ground_y(tf.origin.x,tf.origin.z)+clearance
	if tf.origin.y<=floor_y and velocity.y<=0.0:
		tf.origin.y = floor_y
		var n: Vector3 = Game.terrain.normal_at(tf.origin.x,tf.origin.z).normalized()
		if impacts==0:
			rest = Basis(Quaternion(Vector3.UP,n))*rest
			if Game.is_visible_cell(tf.origin):
				FX.dust(tf.origin,(1.18 if heavy else 0.37)*sc)
		impacts += 1
		var descent := maxf(-velocity.dot(n),0.0)
		velocity = velocity.slide(n)*0.46+n*descent*(0.15 if heavy else 0.29)
		if descent<1.4 or impacts>=3:
			tf.basis = rest
			settled = true
	node.global_transform = tf
