extends RefCounted
## Eine begrenzte Karte pro Partie. R Mulde, G Auswurfrand, B Ruß, A aufgerissene Erde.
## Die Einträge sind unabhängig vom kurzlebigen Ringpuffer für Druckwellen.
var image: Image
var texture: ImageTexture
var dirty := false
var _scale: float
var _side: int
const DEPTH := 0.58
const RIM := 0.18

static func resolution(size: int) -> int:
	return mini(size*3,1024)

func setup(size: int, render := true) -> void:
	_side = resolution(size)
	_scale = float(_side)/size
	image = Image.create(_side,_side,false,Image.FORMAT_RGBA8)
	if render:
		texture = ImageTexture.create_from_image(image)

func upload() -> void:
	if dirty:
		texture.update(image)
		dirty = false

func sample(at: Vector3) -> Color:
	var p := Vector2(at.x,at.z)*_scale + Vector2.ONE*(_side*0.5)
	return image.get_pixel(clampi(floori(p.x),0,_side-1),clampi(floori(p.y),0,_side-1))

func offset(at: Vector3) -> float:
	var mask := sample(at)
	return mask.g*RIM - mask.r*DEPTH

## Gleiche bilineare Abtastung wie textureLod am Geländepunkt im Vertexshader.
func vertex_offset(x: int,z: int) -> float:
	var fx := clampf(x*_scale-0.5,0.0,_side-1.0)
	var fz := clampf(z*_scale-0.5,0.0,_side-1.0)
	var ix := int(fx)
	var iz := int(fz)
	var nx := mini(ix+1,_side-1)
	var nz := mini(iz+1,_side-1)
	var a := image.get_pixel(ix,iz).lerp(image.get_pixel(nx,iz),fx-ix)
	var b := image.get_pixel(ix,nz).lerp(image.get_pixel(nx,nz),fx-ix)
	var cut := a.lerp(b,fz-iz)
	return cut.g*RIM-cut.r*DEPTH

## Deterministische Ausläufer in Windrichtung bei Feuer, radialer Auswurf bei Treffern.
## Nur das Rechteck des Treffers anfassen. Wiederholte Treffer füllen keine Mulden auf.
func stamp(at: Vector3, radius: float, crater: bool) -> void:
	var center := Vector2(at.x,at.z)*_scale + Vector2.ONE*(_side*0.5-0.5)
	var reach := clampf(radius,0.9,14.0)*_scale
	var edge := reach*1.35
	var phase := at.x*1.93+at.z*0.87
	var force := clampf(radius*0.33,0.38,1.0)
	for y in range(maxi(0,floori(center.y-edge)),mini(_side,ceili(center.y+edge)+1)):
		for x in range(maxi(0,floori(center.x-edge)),mini(_side,ceili(center.x+edge)+1)):
			var v := (Vector2(x,y)-center)/reach
			if v.length_squared() > 1.8:
				continue
			var a := v.angle()
			var lobes := 0.13*sin(5.0*a+phase)+0.085*cos(9.0*a-phase)+0.06*sin(17.0*a)
			var d := v.length()*(1.0+lobes*0.45)
			var bowl := 0.0
			var lip := 0.0
			var earth := 0.0
			var ash: float
			if crater:
				bowl = (1.0-smoothstep(0.08,0.54,d))*force
				lip = (1.0-smoothstep(0.0,0.20,absf(d-0.55)))*force
				earth = 1.0-smoothstep(0.53,1.04,d+lobes*0.72)
				ash = 1.0-smoothstep(0.12,0.68,d+lobes*0.25)
			else:
				var wind := Vector2(v.x+v.y*0.34,v.y-v.x*0.34)
				wind.y *= 1.38
				ash = 1.0-smoothstep(0.19,1.11,wind.length()-wind.x*0.18+lobes*0.91)
			if maxf(earth,ash) <= 0.0:
				continue
			var old := image.get_pixel(x,y)
			var next := Color(maxf(old.r,bowl),maxf(old.g,lip),maxf(old.b,ash),maxf(old.a,earth))
			if next.to_rgba32() != old.to_rgba32():
				image.set_pixel(x,y,next)
				dirty = true

func restore(data: PackedByteArray) -> void:
	image.set_data(_side,_side,false,Image.FORMAT_RGBA8,data)
	dirty = true
	upload()
