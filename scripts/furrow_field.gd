extends RefCounted
## Feines Höhenfeld für Fahrzeuge. Das grobe Raster für Krater, Schiffe und
## Fußtruppen bleibt unverändert. Sicht und Grafikoptionen ändern nur die Kopie.
const Atlas = preload("res://scripts/track_ruts.gd")
const Surface = preload("res://scripts/furrow_surface.gd")
const MAX_DEPTH := 0.30
const SCALE := 4
const Water = preload("res://scripts/surface_water.gd")
const Spray = preload("res://scripts/wheel_spray.gd")
const SIDE := Atlas.TILE*SCALE
var field = Atlas.new()
var shown = Atlas.new()
var surface = Surface.new()
var water := Water.new()
var _surveyed := {}
var _marks := not OS.get_cmdline_user_args().has("--nomarks")
var wet := 0.0
var clock := 0.0
var _width: int
var _half: float
var _cols: int

func setup(size: int) -> void:
	field.setup(size,"furrow")
	shown.setup(size,"furrow")
	_width = size*SCALE
	water.width = _width
	_half = size*0.5
	_cols = ceili(float(size)/Atlas.TILE)

func active() -> bool:
	return not field._tiles.is_empty()

func advance(now: float,rain: float) -> void:
	if now<=clock:
		return
	var dt := now-clock
	clock = now
	wet = lerpf(wet,rain,1.0-exp(-dt/(8.0 if rain>wet else 35.0)))
	if wet<0.001:
		wet = 0.0
	surface.weather(clock,wet)
	water.remainder += dt
	var steps := floori((water.remainder+1e-9)/Water.STEP)
	if steps<=0:
		return
	water.remainder = maxf(0.0,water.remainder-steps*Water.STEP)
	if water.cells.is_empty() or (rain<=0.0 and water.volume==0):
		return
	for tick in steps:
		water.step(rain)
		if water.volume==0 and rain<=0.0:
			break
	_publish()

func _publish() -> void:
	# Auf beiden Karten steht G für dieselbe Wassersäule. Die Sichtkopie
	# besitzt zusätzlich die Fließrichtung, die Fahrtkarte die Abdruckzeit.
	for c in water.cells:
		var level := (c.water*255+Water.MAX_WATER/2)/Water.MAX_WATER
		var motion := Vector2i.ZERO
		if level>0 and c.visible:
			motion = (c.flow/8).clamp(Vector2i.ONE*-127,Vector2i.ONE*127)
		var packed := level+motion.x*256+motion.y*65536
		if packed==c.last:
			continue
		var x := c.key%_width
		var y := c.key/_width
		var index := (y/SIDE)*_cols+x/SIDE
		var px := x%SIDE+1
		var py := y%SIDE+1
		var seam := px==1 or px==SIDE or py==1 or py==SIDE
		if c.last== -1 or level!=(c.last&255):
			var img := _tile(field,index)
			var old := img.get_pixel(px,py)
			old.g8 = level
			if seam:
				_store(field,x,y,old)
			else:
				img.set_pixel(px,py,old)
		if c.visible:
			var tile := _tile(shown,index)
			var pixel := Color8(tile.get_pixel(px,py).r8,level,128+motion.x,128+motion.y)
			if seam:
				_store(shown,x,y,pixel)
			else:
				tile.set_pixel(px,py,pixel)
				shown._dirty[index] = true
		c.last = packed
	if not shown._dirty.is_empty():
		Game.terrain.battle.set_process(true)

func upload(t) -> void:
	if shown._dirty.is_empty():
		return
	shown.upload()
	surface.flush(t)

## R bleibende Tiefe, G Wasserstand, BA Zeitpunkt des Abdrucks.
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
	_survey(t,center,seen)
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
			var value := Color8(roundi(depth/MAX_DEPTH*255),old.g8,stamp%256,stamp/256)
			var relief := value.r*MAX_DEPTH
			var c := water.bed(x,y,ground-relief,roundi(relief*level*Water.M))
			_store(field,x,y,value)
			if seen and Game.is_visible_cell(world):
				c.visible = true
				c.last = old.g8
				_store(shown,x,y,Color8(value.r8,old.g8,128,128))
				surface.mark(x,y)
	if seen and not shown._dirty.is_empty():
		t.battle.set_process(true)

func _bottom(t,x: int,y: int) -> float:
	var soil := _tile(field,(y/SIDE)*_cols+x/SIDE).get_pixel(x%SIDE+1,y%SIDE+1)
	return t.height_at((x+0.5)/SCALE-_half,(y+0.5)/SCALE-_half)-soil.r*MAX_DEPTH

