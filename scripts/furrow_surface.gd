extends RefCounted
## Befahrene 8-m-Felder ersetzen lokal das Metergitter. Alle Felder teilen
## ein Netz mit 12,5 cm Abstand und dasselbe Material wie das Gelände.
const SPAN := 8
const PIXELS := 32
var cells := {}
var _pending: Array[Vector2i] = []
var _mask: Image
var _active: ImageTexture
var _grid: PlaneMesh
var _n: int
var _mat: ShaderMaterial
var _base: ImageTexture

func setup(size: int,mat: ShaderMaterial,shade: PackedColorArray,heights: PackedFloat32Array,norms: PackedVector3Array) -> void:
	_n = size/SPAN
	if DisplayServer.get_name()=="headless":
		return
	_mat = mat
	var samples := PackedColorArray()
	samples.resize(heights.size())
	for i in samples.size():
		samples[i] = Color(heights[i],norms[i].x,norms[i].z,shade[i].r)
	var img := Image.create_from_data(size+1,size+1,false,Image.FORMAT_RGBAF,samples.to_byte_array())
	_base = ImageTexture.create_from_image(img)
	_mask = Image.create(_n,_n,false,Image.FORMAT_R8)
	_active = ImageTexture.create_from_image(_mask)
	_grid = PlaneMesh.new()
	_grid.size = Vector2.ONE*SPAN
	_grid.subdivide_width = SPAN*8-1
	_grid.subdivide_depth = SPAN*8-1
	_mat.set_shader_parameter("coarse_samples",_base)
	_mat.set_shader_parameter("fine_cells",_active)

func mark(x: int,y: int) -> void:
	for row in range(maxi(0,(y-1)/PIXELS),mini(_n,(y+1)/PIXELS+1)):
		for col in range(maxi(0,(x-1)/PIXELS),mini(_n,(x+1)/PIXELS+1)):
			add(Vector2i(col,row))

func add(cell: Vector2i) -> void:
	if not cells.has(cell):
		cells[cell] = true
		_pending.append(cell)

func flush(t) -> void:
	if _pending.is_empty():
		return
	if _mat!=null:
		for cell in _pending:
			var center: Vector2 = (Vector2(cell)+Vector2.ONE*0.5)*SPAN-Vector2.ONE*(t.SIZE*0.5)
			var patch := MeshInstance3D.new()
			patch.mesh = _grid
			patch.material_override = _mat
			patch.set_instance_shader_parameter("fine_surface",true)
			patch.position = Vector3(center.x,0.0,center.y)
			patch.custom_aabb = AABB(Vector3(-SPAN*0.5,-12,-SPAN*0.5),Vector3(SPAN,56,SPAN))
			t.add_child(patch)
			_mask.set_pixelv(cell,Color.WHITE)
		_active.update(_mask)
	_pending.clear()

func weather(time: float,wet: float) -> void:
	if _mat!=null and not cells.is_empty():
		_mat.set_shader_parameter("furrow_weather",Vector2(time,wet))
