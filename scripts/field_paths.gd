extends RefCounted
## Rein optische Wirtschaftswege. R = Profil des Feldwegs, G = befestigte
## Straße, B = Geröllfächer, A = Bodenkontakt unter Wurzeln und Steinen.
const SCALE := 3
var side: int
var pixels := PackedByteArray()
var links := 0
var length := 0.0
var bend := FastNoiseLite.new()

func _init(t,starts: Array,depots: Array) -> void:
	side = t.SIZE*SCALE
	pixels.resize(side*side*4)
	bend.seed = t.seed_used+8717
	bend.frequency = 0.042
	bend.fractal_octaves = 2
	var nav := AStarGrid2D.new()
	var g: int = t.SIZE/2
	nav.region = Rect2i(0,0,g,g)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for i in t.blocked.size():
		if t.blocked[i] or t.sea[i]:
			nav.set_point_solid(Vector2i(i%g,i/g))
	# Zuerst kurze Zufahrten, dann einzelne längere Verbindungen zu
	# abgelegenen Vorkommen. Keine Luftlinien über Flüsse oder Felsriegel.
	var connected := starts.duplicate()
	var remaining := depots.duplicate()
	while not remaining.is_empty():
		var best := INF
		var source := Vector2.ZERO
		var index := 0
		for i in remaining.size():
			var q: Vector2 = remaining[i]
			for p in connected:
				var d := q.distance_squared_to(p)
				if d<best:
					best = d
					index = i
					source = p
		var to: Vector2 = remaining.pop_at(index)
		connected.append(to)
		if best>108.0*108.0 or best<6.0*6.0:
			continue
		var a: Vector2i = t._cell_of(source)
		var b: Vector2i = t._cell_of(to)
		if not nav.is_in_boundsv(a) or not nav.is_in_boundsv(b) or nav.is_point_solid(a) or nav.is_point_solid(b):
			continue
		var path := nav.get_id_path(a,b)
		if path.size()<3 or path.size()>sqrt(best)*0.84+3.0:
			continue
		var line := PackedVector2Array()
		for i in path.size():
			var p := Vector2(path[i])*2.0-Vector2.ONE*(g-1)
			var offset := Vector2(bend.get_noise_2dv(p),bend.get_noise_2dv(p+Vector2(103,21)))
			var point := p+offset*1.35
			if i>0 and i+1<path.size():
				point += Vector2(path[i+1]+path[i-1]-2*path[i])*0.47
			line.append(point if t._cell_of(point)==path[i] else p)
		_stroke(line,1.9,0)
		links += 1
	for paved in t.paved_lines:
		_stroke(paved[0],paved[1],1)

func _stroke(line: PackedVector2Array,width: float,channel: int) -> void:
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		var ab := b-a
		var len2 := ab.length_squared()
		if len2<0.0001:
			continue
		if channel==0:
			length += sqrt(len2)
		var radius := width*(1.0+0.19*bend.get_noise_2dv(a*1.6)) if channel==0 else width
		var center := Vector2.ONE*(side*0.5-0.5)
		var lo := Vector2i(((a.min(b)-Vector2.ONE*radius)*SCALE+center).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((a.max(b)+Vector2.ONE*radius)*SCALE+center).ceil()).min(Vector2i.ONE*(side-1))
		for z in range(lo.y,hi.y+1):
			var k := (z*side+lo.x)*4+channel
			for x in range(lo.x,hi.x+1):
				var delta := (Vector2(x,z)-center)/SCALE-a
				var dist := (delta-ab*clampf(ab.dot(delta)/len2,0.0,1.0)).length()
				if dist<radius:
					pixels[k] = maxi(pixels[k],roundi(255.0*(1.0-dist/radius)))
				k += 4

func clear_of_path(p: Vector3) -> bool:
	var x := clampi(floori(p.x*SCALE)+side/2,0,side-1)
	var z := clampi(floori(p.z*SCALE)+side/2,0,side-1)
	var i := 4*(z*side+x)
	return pixels[i]<40 and pixels[i+1]==0

func stain(p: Vector3,radius: float,channel: int,strength: float) -> void:
	var center := Vector2(p.x,p.z)*SCALE+Vector2.ONE*(side*0.5-0.5)
	var r := radius*SCALE
	var rr := r*r
	for z in range(maxi(0,floori(center.y-r)),mini(side,ceili(center.y+r)+1)):
		for x in range(maxi(0,floori(center.x-r)),mini(side,ceili(center.x+r)+1)):
			var d := center.distance_squared_to(Vector2(x,z))
			if d<rr:
				var k := 4*(z*side+x)+channel
				pixels[k] = maxi(pixels[k],roundi(255.0*strength*(1.0-smoothstep(0.0,rr,d))))

func texture() -> ImageTexture:
	var img := Image.create_from_data(side,side,false,Image.FORMAT_RGBA8,pixels)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
