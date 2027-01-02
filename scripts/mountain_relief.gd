extends RefCounted
## Formt nur das Innere unzugänglicher Felsen. Das geprüfte Wegenetz,
## fällbare Waldzellen und die Ufer bleiben auf dem ursprünglichen Niveau.
var massif := FastNoiseLite.new()
var fold := FastNoiseLite.new()
var joint := FastNoiseLite.new()
var turns := 1
var sedimentary := false
var alpine := false
var volcanic := false
var crater := Vector2.ZERO

func _init(spec: Dictionary,map_seed: int) -> void:
	massif.seed = map_seed+1471
	massif.frequency = 0.027
	massif.fractal_octaves = 3
	fold.seed = map_seed+1489
	fold.frequency = 0.098
	fold.fractal_octaves = 2
	joint.seed = map_seed+1503
	joint.frequency = 0.23
	joint.fractal_octaves = 2
	turns = spec.get("hand",{}).get("turns",1)
	var biome: String = spec.get("biome","")
	sedimentary = biome in ["steppe","ashland"]
	alpine = biome in ["alpine","highland"]
	volcanic = biome=="volcanic"
	if volcanic:
		crater = preload("res://scripts/maps.gd").volcano_center(spec.size)

## Gleiche Faltung nach jeder erlaubten Drehung einer Handkarte. Die
## Winkelverdopplung ist stetig, auch über die Achsen der Karte hinweg.
func _domain(p: Vector2) -> Vector2:
	if turns==1:
		return p
	var len := maxf(p.length(),0.001)
	var q := Vector2(p.x*p.x-p.y*p.y,2.0*p.x*p.y)/len
	if turns==4:
		q = Vector2(q.x*q.x-q.y*q.y,2.0*q.x*q.y)/len
	return q/sqrt(float(turns))

func sculpt(t) -> PackedFloat32Array:
	var size: int = t.SIZE
	var n := size+1
	var g := size/2
	var src: PackedFloat32Array = t.heights
	var dst := src.duplicate()
	var solid: PackedByteArray = t.blocked.duplicate()
	for c in t.tree_cells:
		solid[c.y*g+c.x] = 0
	for z in n:
		var up := maxi(0,(z-1)/2)*g
		var down := mini(g-1,z/2)*g
		for x in n:
			var i := z*n+x
			var h := src[i]
			if h<=2.25:
				continue
			var left := maxi(0,(x-1)/2)
			var right := mini(g-1,x/2)
			if not (solid[up+left] and solid[up+right] and solid[down+left] and solid[down+right]):
				continue
			var p := Vector2(x-g,z-g)
			var amount := smoothstep(2.25,7.2,h)
			if (left>0 and not (solid[up+left-1] and solid[down+left-1])) or (right+1<g and not (solid[up+right+1] and solid[down+right+1])) \
					or (up>0 and not (solid[up-g+left] and solid[up-g+right])) or (down+g<g*g and not (solid[down+g+left] and solid[down+g+right])):
				amount *= 0.38
			if volcanic:
				amount *= smoothstep(7.5,12.0,p.distance_to(crater))
			var border := 1.0-smoothstep(1.0,12.0,minf(g-absf(p.x),g-absf(p.y)))
			var q := _domain(p)
			var broad := massif.get_noise_2dv(q)
			var tilt := fold.get_noise_2dv(q+Vector2(34.1,73.2))
			# Schräg stehende, unterbrochene Rippen statt radialer Kegel.
			var strike := Vector2(0.82*q.x+0.57*q.y,0.82*q.y-0.57*q.x)
			var rib := fold.get_noise_2d(strike.x*1.22+broad*4.4,strike.y*0.49+tilt)
			var chip := joint.get_noise_2dv(q+Vector2(tilt,broad)*1.7)
			var crevice := 1.0-smoothstep(0.015,0.24,absf(rib+0.14*chip))
			# Breitere Schultern durch seitliche Nachbarhöhen. Hohe, dünne
			# Nadeln verlieren mehr Material als breite Kuppen und Tafelberge.
			var a := src[z*n+maxi(0,x-3)]
			var b := src[z*n+mini(size,x+3)]
			var c := src[maxi(0,z-3)*n+x]
			var d := src[mini(size,z+3)*n+x]
			var mean := (a+b+c+d)*0.25
			var shoulder := maxf(maxf(a,b),maxf(c,d))
			var rock := lerpf(h,mean,0.46)+maxf(0.0,shoulder-h)*0.35
			var wear := smoothstep(0.3,2.9,h-mean)
			rock -= wear*0.67
			var rise := 3.8*broad+1.35*tilt+1.44*absf(rib)-1.04*crevice+0.47*chip
			rock += rise*(1.15 if alpine else (0.66 if sedimentary else 0.93))
			# Der frühere Randwall fällt in breite Sättel ab und geht in
			# einen zweiten, außerhalb der Spielfläche liegenden Kamm über.
			var saddle := massif.get_noise_2dv(q*0.34) if border>0.0 else 0.0
			rock *= 1.0-border*clampf(0.54-0.25*broad-0.11*tilt-0.54*saddle,0.18,0.87)
			var level := rock/(2.4 if sedimentary else 1.85)+broad+0.12*tilt
			var shelf := smoothstep(0.23,0.77,fposmod(level,1.0))-fposmod(level,1.0)
			rock += shelf*(1.92 if sedimentary else 0.82)
			dst[i] = lerpf(h,maxf(2.25,rock),amount)
	return dst

