extends MeshInstance3D
## Die GLB-Ausrüstung liegt in der Ruhepose im Modellraum. Aus der Ferne werden
## die starren Teile mit je einem Knochengewicht in einem Durchgang gezeichnet.
const M = preload("res://scripts/models.gd")
static var _kits := {}
var parts: Array[MeshInstance3D] = []
var _delay := 0.0
var _player: AnimationPlayer
const Palette = preload("res://scripts/march_palette.gd")
var _original: Node3D
var _rest: Transform3D
var _clip := -1
var _playing := &""
var _loops := false
var _rig: Skeleton3D
var _elapsed := 0.0
var _start := -1.0   # aus der Ferne gesetzte Stelle der Bewegung, sonst gilt der AnimationPlayer
var _length := 1.0
var _face: MeshInstance3D
var _flinch
var _stowed := {}
static var _hidden_weapon: StandardMaterial3D

## Das Gewehr und die Handschuhe liegen auf getrennten Flächen desselben
## Imports. Nur an dieser Instanz ausblenden, das gemeinsame Mesh bleibt intakt.
func stow_weapon(stow: bool) -> void:
	if stow == (not _stowed.is_empty()):
		return
	var hand := _rig.find_child("Equipment_hand_R",true,false) as MeshInstance3D
	if hand==null:
		return
	set_instance_shader_parameter("weapon_stowed",stow)
	if not stow:
		for i in _stowed:
			hand.set_surface_override_material(i,_stowed[i])
		_stowed.clear()
		return
	if _hidden_weapon==null:
		_hidden_weapon = StandardMaterial3D.new()
		_hidden_weapon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_hidden_weapon.albedo_color = Color.TRANSPARENT
	for i in hand.mesh.get_surface_count():
		if hand.mesh.surface_get_material(i).resource_name!="Gloves":
			_stowed[i] = hand.get_surface_override_material(i)
			hand.set_surface_override_material(i,_hidden_weapon)

func flinch(direction: Vector3, fraction: float) -> void:
	if visible or not _face.is_visible_in_tree():
		return
	if _flinch==null:
		_flinch = preload("res://scripts/hit_reaction.gd").new()
		_flinch.bind(_face.get_parent().get_parent())
	_flinch.hit(direction,fraction)
var _mood := Vector4.ZERO
var _breath := 0.0
var _tempo := 1.0
static var _styles := {}

