extends RefCounted
## Bodenkontakt je Panzer. Zwei Auflagepunkte pro Kette, hinten und vorn.
## Die Sicht des Spielers bestimmt nur die Abdrücke, nie die Fahrphysik.
const Biome = preload("res://scripts/biome.gd")
const STEP := 0.1
var sink := Vector4.ZERO
var _target := Vector4.ZERO
var _sample := 0.0
var _limit: float
var _previous := [Vector2.INF,Vector2.INF]
var _phase := Vector2.ZERO
var _marks := not OS.get_cmdline_user_args().has("--nomarks")

func _init(model: String) -> void:
	# Maximale Setzung nach Fahrzeugklasse, bei vollständig aufgeweichter Erde.
	_limit = {"scorpion":0.125,"heavy_tank":0.24,"flame_tank":0.195,"laser_tank":0.165}.get(model,0.18)

static func wetness(rain: float,height: float,biome: String) -> float:
	var bank := (1.0-smoothstep(0.0,1.24,height))*0.86
	var moisture := 0.66 if biome=="marsh" else (0.25 if biome=="tropical" else 0.0)
	return maxf(rain,maxf(moisture,bank))

static func snow_cover(height: float,biome: String) -> float:
	var line := float(Biome.get_biome(biome).get("snow_y",999.0))
	return smoothstep(line,line+1.6,height)

func snapshot() -> Dictionary:
	return {"sink":sink,"target":_target,"sample":_sample,"last":_previous.duplicate(),"phase":_phase}

func restore(data: Dictionary) -> void:
	sink = data.get("sink",Vector4.ZERO)
	_target = data.get("target",Vector4.ZERO)
	_sample = data.get("sample",0.0)
	_previous = data.get("last",[Vector2.INF,Vector2.INF]).duplicate()
	_phase = data.get("phase",Vector2.ZERO)

func depth() -> float:
	return (sink.x+sink.y+sink.z+sink.w)*0.25

func _pressure(p: Vector3,biome: String) -> float:
	var t = Game.terrain
	if Game.on_road(p):
		return 0.0
	var y: float = t.height_at(p.x,p.z)
	if y<t.WATER_Y+0.15 or snow_cover(y,biome)>0.28:
		return 0.0
	return _limit*smoothstep(0.28,1.0,wetness(Game.rain,y,biome))

## Liefert die zusätzliche Neigung als Steigung nach rechts und nach vorn.
func step(u,track,dt: float) -> Vector2:
	if track==null or track.springs.size()!=2:
		return Vector2.ZERO
	var sc: float = u.body.scale.x
	var left = track.springs[0]
	var right = track.springs[1]
	_sample -= dt
	if _sample<=0.0:
		_sample = maxf(0.0,_sample+STEP)
		var frame := Basis(Vector3.UP,u.heading)
		var biome: String = Game.terrain.spec.get("biome","")
		for i in 2:
			var spring = track.springs[i]
			var center: Vector3 = u.position+frame.x*(spring.x*sc)
			_target[2*i] = _pressure(center+frame.z*(spring.stations[0]*sc),biome)
			_target[2*i+1] = _pressure(center+frame.z*(spring.stations[-1]*sc),biome)
	if sink==Vector4.ZERO and _target==Vector4.ZERO:
		return Vector2.ZERO
	# Beim Auffahren auf festen Grund stützen sich die Rollen sofort wieder ab.
	var settle := 1.0-exp(-dt*(3.25+absf(u.speed_now)*0.56))
	for i in 4:
		if _target[i]<sink[i]:
			sink[i] = lerpf(sink[i],_target[i],1.0-exp(-dt*12.0))
		else:
			sink[i] = lerpf(sink[i],_target[i],settle)
		if absf(sink[i]-_target[i])<0.0001:
			sink[i] = _target[i]
	left.sink = Vector2(sink.x,sink.y)
	right.sink = Vector2(sink.z,sink.w)
	var span: float = (right.x-left.x)*sc
	var length: float = (left.stations[-1]-left.stations[0])*sc
	return Vector2((sink.z+sink.w-sink.x-sink.y)*0.5/span,(sink.y+sink.w-sink.x-sink.z)*0.5/length)

func print_tracks(u,track) -> void:
	if not _marks or track==null or track.springs.size()!=2:
		return
	if not u.visible:
		_previous.fill(Vector2.INF)
		return
	var t = Game.terrain
	var belt = u.model.get("track_belt")
	var width: float = (belt.belt_w if belt!=null else 0.55)*u.body.scale.x
	for i in 2:
		if track.damage_stage==2 and track.damage_side==i:
			_previous[i] = Vector2.INF
			continue
		var spring = track.springs[i]
		var patch: Vector3 = track.to_global(Vector3(spring.x,0.0,spring.stations[0]))
		var end := Vector2(patch.x,patch.z)
		var start: Vector2 = _previous[i]
		var distance := start.distance_to(end)
		if distance<0.22:
			continue
		if absf(patch.x)>=Game.HALF or absf(patch.z)>=Game.HALF or not Game.is_visible_cell(patch) \
				or Game.on_road(patch) or t.height_at(patch.x,patch.z)<t.WATER_Y+0.15:
			_previous[i] = Vector2.INF
			continue
		_previous[i] = end
		# Bei Sichtwechseln und Transporten keinen Querstrich über die Karte ziehen.
		if not start.is_finite() or distance>1.6:
			continue
		t.battle.ruts.stroke(start,end,width,sink[2*i],_phase[i])
		t.battle.set_process(true)
		_phase[i] = fposmod(_phase[i]+distance,t.battle.ruts.PROFILE_LENGTH)
