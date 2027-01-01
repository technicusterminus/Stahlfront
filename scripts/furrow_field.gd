extends RefCounted
## Feines Höhenfeld für Fahrzeuge. Das grobe Raster für Krater, Schiffe und
## Fußtruppen bleibt unverändert. Sicht und Grafikoptionen ändern nur die Kopie.
const Atlas = preload("res://scripts/track_ruts.gd")
const Surface = preload("res://scripts/furrow_surface.gd")
const MAX_DEPTH := 0.30
const SCALE := 4
const REFILL := 18.0
const SIDE := Atlas.TILE*SCALE
var field = Atlas.new()
var shown = Atlas.new()
var surface = Surface.new()
var wet := 0.0
var clock := 0.0
var _width: int
var _half: float
var _cols: int

func setup(size: int) -> void:
	field.setup(size,"furrow")
	shown.setup(size,"furrow")
	_width = size*SCALE
	_half = size*0.5
	_cols = ceili(float(size)/Atlas.TILE)

func active() -> bool:
	return not field._tiles.is_empty()

func advance(now: float,rain: float) -> void:
	if now<=clock:
		return
	# Geschlossene Lösung für Regenzufluss und langsameres Versickern.
	var dt := now-clock
	clock = now
	wet = lerpf(wet,rain,1.0-exp(-dt/(8.0 if rain>wet else 35.0)))
	if wet<0.001:
		wet = 0.0
	surface.weather(clock,wet)

func upload(t) -> void:
	if shown._dirty.is_empty():
		return
	shown.upload()
	surface.flush(t)

## R bleibende Tiefe, G Rückhaltevermögen der Mulde.
## BA Zeit der letzten Wasserverdrängung in halben Sekunden.
func cut(t,start: Vector2,end: Vector2,width: float,pressure: float,seen: bool) -> void:
	if pressure<0.018:
		return
	var a := (start+Vector2.ONE*_half)*SCALE
	var b := (end+Vector2.ONE*_half)*SCALE
	var r := maxf(1.1,width*SCALE*0.55)
	var dir := (b-a).normalized()
	var length := a.distance_to(b)
	var pad := Vector2.ONE*(r+0.55)
	var lo := Vector2i((a.min(b)-pad).floor()).max(Vector2i.ZERO)
	var hi := Vector2i((a.max(b)+pad).ceil()).min(Vector2i.ONE*_width)
	var stamp := mini(65535,int(clock*2.0))
	var center := (start+end)*0.5
	var slope: float = t.normal_at(center.x,center.y).y
	# Auf abschüssigem Boden läuft das Wasser ab.
	var retain := smoothstep(0.958,0.999,slope)
	for y in range(lo.y,hi.y):
		for x in range(lo.x,hi.x):
			var p := Vector2(x+0.5,y+0.5)-a
			var d := (p-dir*clampf(dir.dot(p),0.0,length)).length()
			var shape := 1.0-smoothstep(0.38*r,r+0.48,d)
			if shape<=0.01:
				continue
			var world := Vector3((x+0.5)/SCALE-_half,0,(y+0.5)/SCALE-_half)
			var ground: float = t.height_at(world.x,world.z)
			if Game.on_road(world) or ground<=t.WATER_Y+0.15:
				continue
			var index := (y/SIDE)*_cols+x/SIDE
			var px := x%SIDE+1
			var py := y%SIDE+1
			var old := _tile(field,index).get_pixel(px,py)
			var last := old.b8+old.a8*256
			var depth := pressure*0.84*shape
			# Ein Abdruck besteht aus überlappenden Segmenten. Erst eine
			# weitere Überfahrt vertieft ihn und verdrängt das Wasser erneut.
			if old.r>0.0 and stamp-last>=4:
				depth = maxf(depth,old.r*MAX_DEPTH+pressure*0.24*shape)
			else:
				depth = maxf(depth,old.r*MAX_DEPTH)
			depth = minf(depth,minf(MAX_DEPTH,ground-t.WATER_Y))
			if depth<0.002:
				continue
			# Unebenheiten und versickerungsfähige Stellen in Weltkoordinaten.
			var clay := 0.53+0.25*sin(world.x*3.1+world.z*1.83)+0.22*sin(world.z*4.29-world.x*2.52)
			var level := retain*(0.62+0.34*clay)
			var value := Color8(roundi(depth/MAX_DEPTH*255),roundi(level*255),stamp%256,stamp/256)
			_store(field,x,y,value)
			if seen and Game.is_visible_cell(world):
				_store(shown,x,y,value)
				surface.mark(x,y)
	if seen and not shown._dirty.is_empty():
		t.battle.set_process(true)

