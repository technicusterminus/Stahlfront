extends RefCounted
## Fahrspuren am Fahrzeug. Das Material und die Netze gehören dem Typ,
## der Belag und der mechanische Zustand immer nur einer einzelnen Wanne.
const FX = preload("res://scripts/fx.gd")
const Mud = preload("res://scripts/track_mud.gd")
const Biome = preload("res://scripts/biome.gd")
const SAMPLE := 0.20
const STEP := 1.0/64.0

# Staub, Erde, Wasserfilm und Schnee. Auch außerhalb der Kamerasicht fortschreiben.
var residue := Vector4.ZERO
var surfaces: Array[GeometryInstance3D] = []
var engine: MeshInstance3D
var pivot: Vector3
var outlet: Vector3
var engine_load := 0.0
var heat := 0.0
var angle := 0.0
var elevation := 0.0
var ground_wet := 0.0
var paved := false
var snow := 0.0
var _last := Vector4.ZERO
var _distance := 0.0
var _elapsed := 0.0
var _sampled := false
var _near := false
var _mechanical := 0.0
var _pulse := 0.0
var _old_speed := 0.0
var _roar := 0.0
var _smoke := 0.0
var _spray := 0.0
var _mud_metres := 0.0
var _side := 1.0
var _track_side := 1.0
var _render := DisplayServer.get_name()!="headless"

func _init(model: String,tip: Vector3) -> void:
	var z := 1.53 if model in ["tank","heavy_tank"] else (1.03 if model=="scorpion" else 1.24)
	pivot = Vector3(0,tip.y,z)

# Die Abtragsrate hängt von Wetter und zurückgelegter Strecke ab. Anhalten im
# Regen wäscht losen Staub ab, aber erzeugt keinen neuen Schlamm.
func collect(dt: float,metres: float,rain: float,road: bool,height: float,biome: String) -> void:
	paved = road
	var bank := 1.0-smoothstep(0.0,1.24,height)
	var line := float(Biome.get_biome(biome).get("snow_y",999.0))
	snow = smoothstep(line,line+1.6,height) if not road else 0.0
	var moisture := 0.66 if biome=="marsh" else (0.25 if biome=="tropical" else 0.0)
	ground_wet = rain if road else maxf(rain,maxf(moisture,bank*0.86))
	var water := maxf(rain,ground_wet*minf(1.0,metres/maxf(dt,0.001)*0.25))
	var loose := 0.065 if road else (1.55 if biome in ["steppe","ashland","volcanic"] else 1.0)
	var dry := (1.0-ground_wet)*(1.0-snow)
	var dirt := metres*(1.0-snow)*(0.025 if road else 1.0)
	var dust := residue.x*exp(-rain*dt*0.19-metres*ground_wet*0.017)
	var mud := residue.y*exp(-dt*rain*0.014-metres*(0.012 if road else dry*0.0026))
	var film := lerpf(residue.z,water,1.0-exp(-dt*(0.51 if water>residue.z else 0.038)))
	var ice := residue.w*exp(-dt*(1.0-snow)*0.033-rain*dt*0.12)
	dust += (1.0-dust)*(1.0-exp(-metres*loose*dry*dry*0.013))
	mud += (1.0-mud)*(1.0-exp(-dirt*ground_wet*0.022))
	ice += (1.0-ice)*(1.0-exp(-metres*snow*0.029))
	residue = Vector4(dust,mud,film,ice).clamp(Vector4.ZERO,Vector4.ONE)

func snapshot() -> Dictionary:
	return {"coat":residue,"heat":heat,"load":engine_load,"distance":_distance,"elapsed":_elapsed,
		"sampled":_sampled,"wet":ground_wet,"paved":paved,"snow":snow}

func restore(data: Dictionary,speed: float) -> void:
	residue = data.coat
	heat = data.heat
	engine_load = data.load
	_distance = data.distance
	_elapsed = data.elapsed
	_sampled = data.sampled
	ground_wet = data.wet
	paved = data.paved
	snow = data.snow
	_old_speed = speed
	_publish()

func _publish() -> void:
	if not _render:
		return
	var current := residue.snapped(Vector4.ONE*STEP)
	if current==_last:
		return
	_last = current
	for part in surfaces:
		if is_instance_valid(part):
			part.set_instance_shader_parameter("field_coat",current)

