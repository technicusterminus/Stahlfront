extends RefCounted
## Lokale Flachwasserschicht im 25-cm-Raster der Fahrspuren.
## Pegel in 0,01 mm. Pro Kante wird exakt so viel abgezogen wie gutgeschrieben.
const STEP := 0.125
const M := 100000
const MAX_WATER := 30000

class Cell:
	var key: int
	var bottom: int
	var capacity: int
	var water := 0
	var flow := Vector2i.ZERO
	var visible := false
	var last := 0

var width: int
var cells: Array[Cell] = []
var grid: Dictionary[int,Cell] = {}
# Getrennte, disjunkte Kantenpaare. So kann eine Welle in einem Schritt
# höchstens zwei Pixel je Achse zurücklegen, unabhängig von der Fahrtrichtung.
var _edges: Array[Array] = [[],[],[],[]]
var remainder := 0.0
var volume := 0

func bed(x: int,y: int,floor_y: float,capacity: int) -> Cell:
	var key := y*width+x
	var c: Cell = grid.get(key)
	if c==null:
		c = Cell.new()
		c.key = key
		grid[key] = c
		cells.append(c)
		if x+1<width and grid.has(key+1):
			_link(x%2,c,grid[key+1])
		if grid.has(key+width):
			_link(2+y%2,c,grid[key+width])
		if x>0 and grid.has(key-1):
			_link(1-x%2,grid[key-1],c)
		if grid.has(key-width):
			_link(3-y%2,grid[key-width],c)
	c.bottom = roundi(floor_y*M)
	c.capacity = capacity
	return c

func _link(group: int,a: Cell,b: Cell) -> void:
	_edges[group].append(a)
	_edges[group].append(b)

# Halbe Pegeldifferenz wäre sofortiger Ausgleich. Reibung begrenzt den
# Austausch auch bei einem großen Absatz oder fast trockenem Oberlauf.
static func exchange(a: Cell,b: Cell) -> int:
	var diff := a.bottom+a.water-b.bottom-b.water
	if diff>1 and a.water>0:
		var q := mini(mini((diff*2+1)/5,(a.water*3+3)/4),MAX_WATER-b.water)
		a.water -= q
		b.water += q
		return q
	if diff< -1 and b.water>0:
		var q := mini(mini((-diff*2+1)/5,(b.water*3+3)/4),MAX_WATER-a.water)
		a.water += q
		b.water -= q
		return -q
	return 0

func step(rain: float,weather := true) -> void:
	if volume==0 and rain<=0.0:
		return
	var feed := roundi(rain*35.0)
	var dry := roundi((1.0-rain)*29.0)
	var total := 0
	for c in cells:
		c.flow = Vector2i.ZERO
		if weather:
			if c.water<c.capacity:
				c.water = mini(c.capacity,c.water+feed)
			# Auf ungeschütztem Boden versickert aufgespritztes Wasser schneller.
			c.water = maxi(0,c.water-dry-(155 if c.capacity==0 else 0))
		total += c.water
	volume = total
	for axis in 4:
		var edges := _edges[axis]
		for i in range(0,edges.size(),2):
			var a: Cell = edges[i]
			var b: Cell = edges[i+1]
			if a.water+b.water>0:
				a.flow[axis/2] = exchange(a,b)

## Das Rad schiebt Wasser zur Seite und vor sich her. Eine hohe Böschung
## stoppt die Verdrängung, eine benachbarte Rille nimmt den Schwall auf.
func push(x: int,y: int,outward: Vector2,forward: Vector2,strength: float) -> void:
	if x<0 or x>=width:
		return
	var source: Cell = grid.get(y*width+x)
	if source==null or source.water<300:
		return
	var budget := roundi(source.water*strength)
	for dir: Vector2 in [outward,forward,-outward,-forward]:
		var step_dir := Vector2i(signi(roundi(dir.x)),0) if absf(dir.x)>absf(dir.y) else Vector2i(0,signi(roundi(dir.y)))
		var nx := x+step_dir.x
		if nx<0 or nx>=width:
			continue
		var other: Cell = grid.get(source.key+step_dir.y*width+step_dir.x)
		if other==null:
			continue
		var head := source.bottom+source.water-other.bottom-other.water+roundi(15500*strength)
		var q := mini(budget,mini(head/2,MAX_WATER-other.water))
		if q>0:
			other.water += q
			source.water -= q
			budget -= q
		if budget<=0:
			break

# Reihenfolge und Teilzeitschritt bleiben über das Laden erhalten.
func capture() -> Dictionary:
	var values := PackedInt32Array()
	values.resize(3*cells.size())
	var i := 0
	for c in cells:
		values[i] = c.key
		values[i+1] = c.water
		values[i+2] = c.capacity if c.visible else -1-c.capacity
		i += 3
	return {"remainder":remainder,"values":values}

static func valid(data: Variant,n: int) -> bool:
	if not data is Dictionary or not data.get("remainder") is float or not is_finite(data.remainder) \
			or data.remainder<0.0 or data.remainder>=STEP or not data.get("values") is PackedInt32Array:
		return false
	var values: PackedInt32Array = data.values
	if values.size()%3!=0 or values.size()>3*n*n:
		return false
	var used := {}
	for i in range(0,values.size(),3):
		if values[i]<0 or values[i]>=n*n or used.has(values[i]) or values[i+1]<0 or values[i+1]>MAX_WATER \
				or values[i+2]< -1-MAX_WATER or values[i+2]>MAX_WATER:
			return false
		used[values[i]] = true
	return true