## Das erste Band teilt sämtliche Randpunkte mit dem Kartenmesh. Die
## Abstände wachsen nach außen. Der Hintergrund nimmt nicht an Recast,
## Beschuss, Schattenwurf oder der Abfrage des Spielfelds teil.
const BELTS := [0,1,2,4,6,8,11,14,17,21,26,32,39,45,51,58,65,73,81,88]

func backdrop(t) -> void:
	var size: int = t.SIZE
	var half := size/2
	var width := size*4
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.resize(width*BELTS.size())
	normals.resize(verts.size())
	indices.resize(6*width*(BELTS.size()-1))
	for i in width:
		var anchor := Vector2(i%size-half,-half)
		for side in i/size:
			anchor = Vector2(-anchor.y,anchor.x)
		var h: float = t.heights[(int(anchor.y)+half)*t.N+int(anchor.x)+half]
		for row in BELTS.size():
			var d: float = BELTS[row]
			var p := anchor*(1.0+d/half)
			var y := h if row==0 else _outer_height(p,d,h)
			verts[row*width+i] = Vector3(p.x,y,p.y)
	for row in BELTS.size():
		for i in width:
			var k := row*width+i
			var right := row*width+(i+1)%width
			var left := row*width+(i+width-1)%width
			var tangent := verts[right]-verts[left]
			var radial := verts[mini(row+1,BELTS.size()-1)*width+i]-verts[maxi(row-1,0)*width+i]
			normals[k] = tangent.cross(radial).normalized()
			if row==BELTS.size()-1:
				continue
			var j := k*6
			indices[j] = k
			indices[j+1] = k+width
			indices[j+2] = right
			indices[j+3] = right
			indices[j+4] = k+width
			indices[j+5] = right+width
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var belt := MeshInstance3D.new()
	belt.name = "DistantRidges"
	belt.mesh = mesh
	belt.material_override = t.mat
	belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.add_child(belt)

func _outer_height(p: Vector2,d: float,h: float) -> float:
	var q := _domain(p)
	var long_wave := massif.get_noise_2dv(q*0.24)
	var jag := fold.get_noise_2dv(q*0.32)
	var ridge := 1.0-absf(massif.get_noise_2dv(q*0.48+Vector2(7.0,-13.0)))
	var detail := joint.get_noise_2dv(q*0.34)
	var foothills := 3.0+7.0*ridge*ridge+4.0*jag+detail+6.5*long_wave
	var shore := smoothstep(-0.2,6.0,h)
	foothills = lerpf(-3.0,foothills,shore)
	var high := 13.0+11.0*ridge*ridge+24.0*long_wave+3.8*jag+1.3*detail
	if sedimentary:
		high = 4.0+19.0*smoothstep(6.0,28.0,high)+1.2*jag
	elif alpine:
		high = high*1.25+3.0*ridge
	high = maxf(high,4.0)
	var background := lerpf(foothills,high,smoothstep(16.0,51.0,d+long_wave*16.0))
	background *= 1.0-smoothstep(67.0,88.0,d)
	return lerpf(h,background,smoothstep(0.0,13.0,d))-3.0*smoothstep(78.0,88.0,d)
