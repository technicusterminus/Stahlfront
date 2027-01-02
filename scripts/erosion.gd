extends RefCounted
## Eine Karte für das Grundnetz und nachträglich verfeinerte Spurrillen.
## R = Abfluss, G = Kronendecke, B = Ablagerungen am Hangfuß.
static func build(n: int,heights: PackedFloat32Array,normals: PackedVector3Array,trees: Array,feet: Array = []) -> ImageTexture:
	var data := PackedByteArray()
	data.resize(n*n*4)
	for cell in trees:
		var cx: int = cell.x*2+1
		var cz: int = cell.y*2+1
		for z in range(maxi(0,cz-4),mini(n,cz+5)):
			for x in range(maxi(0,cx-4),mini(n,cx+5)):
				var k := (z*n+x)*4+1
				var cover := 1.0-smoothstep(0.0,20.0,(x-cx)*(x-cx)+(z-cz)*(z-cz))
				data[k] = maxi(data[k],roundi(255*cover))
	# Folgt pro steilem Ausgangspunkt höchstens zwölf Metern Gefälle.
	# Wo mehrere Rinnen zusammentreffen, wächst die ausgespülte Fläche.
	for source in normals.size():
		if normals[source].y>0.87 or heights[source]<0.4:
			continue
		var at := source
		for step in 12:
			var slope := normals[at]
			if slope.y>0.965:
				data[at*4+2] = mini(255,data[at*4+2]+67)
				break
			var factor := 1.0/maxf(absf(slope.x),absf(slope.z))
			var x := at%n+roundi(slope.x*factor)
			var z := at/n+roundi(slope.z*factor)
			if x<0 or x>=n or z<0 or z>=n:
				break
			var next := z*n+x
			if heights[next]>=heights[at] or heights[next]<-0.8:
				break
			data[next*4] = mini(255,data[next*4]+24)
			if normals[next].y>0.8:
				data[next*4+2] = mini(255,data[next*4+2]+24)
			at = next
	# Erst nach dem Zusammenlaufen aller Rinnen auswerten. Auch Kanten,
	# an denen sich vor dem letzten Abflussschritt Schutt sammelt, zählen.
	for i in heights.size():
		if data[i*4+2]<85 or heights[i]<0.12 or normals[i].y<0.81:
			continue
		var x := i%n
		var z := i/n
		if x<12 or z<12 or x>=n-12 or z>=n-12:
			continue
		var high := maxf(maxf(heights[i-4],heights[i+4]),maxf(heights[i-4*n],heights[i+4*n]))
		if high-heights[i]>1.24:
			feet.append(i)
	var img := Image.create_from_data(n,n,false,Image.FORMAT_RGBA8,data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
