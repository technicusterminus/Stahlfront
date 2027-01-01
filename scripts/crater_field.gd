extends RefCounted
## Gemeinsames Höhenraster für Skript, C++ und Deckung. Die Einschläge eines
## Takts werden vor der nächsten Gruppenrechnung zusammen übernommen.
const Scars = preload("res://scripts/ground_scars.gd")
var mask = Scars.new()
var original := PackedFloat32Array()
var _changes: Array[Rect2i] = []
var _hidden := {}
var _deep := {}
var _near := {}
var version := 0

func strike(t, at: Vector3, size: float) -> void:
	if size<0.85 or absf(at.x)>=Game.HALF or absf(at.z)>=Game.HALF:
		return
	var y: float = t.height_at(at.x,at.z)
	if y<=t.WATER_Y or absf(at.y-y)>minf(3.0,size+1.0):
		return
	if mask.image==null:
		mask.setup(t.SIZE,false)
	var radius := minf(14.0,size*1.52)
	mask.stamp(at,radius,true)
	if not mask.dirty:
		return
	mask.dirty = false
	var reach := ceili(radius*0.94)+1
	var center := Vector2i(roundi(at.x+Game.HALF),roundi(at.z+Game.HALF))
	_changes.append(Rect2i(center-Vector2i.ONE*reach,Vector2i.ONE*(2*reach+1)))
	if not Game.is_visible_cell(at):
		var cell := Game.world_to_cell(at)
		_hidden[cell] = maxf(radius,float(_hidden.get(cell,0.0)))

## Verdeckte Treffer erst nach erneuter Aufklärung in die sichtbare Karte kopieren.
func reveal(t) -> void:
	if _hidden.is_empty():
		return
	for cell in _hidden.keys():
		var p := Game.cell_center(cell)
		if not Game.is_visible_cell(p):
			continue
		var point := Vector2i((Vector2(p.x,p.z)+Vector2.ONE*Game.HALF)*mask._scale)
		var r := ceili((float(_hidden[cell])*1.35+1.5)*mask._scale)
		var rect := Rect2i(point-Vector2i.ONE*r,Vector2i.ONE*(2*r+1)).intersection(Rect2i(Vector2i.ZERO,mask.image.get_size()))
		var paint = t.battle.scars
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var mark: Color = mask.image.get_pixel(x,z)
				if mark.a==0.0:
					continue
				var old: Color = paint.image.get_pixel(x,z)
				paint.image.set_pixel(x,z,Color(maxf(mark.r,old.r),maxf(mark.g,old.g),maxf(mark.b,old.b),maxf(mark.a,old.a)))
		paint.dirty = true
		t.battle.set_process(true)
		_hidden.erase(cell)

func flush(t) -> void:
	if _changes.is_empty():
		return
	if original.is_empty():
		original = t.heights.duplicate()
	var n: int = t.N
	var bounds := Rect2i(0,0,n,n)
	var values: PackedFloat32Array = t.heights
	for area in _changes:
		var rect := area.intersection(bounds)
		for z in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var index := z*n+x
				var base := original[index]
				if base<=t.WATER_Y:
					continue
				var delta: float = mask.vertex_offset(x,z)
				values[index] = maxf(t.WATER_Y,base+delta)
				if absf(delta)>0.001:
					_near[Vector2i(x/8,z/8)] = true
		# Tiefsten Stützpunkt pro Zelle neu wählen, auch bei überlappenden Rändern.
		for z in range(rect.position.y/2,mini(Game.GRID,(rect.end.y+1)/2)):
			for x in range(rect.position.x/2,mini(Game.GRID,(rect.end.x+1)/2)):
				var cell := Vector2i(x,z)
				_deep.erase(cell)
				var deepest := 0.22
				for i in 4:
					var ix := x*2+i%2
					var iz := z*2+i/2
					var k := iz*n+ix
					if original[k]-values[k]>deepest:
						deepest = original[k]-values[k]
						_deep[cell] = Vector3(ix-Game.HALF,values[k],iz-Game.HALF)
	t.heights = values
	for area in _changes:
		t.furrows.terrain_changed(t,area)
	_changes.clear()
	version += 1

func candidate(cell: Vector2i) -> Vector3:
	return _deep.get(cell,Vector3.INF)

