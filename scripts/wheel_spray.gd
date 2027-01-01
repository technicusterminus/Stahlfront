extends MultiMeshInstance3D
## Gemeinsamer Vorrat für abreißende Wasserfächer und einzelne Tropfen.
## Die Grafik benutzt nur die Gefechtsuhr und einen eigenen Zufallsgenerator.
const CAP := 1152
const FANS := 48
const GRAVITY := 9.81

class Drop:
	var pos: Vector3
	var velocity: Vector3
	var birth: float
	var diameter: float
	var tint: Color

var drops: Array[Drop] = []
var count := 0
var fans := MultiMeshInstance3D.new()
var births := PackedFloat64Array()
var power := PackedFloat32Array()
var arc := PackedFloat32Array()
var slot := 0
var rng := RandomNumberGenerator.new()

static func emit_at(point: Vector3,forward: Vector3,outward: Vector3,speed: float,depth: float,tracks: bool) -> void:
	if DisplayServer.get_name()=="headless" or Game.fx_root==null or Game.cam.cam.global_position.distance_squared_to(point)>55.0*55.0:
		return
	if not Game.cam.cam.is_position_in_frustum(point):
		return
	var spray = Game.fx_root.get_node_or_null("WheelSpray")
	if spray==null:
		spray = new()
		spray.name = "WheelSpray"
		Game.fx_root.add_child(spray)
	spray.scatter(point,forward,outward,speed,depth,tracks,Game.time)

func _ready() -> void:
	rng.seed = 7821
	var sphere := SphereMesh.new()
	sphere.radial_segments = 6
	sphere.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.095
	mat.metallic_specular = 0.91
	mat.emission_enabled = true
	mat.emission = Color(0.10,0.135,0.15)
	sphere.material = mat
	multimesh = _batch(sphere,CAP,true)
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var span: float = Game.HALF+12.0
	custom_aabb = AABB(Vector3(-span,-8,-span),Vector3(2*span,64,2*span))
	var sheet := PlaneMesh.new()
	sheet.subdivide_width = 16
	sheet.subdivide_depth = 8
	var spray := ShaderMaterial.new()
	spray.shader = preload("res://shaders/wheel_spray.gdshader")
	sheet.material = spray
	fans.multimesh = _batch(sheet,FANS,false)
	fans.cast_shadow = cast_shadow
	fans.custom_aabb = custom_aabb
	add_child(fans)
	births.resize(FANS)
	births.fill(-1.0)
	power.resize(FANS)
	arc.resize(FANS)
	set_process(false)

func _batch(mesh: Mesh,limit: int,colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = not colors
	mm.mesh = mesh
	mm.instance_count = limit
	return mm

func scatter(point: Vector3,forward: Vector3,outward: Vector3,speed: float,depth: float,tracks: bool,now: float) -> void:
	var pace := clampf(speed/4.0,0.0,1.30)
	var strength := pace*sqrt(clampf(depth/0.09,0.0,1.0))*(1.1 if tracks else 0.77)
	var start := point+outward*(0.21 if tracks else 0.08)
	if strength>0.22:
		births[slot] = now
		power[slot] = strength
		arc[slot] = rng.randf()
		fans.multimesh.set_instance_transform(slot,Transform3D(Basis(outward,Vector3.UP,forward),start))
		slot = (slot+1)%FANS
	for j in mini(CAP-count,roundi(4+60*strength)):
		if count==drops.size():
			drops.append(Drop.new())
		var d := drops[count]
		d.birth = now
		d.pos = start+forward*rng.randf_range(-0.2,0.24)
		d.velocity = outward*rng.randf_range(1.05,4.55)+forward*rng.randf_range(-1.45,2.1)
		d.velocity.y = rng.randf_range(1.35,5.25)
		d.velocity *= strength
		d.diameter = rng.randf_range(0.005,0.021)*(0.55+0.58*strength)
		d.tint = Color(0.26,0.29,0.31,0.41).lerp(Color(0.80,0.91,0.98,0.85),rng.randf())
		count += 1
	set_process(true)

func _process(_dt: float) -> void:
	advance(Game.time,Game.terrain)

func advance(now: float,t) -> void:
	var active := false
	for i in FANS:
		if births[i]<0.0:
			continue
		var age := now-births[i]
		if age<0 or age>0.72*power[i]:
			fans.multimesh.set_instance_custom_data(i,Color.TRANSPARENT)
			births[i] = -1.0
			continue
		active = true
		fans.multimesh.set_instance_custom_data(i,Color(age,power[i],arc[i],1.0))
	var i := 0
	while i<count:
		var d := drops[i]
		var age := now-d.birth
		var pos := d.pos+d.velocity*age-Vector3.UP*(0.5*GRAVITY*age*age)
		var v := d.velocity-Vector3.UP*GRAVITY*age
		var floor_y: float = t.ground_y(pos.x,pos.z)
		if pos.y<=floor_y+0.30:
			var soil: Vector2 = t.furrows.sample(pos.x,pos.z)
			floor_y += soil.y-soil.x
		if age<0.0 or age>1.8 or (age>0.04 and pos.y<=floor_y):
			count -= 1
			drops[i] = drops[count]
			drops[count] = d
			continue
		var shape := Vector3(1,1,1.0+v.length()*0.68)*d.diameter
		var basis := Basis.looking_at(v,Vector3.UP)*Basis.from_scale(shape)
		multimesh.set_instance_transform(i,Transform3D(basis,pos))
		multimesh.set_instance_color(i,d.tint)
		i += 1
	multimesh.visible_instance_count = count
	set_process(active or count>0)