func setup(root: Node3D, faction: String, model: String, team: Color) -> void:
	var head = root.find_child("Equipment_head", true, false)
	var chest = root.find_child("Equipment_chest", true, false)
	if head == null or chest == null or not head.get_parent() is BoneAttachment3D:
		queue_free()
		return
	var rig := head.get_parent().get_parent() as Skeleton3D
	if rig == null or not rig.has_node("Body") or rig.get_node("Body").skin == null:
		queue_free()
		return
	# Helm, Gesicht und Anbauteile gemeinsam um den Halsansatz anpassen.
	# Die Augen- und Lippenparameter beziehen sich auf das ursprüngliche Netz.
	var face_rest: Transform3D = rig.get_bone_global_rest(head.get_parent().bone_idx)*head.transform
	var fit := Basis.from_scale(Vector3(0.89,0.915,0.90))
	var neck := Vector3(0,1.58,0)
	head.transform *= Transform3D(fit,neck-fit*neck)
	var key := faction + "_" + model + team.to_html()
	var make := not _kits.has(key)
	var kit: Dictionary = {} if make else _kits[key]
	if make:
		kit.head = _head(faction, team)
		kit.chest = _chest(faction, team, model == "inf_at")
	for anchor in [head, chest]:
		var trim := MeshInstance3D.new()
		trim.mesh = kit.head if anchor == head else kit.chest
		trim.name = "Insignia"
		anchor.add_child(trim)
	for part in rig.find_children("Equipment_*", "MeshInstance3D", true, false):
		var joint = part.get_parent()
		if not joint is BoneAttachment3D or joint.get_parent() != rig or joint.bone_idx < 0:
			queue_free()
			return
		parts.append(part)
	_player = root.find_children("*","AnimationPlayer",true,false).front()
	_player.set_meta("formation",self)
	if make:
		kit.battle = preload("res://scripts/battle_motion.gd").build(rig,_player)
	_player.add_animation_library("field",kit.battle)
	_original = root.get_child(0)
	_rest = _original.transform
	if make:
		kit.mesh = _merge(rig)
		_kits[key] = kit
	_rig = rig
	name = "Formation"
	mesh = kit.mesh
	transform = M._rel(rig,root)
	custom_aabb = AABB(Vector3(-1.2,-0.4,-1.3),Vector3(2.4,2.7,3.8))
	hide()
	root.add_child(self)
	_face = head
	for i in head.mesh.get_surface_count():
		if head.mesh.surface_get_material(i).resource_name == "Skin":
			var tone: Color = head.get_active_material(i).albedo_color
			set_instance_shader_parameter("skin_color",tone)
			head.set_instance_shader_parameter("lid_tone",tone)
			break
	for i in head.mesh.get_surface_count():
		if head.mesh.surface_get_material(i).resource_name != "EyeWhite":
			continue
		if not kit.has("eye"):
			var eye := ShaderMaterial.new()
			eye.shader = preload("res://shaders/field_eye.gdshader")
			var rest := face_rest
			var axes := rest.basis.transposed()
			eye.set_shader_parameter("local_x",Vector4(axes.x.x,axes.x.y,axes.x.z,rest.origin.x))
			eye.set_shader_parameter("local_y",Vector4(axes.y.x,axes.y.y,axes.y.z,rest.origin.y))
			for surface in ["Lip","Eyebrow"]:
				var detail := ShaderMaterial.new()
				detail.shader = preload("res://shaders/field_expression.gdshader")
				detail.set_shader_parameter("local_x",eye.get_shader_parameter("local_x"))
				detail.set_shader_parameter("local_y",eye.get_shader_parameter("local_y"))
				detail.set_shader_parameter("forward_axis",axes.z)
				detail.set_shader_parameter("brow",surface=="Eyebrow")
				detail.set_shader_parameter("red",faction=="red")
				detail.set_shader_parameter("half_width",{"west":0.028,"red":0.031,"shadow":0.029}[faction])
				kit[surface] = detail
			eye.set_shader_parameter("orbit",{"west":Vector3(0.034,0.0017,0.8),"red":Vector3(0.036,-0.0003,0.73),"shadow":Vector3(0.034,0.0012,0.91)}[faction])
			eye.set_shader_parameter("iris",{"west":Color("#644326"),"red":Color("#41585c"),"shadow":Color("#513521")}[faction])
			kit.eye = eye
		head.set_surface_override_material(i,kit.eye)
		head.set_instance_shader_parameter("look_phase",float(head.get_instance_id()%859)*0.01)
		break
	for i in head.mesh.get_surface_count():
		var surface: String = head.mesh.surface_get_material(i).resource_name
		if surface in ["Lip","Eyebrow"] and kit.has(surface):
			head.set_surface_override_material(i,kit[surface])
	# Keine zusätzlichen Zufallszahlen der Simulation verbrauchen.
	var phase := float(head.get_instance_id()%859)/859.0
	_breath = phase*TAU
	_tempo = 0.85+phase*0.3
	_personalize(rig,faction,model,int(phase*3))

func _personalize(rig: Skeleton3D, faction: String, model: String, style: int) -> void:
	# Die Übersicht verwendet weiter die gemeinsame Tabelle. Für die Nähe
	# teilen sich Figuren desselben Typs je drei Bewegungssätze.
	var original := _player.get_animation_library(&"")
	var key := "%s/%s/%d" % [faction,model,style]
	if not _styles.has(key):
		var library := AnimationLibrary.new()
		for clip in original.get_animation_list():
			var source := original.get_animation(clip)
			if clip not in [&"Idle",&"Walk",&"Crouch",&"LowWalk"]:
				library.add_animation(clip,source)
				continue
			var motion := source.duplicate() as Animation
			var moving := clip in [&"Walk",&"LowWalk"]
			var low := clip in [&"Crouch",&"LowWalk"]
			var phase := style*TAU/3.0
			var lean: float = {"west":0.012,"red":0.032,"shadow":0.057}[faction]
			for track in source.get_track_count():
				if source.track_get_type(track)!=Animation.TYPE_ROTATION_3D:
					continue
				var bone := source.track_get_path(track).get_subname(0)
				if bone not in [&"chest",&"head"]:
					continue
				var basis := rig.get_bone_global_rest(rig.find_bone(bone)).basis.get_rotation_quaternion()
				for k in source.track_get_key_count(track):
					var t := source.track_get_key_time(track,k)*TAU/source.length
					var sway := sin(t+phase)
					var breath := cos(2*t+phase)
					var angles := Vector3(lean+0.012*breath,0.027*sway,0.025*sway)
					if bone==&"head":
						var scan := (0.075 if moving else 0.16)*(0.53 if low else 1.0)
						angles = Vector3(-lean+0.023*breath,scan*sway,0.031*cos(t+phase))
					var base: Quaternion = source.track_get_key_value(track,k)
					var q := base*basis.inverse()*Quaternion.from_euler(angles)*basis
					motion.track_set_key_value(track,k,q.normalized())
			library.add_animation(clip,motion)
		_styles[key] = library
	_player.remove_animation_library(&"")
	_player.add_animation_library(&"",_styles[key])
	_player.play(&"Idle")