func _tile(atlas,index: int) -> Image:
	var img: Image = atlas._tiles.get(index)
	if img==null:
		img = Image.create(SIDE+2,SIDE+2,false,Image.FORMAT_RGBA8)
		atlas._tiles[index] = img
	return img

# Das Randpixel jeder Nachbarkachel enthält denselben Wert.
func _store(atlas,x: int,y: int,value: Color) -> void:
	for row in range(maxi(0,(y-1)/SIDE),mini(_cols,(y+1)/SIDE+1)):
		for col in range(maxi(0,(x-1)/SIDE),mini(_cols,(x+1)/SIDE+1)):
			var index := row*_cols+col
			_tile(atlas,index).set_pixel(x-col*SIDE+1,y-row*SIDE+1,value)
			if atlas==shown:
				atlas._dirty[index] = true

## Bilineare Auflage. Wasserhöhe ist auf die tatsächlich freie Tiefe begrenzt.
func sample(x: float,z: float) -> Vector2:
	if not active() or absf(x)>=_half or absf(z)>=_half:
		return Vector2.ZERO
	var fx := (x+_half)*SCALE
	var fz := (z+_half)*SCALE
	var col := int(fx)/SIDE
	var row := int(fz)/SIDE
	var img: Image = field._tiles.get(row*_cols+col)
	if img==null:
		return Vector2.ZERO
	fx = fx-col*SIDE+0.5
	fz = fz-row*SIDE+0.5
	var ix := int(fx)
	var iz := int(fz)
	var a := img.get_pixel(ix,iz).lerp(img.get_pixel(ix+1,iz),fx-ix)
	var b := img.get_pixel(ix,iz+1).lerp(img.get_pixel(ix+1,iz+1),fx-ix)
	var c := a.lerp(b,fz-iz)
	if c.r<0.004:
		return Vector2.ZERO
	var age := maxf(0.0,clock-(c.b+c.a*256.0)*127.5)
	var fill := wet*minf(1.0,age/REFILL)
	var water := maxf(0.0,c.r-lerpf(maxf(0.49,c.r),1.0-c.g,fill))
	return Vector2(c.r,water)*MAX_DEPTH

## Tragfläche links und rechts der Fahrzeugmitte, auch für Radfahrzeuge.
## x = mittlere Tiefe, y = Wasser, z = Querneigung.
func support(u) -> Vector3:
	var at: Vector3 = u.position
	if Game.on_road(at):
		return Vector3.ZERO
	var offset: float = 0.0 if u.def.bike else u.radius*0.5
	if u.model.has("hull_motion"):
		var gear = u.model.hull_motion._track
		if gear!=null and gear.springs.size()==2:
			offset = absf(gear.springs[0].x)*u.body.scale.x
	var dx := cos(u.heading)*offset
	var dz := -sin(u.heading)*offset
	var left := sample(at.x-dx,at.z-dz)
	var right := sample(at.x+dx,at.z+dz)
	return Vector3((left.x+right.x)*0.5,(left.y+right.y)*0.5,(right.x-left.x)/maxf(0.5,2.0*offset))

func capture() -> Dictionary:
	return {"bed":field.capture(),"seen":shown.capture(),"wet":wet,"time":clock,"patches":surface.cells.keys()}

static func valid(data: Variant,size: int) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not Atlas.valid(data.get("bed"),size,"furrow") or not Atlas.valid(data.get("seen"),size,"furrow"):
		return false
	if not data.get("wet") is float or not data.get("time") is float or not is_finite(data.time) or data.time<0.0 \
			or not is_finite(data.wet) or data.wet<0.0 or data.wet>1.0 or not data.get("patches") is Array:
		return false
	var n := size/Surface.SPAN
	if data.patches.size()>n*n:
		return false
	for cell in data.patches:
		if not cell is Vector2i or cell.x<0 or cell.y<0 or cell.x>=n or cell.y>=n:
			return false
	return true

func restore(t,data: Dictionary) -> void:
	if data.is_empty():
		return
	clock = data.time
	wet = data.wet
	for index in data.bed:
		field._tiles[index] = Image.create_from_data(SIDE+2,SIDE+2,false,Image.FORMAT_RGBA8,data.bed[index])
	for cell in data.patches:
		surface.add(cell)
	shown.restore(data.seen)
	surface.flush(t)
	surface.weather(clock,wet)