## Nur in der Umgebung von Fahrzeugen nach geschlossenen Senken suchen.
## Auch der Grund eines Einschlagkraters kann Regen aufnehmen.
func _survey(t,at: Vector2,seen: bool) -> void:
	var cell := Vector2i((at+Vector2.ONE*_half).floor())/2
	if _surveyed.get(cell,false) or (_surveyed.has(cell) and not seen):
		return
	_surveyed[cell] = seen
	var center := Vector2(cell*2+Vector2i.ONE)-Vector2.ONE*_half
	for z in range(-2,3):
		for x in range(-2,3):
			var p := center+Vector2(x,z)
			if absf(p.x)>_half-2.0 or absf(p.y)>_half-2.0:
				continue
			var h: float = t.height_at(p.x,p.y)
			if h<=t.WATER_Y+0.15:
				continue
			var rim := minf(t.height_at(p.x-1.5,p.y),t.height_at(p.x+1.5,p.y))
			rim = minf(rim,minf(t.height_at(p.x,p.y-1.5),t.height_at(p.x,p.y+1.5)))
			if rim>h+0.024:
				_basin(t,p,minf(rim,h+0.18),seen)

func _basin(t,center: Vector2,rim: float,seen: bool) -> void:
	var p := Vector2i((center+Vector2.ONE*_half)*SCALE)
	for y in range(p.y-6,p.y+6):
		for x in range(p.x-6,p.x+6):
			var world := Vector3((x+0.5)/SCALE-_half,0,(y+0.5)/SCALE-_half)
			var h: float = t.height_at(world.x,world.z)
			if h<=t.WATER_Y+0.15 or h>=rim or Game.on_road(world):
				continue
			var c: Water.Cell = water.grid.get(y*_width+x)
			if c==null:
				c = water.bed(x,y,h,roundi(minf(MAX_DEPTH,rim-h)*Water.M))
				_tile(field,(y/SIDE)*_cols+x/SIDE)
				c.water = roundi(c.capacity*wet)
				water.volume += c.water
			if seen and not c.visible and Game.is_visible_cell(world) and _tile(field,(y/SIDE)*_cols+x/SIDE).get_pixel(x%SIDE+1,y%SIDE+1).r8==0:
				c.visible = true
				c.last = -1
				surface.mark(x,y)

func terrain_changed(t,area: Rect2i) -> void:
	if water.cells.is_empty() and _surveyed.is_empty():
		return
	var bounds := area.grow(2)
	for y in range(bounds.position.y/2,bounds.end.y/2+1):
		for x in range(bounds.position.x/2,bounds.end.x/2+1):
			_surveyed.erase(Vector2i(x,y))
	if water.cells.is_empty():
		return
	var rect := area.grow(1).intersection(Rect2i(0,0,t.SIZE,t.SIZE))
	for row in range(rect.position.y/Atlas.TILE,rect.end.y/Atlas.TILE+1):
		for col in range(rect.position.x/Atlas.TILE,rect.end.x/Atlas.TILE+1):
			if not field._tiles.has(row*_cols+col):
				continue
			var overlap := rect.intersection(Rect2i(col*Atlas.TILE,row*Atlas.TILE,Atlas.TILE,Atlas.TILE))
			for y in range(overlap.position.y*SCALE,overlap.end.y*SCALE):
				for x in range(overlap.position.x*SCALE,overlap.end.x*SCALE):
					var c: Water.Cell = water.grid.get(y*_width+x)
					if c!=null:
						c.bottom = roundi(_bottom(t,x,y)*Water.M)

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

## Bilineare Auflage. Auch freie Pfützen ohne Kettenabdruck zählen.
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
	return Vector2(c.r,c.g)*MAX_DEPTH

## Die vordersten Auflagepunkte schieben die Bugwelle. Die Wirkung auf
## das Wasser wird auch für Fahrzeuge außerhalb des Kamerabilds berechnet.
func cross(u) -> void:
	var t = Game.terrain
	if Game.on_road(u.position):
		return
	var seen: bool = _marks and u.visible
	if wet>0.1:
		_survey(t,Vector2(u.position.x,u.position.z),seen)
	if water.volume<=0:
		return
	var frame := Basis(Vector3.UP,u.heading)
	var gear = u.model.hull_motion._track if u.model.has("hull_motion") else null
	var tracks: bool = gear!=null and gear.springs.size()==2
	var speed: float = u.speed_now
	var pace := clampf(speed/4.0,0.0,1.0)
	for side in 2:
		var sign_x := -1.0 if side==0 else 1.0
		var lateral: float = 0.0 if u.def.bike else u.radius*0.50*sign_x
		var front: float = u.radius*0.82
		if tracks:
			if gear.damage_stage==2 and gear.damage_side==side:
				continue
			var spring = gear.springs[side]
			lateral = spring.x*u.body.scale.x
			sign_x = signf(lateral)
			front = spring.stations[-1]*u.body.scale.x
		var reach := 0
		if tracks:
			var belt = u.model.get("track_belt")
			var breadth: float = (belt.belt_w if belt!=null else 0.55)*u.body.scale.x
			reach = maxi(1,ceili(breadth*SCALE*0.55))
		var center: Vector3 = u.position+frame.x*lateral
		var out := frame.x*sign_x
		_contact(t,center+frame.z*front,frame.z,out,reach,pace,speed,seen)
		# Bei langen Ketten liegt Wasser auch unter der Wannenmitte, etwa
		# beim Anfahren in der Pfütze oder wenn es seitlich nachströmt.
		if tracks:
			_contact(t,center,frame.z,out,reach,pace*0.55,0.0,seen)