func react(delta: float, exertion: float, alert: bool, hit: bool) -> void:
	if visible or not _face.is_visible_in_tree():
		return
	_breath += delta*_tempo*(2.1+exertion*3.6)
	var effort := exertion*(0.68+0.32*sin(_breath))+0.055
	_mood.x = lerpf(_mood.x,effort,1.0-exp(-delta*(8.0 if effort>_mood.x else 2.6)))
	_mood.y = lerpf(_mood.y,float(alert),1.0-exp(-delta*(13.0 if alert else 4.0)))
	_mood.z = lerpf(_mood.z,float(hit),1.0-exp(-delta*(29.0 if hit else 7.5)))
	_mood.w = sin(_breath*0.57)
	_face.set_instance_shader_parameter("expression",_mood)

func restart_shot() -> void:
	_clip = -1
	if _shared:
		crowd.call(self,_player,2)
	_start = 0.0

## Nur in der Fernansicht: Die neue Bewegung beginnt an dieser Stelle. AnimationPlayer.seek würde dafür das
## ausgeblendete Skelett einmal ganz durchrechnen.
func begin_at(time: float) -> void:
	_start = time

func clip_time() -> float:
	return _start if _start >= 0.0 else _player.current_animation_position

## Fernmodelle im Spiel rechnet Game einmal je Bild gemeinsam (native/crowd.h), der eigene _process ruht
## dann. Ohne DLL und in eigenen Ansichten (Porträt, Modellschau) läuft er wie bisher.
static var crowd := Callable()
var _shared := false

func _share(on: bool) -> void:
	if on == _shared:
		return
	_shared = on
	set_process(not on)
	var state = crowd.call(self,_player,int(on))
	if not on and state is Vector2:
		_clip = int(state.x)
		_elapsed = state.y

func _exit_tree() -> void:
	_share(false)

func _enter_tree() -> void:
	if visible and _player != null and crowd.is_valid() and get_viewport() == get_tree().root:
		_share(true)

# Länge und Wiederholung nur beim Wechsel der Bewegung abfragen. Leer: unbekannt, wieder Nahmodell.
func _read_clip() -> PackedFloat64Array:
	var playing := StringName(_player.current_animation)
	if _clip == -1 or playing != _playing:
		_playing = playing
		_clip = Palette.CLIPS.find(playing)
		if _clip == -1:
			_switch(false)
			return PackedFloat64Array()
		_length = maxf(0.001,_player.current_animation_length)
		_elapsed = clip_time()
		_loops = _player.get_animation(playing).loop_mode != Animation.LOOP_NONE
	return PackedFloat64Array([_clip,_length,_elapsed,int(_loops)])

func _process(delta: float) -> void:
	if _shared:
		return
	_delay -= delta
	if _delay <= 0.0:
		_delay = 0.1
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var far := cam.global_position.distance_squared_to(global_position) > (26.0 * 26.0 if visible else 30.0 * 30.0)
			far = far and _player.current_animation in Palette.CLIPS
			if far != visible:
				_switch(far)
	if not visible:
		return
	if (_clip == -1 or StringName(_player.current_animation) != _playing) and _read_clip().is_empty():
		return
	_elapsed += delta*_player.speed_scale
	_elapsed = fposmod(_elapsed,_length) if _loops else minf(_elapsed,_length)
	set_instance_shader_parameter(&"row",_clip*(Palette.STEPS+1)+Palette.STEPS*_elapsed/_length)

