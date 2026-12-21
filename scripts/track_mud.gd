extends MultiMeshInstance3D
## Ein gemeinsamer Vorrat für alle sichtbaren Ketten. Die Klumpen bleiben
## nach dem Abwurf in Weltkoordinaten, die Uhr ist dieselbe wie im Gefecht.
const CAP := 240
const GRAVITY := 9.81
const FADE := 0.62

class Clod:
	var start: Vector3
	var velocity: Vector3
	var axis: Vector3
	var spin: float
	var size: Vector3
	var tint: Color
	var birth: float
	var landed := -1.0

var _pool: Array[Clod] = []
var count := 0
var _rng := RandomNumberGenerator.new()
var _last_time := -1.0

static func kick(pos: Vector3,forward: Vector3,outward: Vector3,speed: float,wet: float,scale: float) -> void:
	if Game.fx_root==null or Game.cam.cam.global_position.distance_squared_to(pos)>60.0*60.0:
		return
	if not Game.is_visible_cell(pos) or Game.on_road(pos) or not Game.cam.cam.is_position_in_frustum(pos):
		return
	var mud = Game.fx_root.get_node_or_null("TrackMud")
	if mud==null:
		mud = new()
		mud.name = "TrackMud"
		Game.fx_root.add_child(mud)
	mud.scatter(pos,forward,outward,speed,wet,scale,Game.time)

func _ready() -> void:
	_rng.seed = 713
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _clump()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	# Quell- und Landepunkte in Weltkoordinaten. Kein Neuaufbau der
	# Begrenzung und kein eigener Physikkörper pro Stück.
	var span: float = Game.HALF+12.0
	custom_aabb = AABB(Vector3(-span,-8,-span),Vector3(2*span,64,2*span))
	set_process(false)

func _clump() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 7
	sphere.rings = 3
	var arr := sphere.get_mesh_arrays()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for index in arr[Mesh.ARRAY_INDEX]:
		var p: Vector3 = arr[Mesh.ARRAY_VERTEX][index]
		var lump := 1.0+0.21*sin(p.x*11.0+cos(p.y*8.0))*cos(p.z*9.0+p.y)
		st.add_vertex(p*lump)
	st.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.35
	material.metallic_specular = 0.33
	st.set_material(material)
	return st.commit()

func scatter(pos: Vector3,forward: Vector3,outward: Vector3,speed: float,wet: float,scale: float,now: float) -> void:
	var pace := clampf(speed/5.0,0.0,1.0)
	var burst := roundi(2.0+wet*pace*5.0)
	for i in mini(burst,CAP-count):
		if count==_pool.size():
			_pool.append(Clod.new())
		var c := _pool[count]
		c.birth = now
		c.landed = -1.0
		c.start = pos+outward*_rng.randf_range(-0.07,0.31)*scale
		var strength := _rng.randf_range(0.41,1.11)
		c.velocity = -forward*_rng.randf_range(0.36,1.74)*pace+outward*_rng.randf_range(0.32,2.1)
		c.velocity.y = strength*(1.13+3.26*pace)
		c.spin = _rng.randf_range(6.0,16.0)
		c.axis = Vector3(_rng.randf_range(-1,1),0.46,_rng.randf_range(-1,1)).normalized()
		var diameter := _rng.randf_range(0.025,0.083)*scale*(1.26 if i==0 else 0.75)
		c.size = Vector3(diameter,diameter*_rng.randf_range(0.42,0.90),diameter*1.53)
		c.tint = Color(0.19,0.101,0.054).lerp(Color(0.045,0.022,0.010),_rng.randf_range(0.20,0.96))
		count += 1
	set_process(true)

func _process(_delta: float) -> void:
	advance(Game.time,Game.terrain)

func advance(now: float,terrain) -> void:
	if now==_last_time:
		return
	_last_time = now
	var i := 0
	while i<count:
		var c := _pool[i]
		var t := now-c.birth
		if t<0.0 or t>2.3 or (c.landed>=0.0 and now-c.landed>=FADE):
			count -= 1
			_pool[i] = _pool[count]
			_pool[count] = c
			continue
		var p := c.start
		var size := c.size
		var rotation := Basis(c.axis,t*c.spin)
		if c.landed<0.0:
			p += c.velocity*t-Vector3.UP*(0.5*GRAVITY*t*t)
			var floor_y: float = terrain.ground_y(p.x,p.z)
			if p.y<=floor_y+0.012:
				c.landed = now
				p.y = floor_y+0.012
				c.start = p
		if c.landed>=0.0:
			var fade := 1.0-smoothstep(0.06,FADE,now-c.landed)
			size *= Vector3(1.63,0.29,1.35)*fade
			rotation = Basis(Vector3.UP,c.spin)
		multimesh.set_instance_transform(i,Transform3D(rotation*Basis.from_scale(size),p))
		multimesh.set_instance_color(i,c.tint)
		i += 1
	multimesh.visible_instance_count = count
	if count==0:
		set_process(false)
