extends RefCounted
## Bleibende Kettenabdrücke. Ein Randpixel je Seite lässt den Shader auch
## über Kachelgrenzen hinweg linear filtern. Nur befahrene Kacheln speichern.
const TILE := 48
const PROFILE_LENGTH := 1.26 # sechs Stege im Geländeshader
const FORMAT := Image.FORMAT_RGBA8
var _scale: int
var _span: int
var _cols: int
var _half: float
var _tiles := {}
var _dirty := {}
var _materials: Array[ShaderMaterial] = []
var _texture: Texture2DArray
var _channel := "rut"

static func density(size: int) -> int:
	return 6 if size<=384 else (5 if size<=480 else 4)

func setup(size: int,channel := "rut") -> void:
	_channel = channel
	_scale = density(size) if channel=="rut" else 4
	_span = TILE*_scale
	_cols = ceili(float(size)/TILE)
	_half = size*0.5

func bind(mat: ShaderMaterial) -> void:
	_materials.append(mat)
	if _texture!=null:
		_attach(mat)

func _attach(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(_channel+"_map",_texture)
	mat.set_shader_parameter(_channel+"_grid",Vector3(TILE,_span,_cols))

func upload() -> void:
	if _dirty.is_empty():
		return
	if DisplayServer.get_name()!="headless":
		if _texture==null:
			var empty := Image.create(_span+2,_span+2,false,FORMAT)
			var layers: Array[Image] = []
			for index in _cols*_cols:
				layers.append(_tiles.get(index,empty))
			_texture = Texture2DArray.new()
			if _texture.create_from_images(layers)!=OK:
				push_error("Textur der Kettenspuren konnte nicht angelegt werden")
				_texture = null
				_dirty.clear()
				return
			for mat in _materials:
				_attach(mat)
		else:
			for index in _dirty:
				_texture.update_layer(_tiles[index],index)
	_dirty.clear()

## R Querschnitt, G Eindringtiefe, BA zyklische Wegkoordinate. So lassen
## sich auch schmale Greifstege in Kurven ohne sichtbare Naht auflösen.
func stroke(start: Vector2, end: Vector2, width: float, depth: float, phase: float) -> void:
	var a := (start+Vector2.ONE*_half)*_scale
	var b := (end+Vector2.ONE*_half)*_scale
	var reach := maxf(1.05,width*_scale*0.5)
	var pad := Vector2.ONE*(reach+1.6)
	var first := Vector2i((a.min(b)-pad)/_span).max(Vector2i.ZERO)
	var last := Vector2i((a.max(b)+pad)/_span).min(Vector2i.ONE*(_cols-1))
	for z in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var index := z*_cols+x
			if not _tiles.has(index):
				_tiles[index] = Image.create(_span+2,_span+2,false,FORMAT)
			var offset := Vector2(x,z)*_span-Vector2.ONE
			_paint(_tiles[index],a-offset,b-offset,reach,depth,phase)
			_dirty[index] = true

func _paint(img: Image,a: Vector2,b: Vector2,r: float,depth: float,phase: float) -> void:
	var dir := (b-a).normalized()
	var length := a.distance_to(b)
	var pad := Vector2.ONE*(r+0.65)
	var lo := Vector2i((a.min(b)-pad).floor()).max(Vector2i.ZERO)
	var hi := Vector2i((a.max(b)+pad).ceil()).min(img.get_size())
	var pressure := clampf(depth/0.24,0.0,1.0)
	for y in range(lo.y,hi.y):
		for x in range(lo.x,hi.x):
			var p := Vector2(x+0.5,y+0.5)-a
			var d := dir.dot(p)
			var dist := (p-dir*clampf(d,0.0,length)).length()
			if dist>=r+0.61:
				continue
			var weight := 1.0-smoothstep(0.0,r+0.61,dist)
			var old := img.get_pixel(x,y)
			if weight<old.r-0.002:
				continue
			var angle := (phase+d/_scale)*TAU/PROFILE_LENGTH
			img.set_pixel(x,y,Color(weight,maxf(old.g,pressure*weight),
				weight*(0.5+0.5*cos(angle)),weight*(0.5+0.5*sin(angle))))

func sample(at: Vector2) -> Color:
	var p := Vector2i(((at+Vector2.ONE*_half)*_scale).floor())
	if p.x<0 or p.y<0 or p.x>=_cols*_span or p.y>=_cols*_span:
		return Color.TRANSPARENT
	var img: Image = _tiles.get((p.y/_span)*_cols+p.x/_span)
	return img.get_pixel(p.x%_span+1,p.y%_span+1) if img!=null else Color.TRANSPARENT

func capture() -> Dictionary:
	var data := {}
	for index in _tiles:
		data[index] = _tiles[index].get_data()
	return data

static func valid(data: Variant,size: int,channel := "rut") -> bool:
	if not data is Dictionary:
		return false
	var cols := ceili(float(size)/TILE)
	var side := TILE*(density(size) if channel=="rut" else 4)+2
	for key in data:
		if not key is int or key<0 or key>=cols*cols or not data[key] is PackedByteArray or data[key].size()!=side*side*4:
			return false
	return true

func restore(data: Dictionary) -> void:
	for index in data:
		_tiles[index] = Image.create_from_data(_span+2,_span+2,false,FORMAT,data[index])
		_dirty[index] = true
	upload()