func _affected(at: Vector3) -> bool:
	if _near.is_empty():
		return false
	var origin := Vector2i(int(at.x+Game.HALF+4)/8,int(at.z+Game.HALF+4)/8)
	return _near.has(origin) or _near.has(origin-Vector2i.RIGHT) or _near.has(origin-Vector2i.DOWN) or _near.has(origin-Vector2i.ONE)

## Das natürliche Gefälle bleibt erhalten. Nur die Verformung unter den Ketten
## zählt zusätzlich. Ein kleines Loch zwischen ihnen bremst den Panzer nicht ab.
func track_slope(t,at: Vector3,ahead: Vector3,heading: float,track,scale: float,center: float) -> float:
	if track==null or track.springs.size()!=2 or not (_affected(at) or _affected(ahead)):
		return center
	var side := Basis(Vector3.UP,heading).x*scale
	var rise: float = t.sample_height(original,ahead.x,ahead.z)-t.sample_height(original,at.x,at.z)
	for spring in track.springs:
		var offset: Vector3 = side*spring.x
		rise += 0.5*(depth(t,at+offset)-depth(t,ahead+offset))
	return rise*0.5

## Aus den Auflagepunkten beider Ketten eine Ebene bestimmen. Sie überspannt
## kleine Trichter. Die ausgefederten Räder folgen dem Boden bis zum Anschlag.
func support(t,at: Vector3,heading: float,track,scale: float) -> Vector4:
	if not _affected(at) or track==null or track.springs.size()!=2:
		return Vector4.ZERO
	var frame := Basis(Vector3.UP,heading)
	var mean := Vector3.ZERO
	var samples := PackedVector3Array()
	var disturbed := false
	for spring in track.springs:
		for station in spring.stations:
			var q := Vector3(spring.x*scale,0.0,station*scale)
			var p := at+frame*q
			var y: float = t.ground_y(p.x,p.z)
			disturbed = disturbed or absf(y-t.sample_height(original,p.x,p.z))>0.001
			q.y = y-at.y
			mean += q
			samples.append(q)
	if not disturbed and absf(depth(t,at))<0.001:
		return Vector4.ZERO
	mean /= samples.size()
	var xx := 0.0
	var zz := 0.0
	var xy := 0.0
	var zy := 0.0
	for q in samples:
		var d := q-mean
		xx += d.x*d.x
		zz += d.z*d.z
		xy += d.x*d.y
		zy += d.z*d.y
	var roll := xy/maxf(xx,0.01)
	var pitch := zy/maxf(zz,0.01)
	var lift := mean.y-roll*mean.x-pitch*mean.z
	for q in samples:
		lift = maxf(lift,q.y-roll*q.x-pitch*q.z-0.18*scale)
	var up := (frame*Vector3(-roll,1,-pitch)).normalized()
	return Vector4(up.x,up.y,up.z,lift)

func depth(t, at: Vector3) -> float:
	if original.is_empty():
		return 0.0
	return t.sample_height(original,at.x,at.z)-t.height_at(at.x,at.z)

func protects(t,at: Vector3,dir: Vector3,distance: float,rise: float) -> bool:
	if _deep.is_empty() or depth(t,at)<0.20:
		return false
	# Der Rand muss zwischen Schütze und Ziel liegen. Ein Schütze im
	# gleichen Trichter oder hoch über der Kante hat freie Sicht.
	var floor_y: float = t.ground_y(at.x,at.z)
	for i in 10:
		var d := 0.7+i*0.55
		if d>=distance-0.35:
			break
		var p := at+dir*d
		var lip: float = t.height_at(p.x,p.z)
		if lip-floor_y-maxf(0.0,rise)*d/distance>=0.26 and depth(t,p)<0.08:
			return true
	return false

func capture() -> Dictionary:
	if mask.image==null:
		return {}
	return {"mask":mask.image.get_data(),"hidden":_hidden.duplicate()}

func restore(t,data: Dictionary) -> void:
	if data.is_empty():
		return
	mask.setup(t.SIZE,false)
	mask.image.set_data(mask._side,mask._side,false,Image.FORMAT_RGBA8,data.mask)
	_hidden = data.hidden.duplicate()
	var used: Rect2i = mask.image.get_used_rect()
	if used.has_area():
		_changes.append(Rect2i(Vector2i(Vector2(used.position)/mask._scale),Vector2i(Vector2(used.size)/mask._scale)).grow(2))
	flush(t)
