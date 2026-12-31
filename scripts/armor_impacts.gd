extends RefCounted
## Lokale Treffermarken eines einzelnen Panzers. Der Kampf kennt keine
## Dreieckskollision. Die Richtung liefert die Fläche, die Treffernummer
## streut das Zentrum reproduzierbar, ohne den Zufall der Simulation anzufassen.
const Sight = preload("res://scripts/tank_sight.gd")
const SLOTS := [&"impact_a",&"impact_b",&"impact_c"]
enum { LEFT, RIGHT, NOSE, REAR, TURRET }
var marks := {}
var hits := 0
var broken := false

func hit(u,attacker,fraction: float) -> void:
	hits += 1
	var dir := Vector3.BACK
	if is_instance_valid(attacker) and attacker is Node3D:
		dir = u.global_basis.inverse()*(attacker.global_position-u.global_position)
		dir.y = 0.0
		dir = dir.normalized()
		if dir.is_zero_approx():
			dir = Vector3.BACK
	var local: Vector3 = dir.rotated(Vector3.UP,-u.turret.rotation.y)
	var health: float = u.hp/u.max_hp
	var radius := clampf(0.026+sqrt(fraction)*0.37,0.038,0.235)
	var phase := float(u.get_meta("nid",0))*0.381966
	var noise := fposmod(hits*0.618034+phase,1.0)-0.5
	# Ein Projektil trifft entweder die Wanne oder ein dem Schützen
	# zugewandtes Turmmodul. Die Optik kann nur am Turm ausfallen.
	var sight_hit: bool = not broken and local.z>0.58 and ((health<0.60 and fraction>=0.09) or health<0.25)
	if sight_hit or (local.z>0.45 and fraction>=0.045 and hits%3==0):
		var front := Vector3.ZERO
		var best := -INF
		for point: Vector3 in u.model.armor_faces:
			var dot := Vector3(point.x,0,point.z).normalized().dot(local)
			if dot>best:
				best = dot
				front = point
		_stamp(u,TURRET,front+Vector3.UP*noise*0.11,radius*0.72)
		if sight_hit:
			_set_sight(u,true)
	elif absf(dir.x)>absf(dir.z)*0.84 and u.model.has("panels"):
		var side := RIGHT if dir.x>0 else LEFT
		var length: float = preload("res://scripts/models.gd").VEH[u.def.model].len*0.88
		var z := clampf(dir.z/absf(dir.x)*0.41+noise*0.14,-0.46,0.46)*length
		var y := 0.061*sin(hits*2.35+phase)-0.015
		_stamp(u,side,Vector3(signf(dir.x)*0.108,y,z),radius)
	elif dir.z<0:
		var end: Vector3 = u.model.field_drive.outlet
		_stamp(u,REAR,Vector3(dir.x*0.84+noise*0.33,end.y-0.09,end.z+0.18),radius)
	else:
		var shape: String = u.def.model
		var k := 1.15 if shape=="heavy_tank" else (0.82 if shape=="scorpion" else 1.0)
		var top := 1.57 if shape=="heavy_tank" else (1.19 if shape=="tank" else 1.27)
		var x := clampf(dir.x*0.91+noise*1.14,-0.72,0.72)
		_stamp(u,NOSE,Vector3(x*k,top-0.16,2.22*k),radius)

func _stamp(u,part: int,p: Vector3,r: float) -> void:
	var entries: Array = marks.get(part,[])
	var slot := entries.size()
	var smallest := 0
	for i in entries.size():
		var old: Vector4 = entries[i]
		var distance := p.distance_to(Vector3(old.x,old.y,old.z))
		if distance<0.57*maxf(r,old.w):
			# Wiederholte Treffer vertiefen dieselbe Delle.
			r = minf(0.235,maxf(old.w,r)+0.16*minf(old.w,r))
			p = Vector3(old.x,old.y,old.z)
			slot = i
			break
		if old.w<entries[smallest].w:
			smallest = i
	if slot>=SLOTS.size():
		if entries[smallest].w>r:
			return
		slot = smallest
	var stamp := Vector4(p.x,p.y,p.z,r)
	if slot==entries.size():
		entries.append(stamp)
	else:
		entries[slot] = stamp
	marks[part] = entries
	_publish(u,part)

func _set_sight(u,value: bool) -> void:
	broken = value
	u.model.sight.mesh = Sight.wreck(u.def.faction,u.def.model) if value else u.model.intact_sight

func _publish(u,part: int) -> void:
	if DisplayServer.get_name()=="headless" or not preload("res://scripts/art_surfaces.gd").active():
		return
	var entries: Array = marks[part]
	var piece: MeshInstance3D
	match part:
		LEFT,RIGHT:
			if not u.model.has("panels"):
				return
			piece = u.model.panels[part]
			var clean: Mesh = piece.get_meta("intact")
			var chosen: Mesh = clean if entries.is_empty() else clean.get_meta("deformable")
			if piece.mesh!=chosen:
				piece.mesh = chosen
		NOSE:
			piece = u.model.glacis
		REAR:
			piece = u.model.field_drive.engine
		TURRET:
			piece = u.model.turret_armor
	for i in SLOTS.size():
		piece.set_instance_shader_parameter(SLOTS[i],entries[i] if i<entries.size() else Vector4.ZERO)

func repair(u) -> void:
	if broken and u.hp>=0.70*u.max_hp:
		_set_sight(u,false)
	if u.hp>=u.max_hp:
		for part in marks:
			marks[part] = []
			_publish(u,part)
		marks.clear()

func snapshot(side: int) -> Dictionary:
	return {"hits":hits,"marks":marks.duplicate(true),"broken":broken,"side":side}

func restore(u,data: Dictionary) -> void:
	hits = data.hits
	marks = data.marks.duplicate(true)
	u._track_side = data.side
	_set_sight(u,data.broken)
	for part in marks:
		_publish(u,part)
