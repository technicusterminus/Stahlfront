extends RefCounted
## Lokale Laufrichtung entlang +Z. Der vordere Teil des Obertrums
## springt seitlich aus der Führung. Die freie Spitze hängt am Rad herab.
static func displaced(link: Transform3D, side: int, stage: int, front: float, top: float, width: float, x_scale: float) -> Transform3D:
	var gap := front-link.origin.z
	if gap<0.0 or gap>1.46 or link.origin.y<top-0.025:
		return link
	var t := 1.0-gap/1.46
	var sign_x := -1.0 if side==0 else 1.0
	if stage==1:
		var bend := sin(t*PI)
		link.origin.x += sign_x*0.165*bend/x_scale
		link.origin.y -= bend*0.085
		link.basis = Basis(Vector3.BACK,sign_x*0.30*bend)*link.basis
		return link
	# Seitlich über die Radkante, danach nach unten. Glieder am Bruch
	# fehlen, die dahinter liegenden Räder werden sichtbar.
	if t>0.92:
		link.basis = Basis.from_scale(Vector3.ONE*0.001)
		return link
	var curl := smoothstep(0.26,0.93,t)
	link.origin.x += sign_x*(width+0.12)*smoothstep(0.0,0.63,t)/x_scale
	link.origin.z -= t*t*0.54
	link.origin.y -= curl*(top-0.135)
	var twist := Basis(Vector3.BACK,sign_x*(0.32*sin(t*PI)+0.26*curl))
	var drop := Basis(Vector3.RIGHT,1.31*smoothstep(0.24,0.75,t))
	link.basis = drop*twist*link.basis
	return link
