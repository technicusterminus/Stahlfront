extends Node3D
## Gemeinsame Partikelsysteme für einmalige Effekte in der Ferne. Ein eigenes System je Rauchwolke kostet
## in großen Gefechten mehrere Millisekunden Verwaltung je Bild. Hier teilen sich alle Stöße mit gleichem
## Material ein System: gleiche Teilchen, gleiche Dauer, gleicher zeitlicher Ablauf.
const SLICE := 30.0   # So oft je Sekunde rechnen auch die einzelnen Systeme.
const BINS := 80
## Nur diese Stöße, von unten nach oben: Staub unter dem Feuer, Rauch darüber. Alles andere bekommt weiter
## ein eigenes System, zum Beispiel Flammenstrahlen, die nach dem Auslösen noch gedreht werden.
const ORDER := ["dust","debris","clods","sparks","embers","fire","core","smoke","after","sparkle"]

class Shared:
	var node: GPUParticles3D
	var life := 0.0
	var radius := 0.0
	var until := -1.0

var _shared := {}
var _due := {}
var _clock := 0.0
var _slice := 0
var _rng := RandomNumberGenerator.new()
# Laufende Stöße, je Viertelsekunde ihres Endes gezählt.
var _ends := PackedInt32Array()
var _bin := 0
var bursts := 0

func _init() -> void:
	_ends.resize(BINS)

## false: Dieser Stoß passt in kein gemeinsames System und braucht ein eigenes.
func burst(pos: Vector3, pm: ParticleProcessMaterial, quad: QuadMesh, amount: int, life: float, explos: float) -> bool:
	if not _shared.has(pm):
		_shared[pm] = _create(pm,quad,amount,life)
	var s: Shared = _shared[pm]
	if s == null or not is_equal_approx(s.life,life) or s.node.draw_pass_1 != quad:
		return false
	var spread := (1.0-explos)*life
	# Der Ursprung bestimmt nur, vor welchen anderen durchsichtigen Flächen die Wolken liegen.
	if global_position.distance_squared_to(pos) > 15.0*15.0:
		global_position = pos
	if s.until < _clock:
		# Neuer Zufall, solange kein Teilchen lebt. Sonst sähe jede einzelne Explosion gleich aus.
		s.node.seed = _rng.randi()
		s.node.show()
		RenderingServer.particles_restart(s.node.get_base())
	s.until = maxf(s.until,_clock+life+0.4)
	for i in amount:
		var at := pos
		if s.radius > 0.0:
			at += Vector3(_rng.randfn(),_rng.randfn(),_rng.randfn()).normalized()*s.radius*pow(_rng.randf(),1.0/3.0)
		# Ein eigenes System wird 0,3 s nach seiner Lebensdauer gelöscht. Spät ausgestoßene Teilchen
		# enden auch hier zu diesem Zeitpunkt. share verkürzt nur ihr Leben, nicht den Farbverlauf.
		var late := spread*i/amount
		var share := minf(1.0,(life+0.3-late)/life)
		var slot := int((_clock+late)*SLICE)
		if slot <= _slice:
			_put(s,at,share)
		else:
			_due.get_or_add(slot,[]).append_array([s,at,share])
	var end := mini(int((life+0.3)*4.0)+1,BINS-1)
	_ends[(_bin+end)%BINS] += 1
	bursts += 1
	return true

## share: Anteil der Lebensdauer, den dieses Teilchen bekommt.
func _put(s: Shared, at: Vector3, share: float) -> void:
	s.node.emit_particle(Transform3D(Basis.IDENTITY,at),Vector3.ZERO,Color.WHITE,Color(0.0,0.0,0.0,share),
		GPUParticles3D.EMIT_FLAG_POSITION|GPUParticles3D.EMIT_FLAG_CUSTOM)

func _create(pm: ParticleProcessMaterial, quad: QuadMesh, amount: int, life: float) -> Shared:
	var key := String(pm.get_meta("key",""))
	var layer := ORDER.find_custom(func(id): return key.begins_with(id))
	if layer < 0:
		return null
	var s := Shared.new()
	s.life = life
	s.radius = pm.emission_sphere_radius
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = quad
	p.amount = clampi(amount*160,256,2048)
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.use_fixed_seed = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.sorting_offset = 0.1*(layer+1)
	# Immer im Bild: Außerhalb hält die Engine Teilchen an, sie kämen beim Zurückschwenken wieder.
	p.sorting_use_aabb_center = false
	p.visibility_aabb = AABB(Vector3(-Game.HALF*2,-200,-Game.HALF*2),Vector3(Game.HALF*4,400,Game.HALF*4))
	add_child(p)
	s.node = p
	return s

func _process(delta: float) -> void:
	_clock += delta
	var now := int(_clock*SLICE)
	while _slice < now:
		_slice += 1
		if _due.has(_slice):
			var list: Array = _due[_slice]
			for i in range(0,list.size(),3):
				_put(list[i],list[i+1],list[i+2])
			_due.erase(_slice)
	while _bin < int(_clock*4.0):
		_bin += 1
		bursts -= _ends[_bin%BINS]
		_ends[_bin%BINS] = 0
	for s in _shared.values():
		if s != null and s.node.visible and s.until < _clock:
			s.node.hide()