func _switch(far: bool) -> void:
	if far:
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_original.hide()
		# Die ausgeblendeten Knochenteile brauchen keine Positionsupdates.
		_original.top_level = true
		# Auch das ausgeblendete Skelett rechnet sonst in jedem Bild weiter.
		_rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		_clip = -1
		_start = -1.0
	else:
		_share(false)
		_original.top_level = false
		_rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
		_original.transform = _rest
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		if _clip >= 0 and _player.current_animation == Palette.CLIPS[_clip]:
			_player.seek(_elapsed,true)
		elif _start >= 0.0:
			_player.seek(_start,true)
		_start = -1.0
		_original.show()
	visible = far
	if far and crowd.is_valid() and is_inside_tree() and get_viewport() == get_tree().root:
		_share(true)

func _merge(rig: Skeleton3D) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedVector2Array()
	var weights := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in parts:
		var sources := [part]
		if part.has_node("Insignia"):
			sources.append(part.get_node("Insignia"))
		var joint: int = part.get_parent().bone_idx
		var rest := rig.get_bone_global_rest(joint) * part.transform
		for source in sources:
			for i in source.mesh.get_surface_count():
				var a: Array = source.mesh.surface_get_arrays(i)
				var material: Material = source.get_active_material(i)
				var shade: Color = material.albedo_color if material is BaseMaterial3D else material.get_shader_parameter("base_col")
				var surface: String = source.mesh.surface_get_material(i).resource_name
				if surface in ["Skin","FieldSkin","SkinDark"]:
					shade = Color(1,1,1,0) if surface in ["Skin","FieldSkin"] else Color(0.65,0.65,0.65,0)
				elif surface == "Hair":
					shade = Color("#452f23")
				# Nur für das Fernmodell. Jeder gemeinsame Punkt bleibt auf genau
				# einem Knochen und Material, damit Besätze und Gelenke intakt bleiben.
				var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var dirs: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var triangles: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var cell := 0.023 if source != part else 0.046
				var offset := points.size()
				var remap := PackedInt32Array()
				remap.resize(vertices.size())
				var bins := {}
				var linear := shade.srgb_to_linear()
				for j in vertices.size():
					var v := rest * vertices[j]
					var grid := Vector3i((v/cell).round())
					var slot: int = bins.get(grid,-1)
					var normal := rest.basis * dirs[j]
					if slot == -1:
						slot = points.size()
						bins[grid] = slot
						points.append(v)
						normals.append(normal)
						colors.append(linear)
					else:
						normals[slot] += normal
					remap[j] = slot
				var weapon := float(source.name==&"Equipment_hand_R" and surface!="Gloves")
				for j in range(offset,points.size()):
					bones.append(Vector2(joint,joint))
					weights.append(Vector2(0,weapon))
					normals[j] = normals[j].normalized() if normals[j].length_squared() > 0.0001 else Vector3.UP
				if triangles.is_empty():
					triangles.resize(vertices.size())
					for j in vertices.size():
						triangles[j] = j
				for j in range(0,triangles.size(),3):
					var x := remap[triangles[j]]
					var y := remap[triangles[j+1]]
					var z := remap[triangles[j+2]]
					if x != y and y != z and z != x:
						indices.append(x)
						indices.append(y)
						indices.append(z)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = bones
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	Palette.append_body(rig,rig.get_node("Body"),arrays)
	# Gröbere Stufen für die Übersicht. Godot wählt sie nach Größe im Bild, auch für den Schatten.
	var levels := ImporterMesh.new()
	levels.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	levels.generate_lods(60.0, 60.0, [])
	var result := levels.get_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/formation.gdshader")
	mat.set_shader_parameter("poses",Palette.bake(rig,_player))
	result.surface_set_material(0, mat)
	return result

static func _finish() -> Mesh:
	var temp := Node3D.new()
	M._flush(temp)
	var result: Mesh = temp.get_child(0).mesh
	temp.free()
	return result

