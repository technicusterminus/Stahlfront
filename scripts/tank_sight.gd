extends "res://scripts/tank_parts.gd"
## Eigener Einsatz auf dem Turm. Intakte und zerbrochene Visiere werden
## pro Bauart geteilt, nur das betroffene Fahrzeug wechselt den Einsatz.

func fit(out: Dictionary,f: String,model: String) -> void:
	var compact := model not in ["tank","heavy_tank"]
	var at := Vector3(-0.29,0.569,0.21)
	if not compact:
		at = Vector3(-0.43,0.726,0.187) if f=="west" else (Vector3(-0.60,1.14,-0.10) if model=="heavy_tank" else Vector3(-0.55,0.79,0.6))
	var key := "sight/"+f+("/small" if compact else "/large")
	if not meshes.has(key):
		var color: Color = PAINT[f]
		if compact:
			_solid(Vector3.ZERO,Vector3(0.38,0.15,0.46),TRIM,0.052,0.88)
			_solid(Vector3.UP*0.132,Vector3(0.35,0.195,0.37),color,0.039,0.88)
			_solid(Vector3(0,0.139,0.186),Vector3(0.252,0.097,0.02),GLASS,0.009)
			_solid(Vector3(0,0.201,0.18),Vector3(0.34,0.026,0.17),Color("#514f49"),0.014)
		else:
			_turn(Vector3.DOWN*0.138,Vector3.UP*0.08,0.217,TRIM,0.205)
			_solid(Vector3.UP*0.16,Vector3(0.427,0.282,0.452),color,0.08,0.91)
			_solid(Vector3(0,0.16,0.212),Vector3(0.354,0.21,0.081),DARK,0.024)
			_solid(Vector3(0,0.17,0.26),Vector3(0.268,0.14,0.023),GLASS)
			_solid(Vector3(0,0.29,0.059),Vector3(0.44,0.042,0.53),color.lightened(0.11),0.046)
	out.sight = _attach(out.turret,key,"Sight",Transform3D(Basis.IDENTITY,at))
	out.intact_sight = out.sight.mesh

static func wreck(f: String,model: String) -> Mesh:
	var compact := model not in ["tank","heavy_tank"]
	var key := "wreck_sight/"+f+("/small" if compact else "/large")
	if not meshes.has(key):
		meshes[key] = new()._shattered(PAINT[f],compact)
	return meshes[key]

func _shattered(paint: Color,compact: bool) -> ArrayMesh:
	# Leerer, zurückgesetzter Linsenschacht mit ausgefranster Gummidichtung.
	var scale := 0.81 if compact else 1.0
	if compact:
		_solid(Vector3.ZERO,Vector3(0.38,0.15,0.46),TRIM,0.052,0.88)
	else:
		_turn(Vector3.DOWN*0.138,Vector3.UP*0.08,0.217,TRIM,0.205)
	var c := Vector3.UP*0.16*scale
	_solid(c-Vector3.BACK*0.061*scale,Vector3(0.413,0.251,0.306)*scale,paint.darkened(0.56),0.041,0.85)
	_solid(c+Vector3.BACK*0.094*scale,Vector3(0.316,0.194,0.026)*scale,SOOT,0.012)
	for s in [-1,1]:
		var rib := c+Vector3(s*0.168,0,0.137)*scale
		_solid(rib,Vector3(0.063,0.23,0.206)*scale,STEEL if s<0 else DARK,0.013,0.82,Vector3(s*0.03,0,0.024))
		_bolt(rib+Vector3(0,-0.066,0.106)*scale,Vector3.BACK,0.014)
	# Die Glasreste hängen in der Dichtung und geben den Blick auf die Fassung frei.
	for s in [-1,1]:
		_solid(c+Vector3(0,s*0.096,0.175)*scale,Vector3(0.316,0.033,0.13)*scale,RUBBER,0.009)
	_turn(c+Vector3(0.024,0,0.103)*scale,c+Vector3(0.024,0,0.16)*scale,0.072*scale,STEEL,0.068*scale,0.055*scale)
	var inside := c+Vector3.BACK*0.14*scale
	var frame := [Vector2(-0.15,-0.09),Vector2(-0.15,0.09),Vector2(-0.057,0.09),
		Vector2(0.022,0.09),Vector2(0.15,0.09),Vector2(0.15,-0.09),Vector2(0.09,-0.09),
		Vector2(-0.083,-0.09),Vector2(-0.15,-0.09)]
	var tips := [Vector2(-0.105,0.018),Vector2(-0.05,0.021),Vector2(-0.061,0.068),
		Vector2(0.113,0.056),Vector2(0.079,-0.055),Vector2(0.081,-0.067),
		Vector2(0.023,-0.073),Vector2(-0.124,-0.023)]
	for i in tips.size():
		var p := c+Vector3(frame[i].x,frame[i].y,0.229)*scale
		var q := c+Vector3(frame[i+1].x,frame[i+1].y,0.229)*scale
		var tip := c+Vector3(tips[i].x,tips[i].y,0.227+0.016*sin(4*i))*scale
		_tri(p,q,tip,inside,Color("#274550") if i%2 else Color("#456771"))
		_tri(p,p.lerp(q,0.09),tip+Vector3.BACK*0.002,inside,Color("#95b2b5"))
	var lid := c+Vector3(-0.028,0.176,-0.017)*scale
	_solid(lid,Vector3(0.44,0.037,0.439)*scale,paint.darkened(0.29),0.031,0.92,Vector3.ZERO,Vector3(-0.41,0.22,-0.32))
	_pipe([lid+Vector3(-0.11,0,0),lid+Vector3(-0.16,0.09,0.062),lid+Vector3(-0.209,0.028,0.18)],0.011,RUBBER)
	_pipe([lid+Vector3(0.09,0.01,0),lid+Vector3(0.17,0.091,0.119),lid+Vector3(0.197,0.115,0.10)],0.008,BRASS)
	st.index()
	st.set_material(finishes["metal"])
	return st.commit()
