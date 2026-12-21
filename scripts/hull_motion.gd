extends Node3D
## Gefederter Teil des Panzers. Die lokale +Z-Achse zeigt zum Bug.
## Die Einheit, beide Ketten und die Zielberechnung bleiben im Bezugssystem
## des Bodens. Nur die Aufbauten bewegen sich um den Drehpunkt der Wanne.

# Eigenkreisfrequenz, Dämpfungsgrad, Lastwechsel pro m/s, Rückstoß pro Schuss.
const TUNING := {
	"west/tank": Vector4(10.2,0.55,0.142,0.68),
	"west/laser_tank": Vector4(9.4,0.60,0.131,0.025),
	"red/tank": Vector4(8.7,0.48,0.125,0.62),
	"red/heavy_tank": Vector4(7.5,0.53,0.143,0.47),
	"red/flame_tank": Vector4(8.9,0.52,0.123,0.081),
	"shadow/scorpion": Vector4(11.9,0.42,0.153,0.88)
}
var _tuning: Vector4
var _mount: Transform3D
var _center: Vector3
var _track
var _last_speed := 0.0
var _last_heading := 0.0
var _initialized := false
# x = Nicken, y = Federhöhe, z = Wanken.
var motion := Vector3.ZERO
var _velocity := Vector3.ZERO
var _slide := Vector3.ZERO

func fit(out: Dictionary,faction: String,model: String) -> void:
	name = "SprungHull"
	_tuning = TUNING[faction+"/"+model]
	_center = Vector3.UP*(0.62 if model=="heavy_tank" else 0.47)
	_track = out.get("track_visual",out.get("track_belt"))
	# Die importierte Turmaufnahme kann unter mehreren Modellknoten liegen.
	_mount = preload("res://scripts/models.gd")._rel(out.turret.get_parent(),out.root)
	out.root.add_child(self)
	for child in out.root.get_children():
		if child!=self and child!=_track and child is Node3D:
			child.reparent(self,false)
	out.hull_motion = self

func range_origin(u) -> Vector3:
	var tip: Vector3 = u.model.get("range_origin",u.muzzle_local)
	return u.body.global_transform*(_mount*(u.turret.transform*tip))

func kick(yaw: float,elevation: float) -> void:
	# Der Impuls wirkt entlang des Rohres. Ein querstehendes Geschütz
	# belastet die gegenüberliegende Kette, ein Schuss nach hinten den Bug.
	var force := _tuning.w
	var axis := Vector3(sin(yaw),0,cos(yaw))*cos(elevation)
	_velocity += Vector3(-axis.z,-sin(elevation)*0.68,axis.x)*force
	_slide = (_slide-axis*force*0.069).limit_length(0.062)

func _support() -> Vector3:
	if _track==null or _track.springs.size()!=2:
		return Vector3.ZERO
	var support := Vector3.ZERO
	for i in 2:
		if _track.damage_stage==2 and _track.damage_side==i:
			continue
		var spring = _track.springs[i]
		if spring._flat:
			continue
		var y: PackedFloat32Array = spring.travel
		var z: PackedFloat32Array = spring.stations
		# Aus der Auflage aller Laufrollen die Neigung der Wanne schätzen.
		# So hebt eine einzelne Kuppe das Fahrzeug nur anteilig an.
		var mean := 0.0
		var moment := 0.0
		var inertia := 0.0
		for j in y.size():
			mean += y[j]
			moment += y[j]*z[j]
			inertia += z[j]*z[j]
		mean /= y.size()
		support.y += mean*0.5
		support.x -= moment*0.5/maxf(0.1,inertia)
		support.z += mean*0.5/spring.x
	return support

func step(speed: float,heading: float,dt: float,on_ground: bool) -> void:
	if dt<=0.0:
		return
	var change := clampf(speed-_last_speed,-8.0,8.0)
	var turn := angle_difference(_last_heading,heading) if _initialized else 0.0
	_initialized = true
	_last_heading = heading
	_last_speed = speed
	var target := _support() if on_ground else Vector3.ZERO
	# Geschwindigkeitsänderung als Impuls, Querbeschleunigung als anhaltende Last.
	_velocity.x -= change*_tuning.z
	var yaw_rate := clampf(turn/dt,-2.8,2.8)
	target.z += clampf(speed*yaw_rate*0.0065,-0.077,0.077)
	if target==Vector3.ZERO and motion==Vector3.ZERO and _velocity==Vector3.ZERO and _slide==Vector3.ZERO:
		return
	# Exakte Lösung des gedämpften Schwingers für den aktuellen Sollwert.
	# Keine Abhängigkeit von der Bildrate oder einem zufälligen Wackeln.
	var omega := _tuning.x
	var damping := _tuning.y*omega
	var frequency := sqrt(omega*omega-damping*damping)
	var decay := exp(-damping*dt)
	var c := cos(frequency*dt)
	var s := sin(frequency*dt)/frequency
	var gap := motion-target
	motion = target+decay*(gap*c+(_velocity+gap*damping)*s)
	_velocity = decay*(_velocity*c-(_velocity*damping+gap*omega*omega)*s)
	_slide *= exp(-dt*13.0)
	# Die äußeren Ecken bleiben auch bei gleichzeitigem Bremsen, Kurvenfahrt
	# und Schuss innerhalb des Federwegs.
	var stroke := 2.0*absf(motion.x)+absf(motion.y)+1.4*absf(motion.z)
	if stroke>0.205:
		motion *= 0.205/stroke
	if (motion-target).length_squared()<0.00000001 and _velocity.length_squared()<0.000001:
		motion = target
		_velocity = Vector3.ZERO
	if _slide.length_squared()<0.00000001:
		_slide = Vector3.ZERO
	_apply()

func _apply() -> void:
	var rot := Basis(Vector3.BACK,motion.z)*Basis(Vector3.RIGHT,motion.x)
	transform = Transform3D(rot,_center-rot*_center+Vector3.UP*motion.y+_slide)

func snapshot() -> Dictionary:
	return {"motion":motion,"velocity":_velocity,"slide":_slide,"speed":_last_speed,
		"heading":_last_heading,"initialized":_initialized}

func restore(data: Dictionary,speed: float,heading: float) -> void:
	motion = data.get("motion",Vector3.ZERO)
	_velocity = data.get("velocity",Vector3.ZERO)
	_slide = data.get("slide",Vector3.ZERO)
	_last_speed = data.get("speed",speed)
	_last_heading = data.get("heading",heading)
	_initialized = data.get("initialized",true)
	_apply()