static func _head(f: String, team: Color) -> Mesh:
	var stripe = M.mat(team, 0.05, 0.62)
	var dark = M.mat(Color("#242735"), 0.1, 0.7)
	var brass = M.mat(Color("#a88455"),0.64,0.39)
	match f:
		"west":
			for s in [-1,1]:
				var axis := Vector3(0,0,PI/2)
				M._bc(0.039,0.039,0.026,Vector3(s*0.13,1.698,0),dark,axis,24)
				M._bc(0.028,0.028,0.029,Vector3(s*0.13,1.698,0),stripe,axis,24)
				M._bc(0.022,0.022,0.032,Vector3(s*0.13,1.698,0),dark,axis,24)
				for j in [-1,0,1]:
					M._bb(Vector3(0.004,0.003,0.022),Vector3(s*0.146,1.698+j*0.007,0),brass)
		"red":
			for s in [-1,1]:
				var turn := Vector3(PI/2-0.23,s*0.38,0)
				var at := Vector3(s*0.046,1.803,0.123)
				M._bc(0.041,0.041,0.037,at,dark,turn,24)
				M._bc(0.035,0.035,0.04,at,brass,turn,24)
				M._bc(0.031,0.031,0.043,at,M.mat(Color("#283b44"),0.27,0.34),turn,24)
			M._bb(Vector3(0.033,0.012,0.013),Vector3(0,1.805,0.132),dark)
		"shadow":
			M._bb(Vector3(0.033,0.033,0.009),Vector3(0,1.772,0.151),brass,Vector3(0,0,PI/4))
			M._bb(Vector3(0.022,0.022,0.01),Vector3(0,1.772,0.153),stripe,Vector3(0,0,PI/4))
	return _finish()

static func _chest(f: String, team: Color, heavy: bool) -> Mesh:
	var stripe = M._detail_finish(M.mat(team.darkened(0.24),0.0,0.83),"fabric")
	var seam = M._detail_finish(M.mat(team.darkened(0.35),0.0,0.82),"fabric")
	var rim = M.mat(Color("#ffe4ad") if f != "west" else Color("#e3f8ff"),0.15,0.55)
	var dark = M.mat(Color("#282939"),0.1,0.7)
	match f:
		"west":
			M._bc(0.08,0.14,0.092,Vector3(0,1.49,0),dark)
			for s in [-1,1]:
				var turn := Vector3(0,s*0.28,s*0.48)
				M._bb(Vector3(0.132,0.053,0.022),Vector3(s*0.056,1.36,0.206),stripe,turn)
				M._bb(Vector3(0.132,0.014,0.022),Vector3(s*0.056,1.324,0.206),rim,turn)
				M._bb(Vector3(0.048,0.29,0.032),Vector3(s*0.084,1.335,-0.221),stripe)
		"red":
			M._bc(0.091,0.167,0.108,Vector3(0,1.493,0),seam,Vector3(0.15,0,0.11))
			M._bc(0.158,0.169,0.025,Vector3(0,1.46,0),seam,Vector3(0.15,0,0.11))
			var roll := Vector3(0,1.446,-0.211)
			M._bc(0.083,0.083,0.46,roll,M.mat(Color("#918160")),Vector3(0,0,PI/2))
			for s in [-1,1]:
				M._bc(0.087,0.087,0.045,roll+Vector3(s*0.145,0,0),dark,Vector3(0,0,PI/2))
			M._bc(0.06,0.06,0.462,roll,seam,Vector3(0,0,PI/2))
			M._bb(Vector3(0.093,0.144,0.021),Vector3(-0.091,1.421,0.216),stripe,Vector3(-0.31,0,0.28))
			M._bb(Vector3(0.09,0.121,0.018),Vector3(-0.115,1.30,0.238),stripe,Vector3(0.03,0,0.08))
			M._bb(Vector3(0.092,0.019,0.022),Vector3(-0.117,1.266,0.237),rim,Vector3(0.03,0,0.08))
		"shadow":
			M._bc(0.087,0.16,0.121,Vector3(0,1.497,0),dark,Vector3(0.19,0,-0.18))
			M._bc(0.147,0.172,0.032,Vector3(0,1.466,0),stripe,Vector3(0.19,0,-0.18))
			for s in [-1,1]:
				var at := Vector3(s*0.089,1.285+s*0.034,-0.254)
				M._bb(Vector3(0.145,0.45,0.029),at,stripe,Vector3(0.25,0,s*0.21))
				M._bb(Vector3(0.147,0.072,0.032),at-Vector3(-s*0.03,0.14,0.036),dark,Vector3(0.25,0,s*0.21))
	for i in (2 if heavy else 1):
		M._bb(Vector3(0.086,0.021,0.012),Vector3(0,1.36-i*0.044,-0.233),rim)
	return _finish()
