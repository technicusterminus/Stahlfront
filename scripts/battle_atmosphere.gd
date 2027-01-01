extends Node3D
## Lokale Grafik pro Karte. Keine Änderung der Kampfwerte und des Simulationszufalls.
const MAX_MARKS := 32
const MAX_FRONTS := 6
const LIFE := 38.0
var texture: ImageTexture
var fences = preload("res://scripts/fence_breaks.gd").new()
var scars = preload("res://scripts/ground_scars.gd").new()
var ruts = preload("res://scripts/track_ruts.gd").new()
var _image: Image
var _scale: float
var _marks: Array[Vector4] = []
var _brushes := {}
var _fronts := []
var _next := -1.0
var _volume: BoxMesh

func setup(size: int) -> void:
	scars.setup(size)
	ruts.setup(size)
	var pixels := mini(size * 2, 512)
	_scale = float(pixels)/size
	_image = Image.create(pixels, pixels, false, Image.FORMAT_RGBA8)
	_image.fill(Color.BLACK)
	texture = ImageTexture.create_from_image(_image)
	_volume = BoxMesh.new()
	_volume.size = Vector3(16, 6, 14)
	set_process(false)

func _on_land(at: Vector3, height: float) -> bool:
	if absf(at.x)>=Game.HALF or absf(at.z)>=Game.HALF or not Game.is_visible_cell(at):
		return false
	var ground: float = Game.terrain.height_at(at.x,at.z)
	return ground>Game.terrain.WATER_Y and absf(at.y-ground)<=height

func burn(at: Vector3, radius: float) -> void:
	if _on_land(at,2.0):
		scars.stamp(at,radius,false)
		set_process(true)

func blast(at: Vector3, size: float, crater := true) -> void:
	if size < 0.85 or not _on_land(at,minf(size+1.0,3.0)):
		return
	scars.stamp(at,size*1.52,crater)
	fences.blast(at,size*1.35)
	if _marks.size() >= MAX_MARKS:
		_marks.pop_front()
	_marks.append(Vector4(at.x,at.z,clampi(roundi(size*2.0*_scale),3,16),Game.time))
	set_process(true)

## Mehrere Treffer im selben Abschnitt verdichten den Dunst. Die Wolke folgt
## der Front nur langsam und löst sich bei abreißendem Kontakt wieder auf.
func hit(at: Vector3) -> void:
	if not Game.is_visible_cell(at) or Game.cam == null or Game.cam.cam.global_position.distance_squared_to(at) > 125.0*125.0:
		return
	var y: float = Game.terrain.height_at(at.x,at.z)
	if y < Game.terrain.WATER_Y or at.y > y + 3.0:
		return
	at.y = y
	var nearest := 10.0*10.0
	var zone: Dictionary = {}
	for f in _fronts:
		var d := at.distance_squared_to(f.center)
		if d < nearest:
			nearest = d
			zone = f
	if zone.is_empty():
		if _fronts.size() >= MAX_FRONTS:
			return
		zone = {"center":at, "heat":0.0, "last":Game.time, "cloud":null, "flare":0.0}
		_fronts.append(zone)
		set_process(true)
	zone.center = zone.center.lerp(at,0.14)
	zone.heat = minf(zone.heat+1.0,12.0)
	zone.last = Game.time
	zone.flare = 1.0
	if zone.heat >= 4.0 and zone.cloud == null:
		var cloud := MeshInstance3D.new()
		cloud.mesh = _volume
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/battle_haze.gdshader")
		m.set_shader_parameter("noise_tex",Game.terrain.mat.get_shader_parameter("noise_tex"))
		m.set_shader_parameter("fog_tex",Game.fog_tex)
		m.set_shader_parameter("phase",fposmod(at.x * 0.29 + at.z, 6.28))
		m.set_shader_parameter("radii",_volume.size * 0.5)
		cloud.material_override = m
		add_child(cloud)
		cloud.global_position = zone.center + Vector3.UP*1.15
		zone.cloud = cloud

func _process(_delta: float) -> void:
	advance(Game.time)

func advance(now: float) -> void:
	if now < _next:
		return
	var dt := clampf(now-(_next-0.1),0.0,0.5)
	_next = now + 0.1
	scars.upload()
	ruts.upload()
	get_parent().furrows.upload(get_parent())
	for i in range(_fronts.size()-1,-1,-1):
		var f: Dictionary = _fronts[i]
		var cloud: MeshInstance3D = f.cloud
		if now-f.last > 6.0 or not Game.is_visible_cell(f.center):
			if cloud != null:
				cloud.queue_free()
			_fronts.remove_at(i)
			continue
		f.heat = maxf(0.0, f.heat - 1.65*dt)
		if cloud != null:
			var age: float = now-f.last
			var destination: Vector3 = f.center + Vector3.UP*1.45 + Vector3(0.86,0.35,0.32)*age
			cloud.global_position = cloud.global_position.lerp(destination,minf(1.0,dt*2.0))
			var density := smoothstep(0.0,11.0,f.heat)*(1.0-smoothstep(2.0,6.0,age))
			cloud.material_override.set_shader_parameter("density",density)
			cloud.material_override.set_shader_parameter("flare",f.flare)
			f.flare *= 0.38
	if not _marks.is_empty():
		_redraw(now)
	if _marks.is_empty() and _fronts.is_empty():
		set_process(false)

func _redraw(now: float) -> void:
	_image.fill(Color.BLACK)
	while not _marks.is_empty() and now-_marks.front().w >= LIFE:
		_marks.pop_front()
	for mark in _marks:
		var age := now-mark.w
		var stage := mini(6,int(age*6.0)) + roundi(smoothstep(12.0,LIFE,age)*10.0)
		var radius := int(mark.z)
		var key := Vector2i(radius,stage)
		if not _brushes.has(key):
			_brushes[key] = _brush(radius,stage)
		var stamp: Image = _brushes[key]
		var point := Vector2i((Vector2(mark.x,mark.y)*_scale).round()) + Vector2i.ONE*(_image.get_width()/2-radius)
		_image.blend_rect(stamp,Rect2i(Vector2i.ZERO,stamp.get_size()),point)
	texture.update(_image)

## Rot enthält Brandspuren, Grün die kurze, weiter laufende Druckwelle.
func _brush(radius: int, stage: int) -> Image:
	var side := 2*radius + 1
	var brush := Image.create(side,side,false,Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var offset := Vector2(x-radius,y-radius)
			var angle := offset.angle()
			var d := offset.length()/radius
			# Unregelmäßiger Auswurf, die Druckwelle bleibt kreisförmig.
			var edge := d * (1.0 + 0.12*sin(5.0*angle+radius) + 0.08*cos(9.0*angle))
			var ash := (1.0-smoothstep(0.18,0.87,edge)) * (1.0-maxf(0.0,stage-6)*0.1)
			var ripple := (1.0-smoothstep(0.0,0.38,absf(d-0.23-stage*0.13))) * (1.0-minf(1.0,stage/6.0))
			var strength := maxf(ash,ripple)
			if strength > 0.0:
				brush.set_pixel(x,y,Color(ash/strength,ripple/strength,0,strength))
	return brush
