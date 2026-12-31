extends RefCounted
## Die Gelenke der abgeworfenen Kette bewegen sich im Weltraum. Die Glieder
## bleiben im vorhandenen MultiMesh, auch beim Falken mit zwei Ketten darin.
var view: MultiMeshInstance3D
var indices := PackedInt32Array()
var points := PackedVector3Array()
var previous := PackedVector3Array()
var pitch: float
var width: float
var size: float
var axle: Vector3
var winding: float
var side: int

func tear(model: Dictionary,which: int,end: float,outward: Vector3,forward: Vector3,sc: float) -> void:
	var falke := model.has("track_visual")
	var track = model.get("track_visual",model.get("track_belt"))
	if track==null:
		return
	side = which
	size = sc
	# Aus der unverkürzten Schleife starten, auch nach einem Kettenschaden.
	track.set_damage(0,side)
	var mm: MultiMesh = track._tracks if falke else track._sides[side].mm
	for node in track.get_children():
		if node is MultiMeshInstance3D and node.multimesh==mm:
			view = node
			break
	if not view:
		return
	var count := mm.instance_count/2 if falke else mm.instance_count
	var first := side*count if falke else 0
	var tf := view.global_transform
	pitch = sc*(track.LINK_PITCH if falke else track._sides[side].loop/count)
	width = tf.basis.x.length()
	axle = tf.basis.x.normalized()
	winding = -1.0 if falke else 1.0
	# Die aktuelle Kettenphase bestimmt, welches Glied am Umlenkrad sitzt.
	var tip := 0
	var reach := -INF
	for i in count:
		var z := mm.get_instance_transform(first+i).origin.z*end
		if z>reach:
			reach = z
			tip = i
	var half := roundi(count*0.177)
	for i in range(-half,half+1):
		var index := first+posmod(tip+i,count)
		indices.append(index)
		var pose := tf*mm.get_instance_transform(index)
		var edge := pose.basis.z.normalized()*winding*pitch*0.5
		points.append(pose.origin-edge)
		if i==half:
			points.append(pose.origin+edge)
	# Die oberen Glieder schnellen aus der Führung, der untere Strang schleift.
	for p in points:
		var rise := clampf((p.y-Game.terrain.ground_y(p.x,p.z))/sc,0.0,1.0)
		var kick := outward*(1.9+rise*2.7)+forward*end*(0.6+rise*1.6)+Vector3.UP*(0.4+rise*5.4)
		previous.append(p-kick*sc/60.0)
	view.custom_aabb = AABB(Vector3(-16,-4,-10),Vector3(32,14,20))

func step() -> void:
	if not is_instance_valid(view):
		return
	for i in points.size():
		var p := points[i]
		points[i] += (p-previous[i])*0.988+Vector3.DOWN*(12.0/3600.0)
		previous[i] = p
	# Abstandszwang zwischen benachbarten Bolzen, danach Bodenkontakt
	# mit Reibung. Kein Physikkörper greift in die Gefechtssimulation ein.
	for iteration in 5:
		for i in indices.size():
			var d := points[i+1]-points[i]
			var correction := d*(0.5-0.5*pitch/maxf(d.length(),0.0001))
			points[i] += correction
			points[i+1] -= correction
	for i in points.size():
		var p := points[i]
		var floor_y: float = Game.terrain.ground_y(p.x,p.z)+0.078*size
		if p.y<floor_y:
			var v := p-previous[i]
			points[i].y = floor_y
			previous[i] = points[i]-Vector3(v.x*0.77,-v.y*0.19,v.z*0.77)

func publish() -> void:
	if not is_instance_valid(view):
		return
	var inverse := view.global_transform.affine_inverse()
	for i in indices.size():
		var a := points[i]
		var b := points[i+1]
		var tangent := (b-a).normalized()*winding
		var up := tangent.cross(axle)
		if up.length_squared()<0.001:
			up = Vector3.UP
		up = up.normalized()
		var basis := Basis(up.cross(tangent)*width,up*size,tangent*size)
		view.multimesh.set_instance_transform(indices[i],inverse*Transform3D(basis,(a+b)*0.5))
