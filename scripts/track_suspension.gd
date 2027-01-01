extends RefCounted
## Eine Seite des Laufwerks, in Modellkoordinaten. Die Federn verändern
## weder die Position der Einheit noch ihre Ausrichtung oder die Zielpunkte.
const COMPRESSION := 0.215
const DROOP := 0.165
const FREQUENCY := 32.0

var x: float
var stations: PackedFloat32Array
var travel := PackedFloat32Array()
var _velocity := PackedFloat32Array()
var _slope := PackedFloat32Array()
var _previous := Transform3D.IDENTITY
var _settled := false
var _ground_version := -1
var sink := Vector2.ZERO # Verdichtung unter erster und letzter Achse in Metern
var _last_sink := Vector2.ZERO
var _flat := true
var _crown := 0.0

func _init(center_x: float,axles: PackedFloat32Array) -> void:
	x = center_x
	stations = axles
	stations.sort()
	travel.resize(stations.size())
	_velocity.resize(stations.size())
	_slope.resize(stations.size())

func axle_at(z: float) -> int:
	var found := 0
	for i in range(1,stations.size()):
		if absf(z-stations[i])<absf(z-stations[found]):
			found = i
	return found

func step(frame: Transform3D,terrain,dt: float) -> bool:
	var version: int = terrain.craters.version if terrain is Node3D else 0
	if _settled and _ground_version==version and sink==_last_sink and frame.is_equal_approx(_previous):
		return false
	_last_sink = sink
	_ground_version = version
	_previous = frame
	_settled = true
	_flat = true
	_crown = 0.0
	var inverse_scale := 1.0/maxf(0.1,frame.basis.y.y)
	# Exakte Lösung der kritisch gedämpften Feder für einen konstanten
	# Bodenwert pro Schritt. Der Anschlag begrenzt das Einsinken beim Auflaufen.
	var decay := exp(-FREQUENCY*dt)
	for i in stations.size():
		var p := frame*Vector3(x,0,stations[i])
		var depth := lerpf(sink.x,sink.y,inverse_lerp(stations[0],stations[-1],stations[i]))
		var target := clampf((terrain.ground_y(p.x,p.z)-depth-p.y)*inverse_scale,-DROOP,COMPRESSION)
		var gap := travel[i]-target
		var c := _velocity[i]+FREQUENCY*gap
		var next := target+(gap+c*dt)*decay
		var speed := (_velocity[i]-FREQUENCY*c*dt)*decay
		if next<target-0.014:
			next = target-0.014
			speed = maxf(0.0,speed)
		if absf(next-target)<0.0004 and absf(speed)<0.008:
			next = target
			speed = 0.0
		else:
			_settled = false
		travel[i] = clampf(next,-DROOP,COMPRESSION)
		_velocity[i] = speed
		_flat = _flat and absf(travel[i])<0.0001
		_crown = maxf(_crown,travel[i])
	# Monotone Tangenten vermeiden ein Überschwingen zwischen zwei Achsen.
	for i in range(1,stations.size()-1):
		var a := (travel[i]-travel[i-1])/(stations[i]-stations[i-1])
		var b := (travel[i+1]-travel[i])/(stations[i+1]-stations[i])
		_slope[i] = 2.0*a*b/(a+b) if a*b>0.0 else 0.0
	return true

# Die Glieder folgen unten der Hüllkurve der Räder. Oben läuft die Kette
# unter Zug zu den Endrädern zurück. Beide Bögen behalten ihren Radius.
func bend(link: Transform3D,z: float,upper: bool) -> Transform3D:
	if _flat:
		return link
	if z<=stations[0]:
		link.origin.y += travel[0]
		return link
	if z>=stations[-1]:
		link.origin.y += travel[-1]
		return link
	var dy: float
	var slope: float
	if upper:
		var length := stations[-1]-stations[0]
		var t := (z-stations[0])/length
		var lift := _crown-0.5*(travel[0]+travel[-1])
		# Flache Tangenten an beiden Umlenkungen.
		var arch := 4.0*t*(1.0-t)
		dy = lerpf(travel[0],travel[-1],t*t*(3.0-2.0*t))+lift*arch*arch
		slope = ((travel[-1]-travel[0])*6.0*t*(1.0-t)+lift*8.0*arch*(1.0-2.0*t))/length
	else:
		var i := clampi(stations.bsearch(z)-1,0,stations.size()-2)
		var span := stations[i+1]-stations[i]
		var t := (z-stations[i])/span
		var gap := travel[i+1]-travel[i]
		var start := _slope[i]*span
		var end := _slope[i+1]*span
		var b := 3.0*gap-2.0*start-end
		var a := start+end-2.0*gap
		dy = travel[i]+t*(start+t*(b+t*a))
		slope = (start+t*(2.0*b+3.0*t*a))/span
	link.origin.y += dy
	link.basis = Basis(Vector3.RIGHT,-atan(slope))*link.basis
	# Den projizierten Abstand der Bolzen auch am Knick schließen.
	link.basis.z *= minf(1.12,sqrt(1.0+slope*slope))
	return link