func _contact(t,point: Vector3,forward: Vector3,out: Vector3,reach: int,pace: float,speed: float,seen: bool) -> void:
	var axis := Vector2(out.x,out.z)
	var fwd := Vector2(forward.x,forward.z)
	var at := Vector2(point.x,point.z)
	var pixel := (at+Vector2.ONE*_half)*SCALE
	var draw: bool = seen and Game.is_visible_cell(point)
	var deepest := 0
	var surface_y := 0
	for i in range(-reach,reach+1):
		var p := Vector2i((pixel+axis*i).floor())
		if p.x<0 or p.x>=_width or p.y<0 or p.y>=_width:
			continue
		var c: Water.Cell = water.grid.get(p.y*_width+p.x)
		if c==null or c.water<500:
			continue
		if c.water>deepest:
			deepest = c.water
			surface_y = c.bottom+c.water
		_splash_bank(t,p,axis,fwd,pace,draw,c)
		water.push(p.x,p.y,axis,fwd,0.5*pace)
	if speed>0.0 and deepest>0 and draw:
		point.y = float(surface_y)/Water.M
		Spray.emit_at(point,forward,out,speed,float(deepest)/Water.M,reach>0)

func _splash_bank(t,p: Vector2i,axis: Vector2,fwd: Vector2,pace: float,draw: bool,src: Water.Cell) -> void:
	# Die Reichweite variiert mit Tempo und Auftreffpunkt, auch im Mehrspieler
	# ohne Zufallsaufruf. Kein zweites Paar gleichförmiger Spuren am Rand.
	var scatter := float((p.x*71+p.y*43)%31)/31.0
	var bank := p+Vector2i((axis*(3.25+pace*(1.6+scatter*3.1))-fwd*pace).round())
	if bank.x<0 or bank.y<0 or bank.x>=_width or bank.y>=_width:
		return
	var pos := Vector3((bank.x+0.5)/SCALE-_half,0,(bank.y+0.5)/SCALE-_half)
	var ground: float = t.height_at(pos.x,pos.z)
	if ground<=t.WATER_Y+0.15 or Game.on_road(pos) or ground*Water.M>src.bottom+src.water+pace*Water.MAX_WATER:
		return
	var dest: Water.Cell = water.grid.get(bank.y*_width+bank.x)
	if dest==null:
		dest = water.bed(bank.x,bank.y,ground,0)
		_tile(field,(bank.y/SIDE)*_cols+bank.x/SIDE)
	if not dest.visible and dest.capacity==0:
		dest.visible = draw and Game.is_visible_cell(pos)
		if dest.visible:
			surface.mark(bank.x,bank.y)
	var q := mini(roundi(src.water*sqrt(pace)*0.95),Water.MAX_WATER-dest.water)
	src.water -= q
	dest.water += q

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
	return {"bed":field.capture(),"seen":shown.capture(),"wet":wet,"time":clock,"patches":surface.cells.keys(),"water":water.capture()}

static func valid(data: Variant,size: int) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not Atlas.valid(data.get("bed"),size,"furrow") or not Atlas.valid(data.get("seen"),size,"furrow"):
		return false
	if data.has("water") and not Water.valid(data.water,size*SCALE):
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
	if data.has("water"):
		water.remainder = data.water.remainder
		var values: PackedInt32Array = data.water.values
		for i in range(0,values.size(),3):
			var x := values[i]%_width
			var y := values[i]/_width
			var floor_y := _bottom(t,x,y)
			var capacity := values[i+2]
			var c := water.bed(x,y,floor_y,capacity if capacity>=0 else -1-capacity)
			c.water = values[i+1]
			c.visible = capacity>=0
			c.last = -1
			water.volume += c.water
	else:
		_convert(t)
	surface.flush(t)
	surface.weather(clock,wet)

## Vor der Strömung wurde der Pegel aus Zeitstempel und Feuchte rekonstruiert.
func _convert(t) -> void:
	for index in field._tiles.keys():
		var img: Image = field._tiles[index]
		var marks: Image = shown._tiles.get(index)
		for py in range(1,SIDE+1):
			for px in range(1,SIDE+1):
				var old := img.get_pixel(px,py)
				if old.r8==0:
					continue
				var x: int = index%_cols*SIDE+px-1
				var y: int = index/_cols*SIDE+py-1
				if x>=_width or y>=_width:
					continue
				var age := maxf(0.0,clock-(old.b8+old.a8*256)*0.5)
				var fill := wet*minf(1.0,age/18.0)
				var depth := maxf(0.0,old.r-lerpf(maxf(0.49,old.r),1.0-old.g,fill))
				var c := water.bed(x,y,_bottom(t,x,y),roundi(old.r*old.g*Water.MAX_WATER))
				c.water = roundi(depth*Water.MAX_WATER)
				c.visible = marks!=null and marks.get_pixel(px,py).r8>0
				c.last = -1
				water.volume += c.water
	_publish()