func step(u,dt: float,nearby: bool) -> void:
	var speed: float = absf(u.speed_now)
	var pace := clampf(speed/maxf(0.1,u.def.speed),0.0,1.0)
	var surge := clampf((speed-_old_speed)/maxf(0.001,dt*5.0),0.0,1.0)
	_old_speed = speed
	_roar = maxf(surge,_roar-dt*1.6)
	engine_load = lerpf(engine_load,minf(1.0,pace*0.82+_roar*0.6),1.0-exp(-dt*4.4))
	heat = lerpf(heat,engine_load,1.0-exp(-dt*(0.29 if engine_load>heat else 0.086)))
	_distance += speed*dt
	_elapsed += dt
	if not _sampled or _elapsed>=SAMPLE-0.00001:
		_sampled = true
		var here: Vector3 = u.position
		collect(_elapsed,_distance,Game.rain,Game.on_road(here),here.y,Game.terrain.spec.get("biome",""))
		_elapsed = 0.0
		_distance = 0.0
		if nearby:
			_publish()
	elif nearby and not _near:
		_publish()
	_near = nearby
	# Die Höhenrichtung hängt vom Ziel ab, nie von der Sicht des Spielers.
	_aim(u,dt)
	_mechanical += dt
	if not nearby or _mechanical<1.0/30.0:
		return
	var elapsed := minf(_mechanical,0.1)
	_mechanical = 0.0
	angle = fposmod(angle+elapsed*(2.25+engine_load*4.2+heat*2.35),TAU)
	_pulse = fposmod(_pulse+elapsed*(29.0+engine_load*25.0),TAU)
	if _render and is_instance_valid(engine) and engine.material_override is ShaderMaterial:
		var shake: float = sin(_pulse)*(0.003+engine_load*0.005+u._damage_stage*0.0015)
		engine.set_instance_shader_parameter("mechanism",Vector4(angle,heat,shake,engine_load))

func _aim(u,dt: float) -> void:
	if u.turret==null:
		return
	var pitch := 0.0
	var target = u.target
	var valid: bool = is_instance_valid(target) and target.alive
	if valid or u.burst_left>0:
		var point: Vector3 = u.burst_pos
		if valid:
			point = target.position+Vector3.UP*1.5 if target.is_building else target.aim_point()
		var local: Vector3 = u.turret.to_local(point)-pivot
		# Beim Einschwenken auch den seitlichen Abstand berücksichtigen.
		pitch = clampf(atan2(local.y,maxf(Vector2(local.x,local.z).length(),0.1)),-0.047,0.265)
	var next := move_toward(elevation,pitch,dt*0.54)
	if next!=elevation:
		elevation = next
		var rot := Basis(Vector3.RIGHT,-elevation)
		u.model.gun_cradle.transform = Transform3D(rot,pivot-rot*pivot)

func trails(u,dt: float) -> void:
	if not _render or not _near:
		return
	var speed: float = absf(u.speed_now)
	_spray -= dt
	_smoke -= dt
	# Die Greifstege reißen auf beiden Seiten in kurzen Abständen Erde los.
	# Feiner Sprühnebel bleibt ein seltenerer, eigener Effekt.
	if speed>1.2 and ground_wet>0.28 and snow<=0.28 and not paved:
		_mud_metres += speed*dt
		if _mud_metres>=0.33:
			_mud_metres = fmod(_mud_metres,0.33)
			for i in 2:
				_throw_soil(u,i,speed,true)
	else:
		_mud_metres = 0.0
	if speed>1.2 and _spray<=0.0:
		_spray = (0.42 if paved else 0.28)-engine_load*0.088
		var side := 1 if _track_side>0.0 else 0
		_track_side *= -1.0
		_throw_soil(u,side,speed,false)
	if _smoke<=0.0 and (speed>0.45 or _roar>0.23 or u._damage_stage>0):
		var puff: bool = _roar>0.69 or u._damage_stage==2
		_smoke = 0.64-0.18*engine_load-0.071*u._damage_stage
		var point := engine.to_global(Vector3(outlet.x*_side,outlet.y,outlet.z))
		_side *= -1.0
		FX.exhaust(point,puff)

func _throw_soil(u,side: int,speed: float,clumps: bool) -> void:
	var belt = u.model.get("track_belt")
	var track = u.model.get("track_visual",belt)
	if track==null or track.springs.is_empty() or (track.damage_stage==2 and track.damage_side==side):
		return
	var spring = track.springs[side]
	var rear: float = -2.16 if belt==null else belt._sides[side].zr-belt._sides[side].R*0.68
	var point: Vector3 = track.to_global(Vector3(spring.x,0.19+spring.travel[0],rear))
	if clumps:
		var heading: Vector3 = u.global_basis.z.normalized()
		var outward: Vector3 = u.global_basis.x.normalized()*signf(spring.x)
		Mud.kick(point,heading,outward,speed,ground_wet,u.body.scale.x)
	elif snow>0.28 or ground_wet>0.28:
		FX.track_spray(point,snow>0.28,paved)
	elif not paved:
		FX.dust(point,0.28+engine_load*0.27)
