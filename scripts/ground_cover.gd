extends RefCounted
## Nur beim grafischen Kartenaufbau. Kein Zugriff auf den Zufall oder
## die Wegkosten der Partie. Gruppen außerhalb der Nahsicht ausblenden.
const Vegetation = preload("res://scripts/vegetation.gd")
const Paths = preload("res://scripts/field_paths.gd")
const MAX_STONES := 13500
const MAX_LITTER := 3400
var rng := RandomNumberGenerator.new()
var paths: Paths
var snow_y := 999.0
var stones := 0
var litter := 0

func build(t,starts: Array,depots: Array) -> void:
	var clock := Time.get_ticks_msec()
	rng.seed = t.seed_used+20023
	snow_y = preload("res://scripts/biome.gd").of(t).get("snow_y",999.0)
	paths = Paths.new(t,starts,depots)
	var stone_groups := _scree(t)
	var leaf_groups := _leaves(t)
	var mask := paths.texture()
	t.mat.set_shader_parameter("ground_detail",mask)
	for m in t.ground_materials:
		m.set_shader_parameter("ground_detail",mask)
	t.ground_materials.clear()
	t.talus_sites.clear()
	_emit(t,stone_groups,_shard(),false,72.0)
	_emit(t,leaf_groups,_litter_mesh(),true,44.0)
	if OS.get_cmdline_user_args().has("--rock-check"):
		print("BODENDECKE Wege ",paths.links," Länge ",roundi(paths.length)," Steine ",stones," Streu ",litter," ms ",Time.get_ticks_msec()-clock)

func _emit(t,groups: Dictionary,mesh: ArrayMesh,organic: bool,distance: float) -> void:
	if groups.is_empty():
		return
	mesh.resource_name = "ForestLitter" if organic else "Scree"
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground_cover.gdshader")
	mat.set_shader_parameter("organic",organic)
	for key in ["fog_tex","occ_tex","ground_scars","crater_shape","coarse_samples","stone_tex","slate_tex"]:
		mat.set_shader_parameter(key,t.mat.get_shader_parameter(key))
	t.battle.ruts.bind(mat)
	t.furrows.shown.bind(mat)
	Vegetation._emit_chunks(t,groups,mesh,mat,distance)

func _shuffle(items: Array) -> void:
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var temp = items[i]
		items[i] = items[j]
		items[j] = temp

func _free(t,p: Vector3) -> bool:
	return p.y>0.08 and p.y<snow_y and maxf(absf(p.x),absf(p.z))<Game.HALF-10.0 \
		and not Game.on_road(p) and paths.clear_of_path(p) and not Vegetation._in_flat(p.x,p.z,t.flat_list)

func _place(groups: Dictionary,p: Vector3,scale: Vector3,col: Color) -> void:
	var key := Vector2i(floori(p.x/42.0),floori(p.z/42.0))
	if not groups.has(key):
		groups[key] = []
	var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(scale)
	groups[key].append([Transform3D(basis,p),col])

func _scree(t) -> Dictionary:
	var tint := Color(0.255,0.225,0.186)
	match t.spec.get("biome",""):
		"ashland","steppe": tint = Color(0.37,0.175,0.086)
		"boreal","highland","alpine": tint = Color(0.202,0.205,0.211)
		"volcanic": tint = Color(0.088,0.073,0.066)
		"coast","tropical": tint = Color(0.32,0.286,0.217)
	var groups := {}
	var used := {}
	var sites: Array = t.talus_sites
	_shuffle(sites)
	for k in sites:
		if stones>=MAX_STONES:
			break
		var p := Vector3(k%t.N-Game.HALF,t.heights[k],k/t.N-Game.HALF)
		if not _free(t,p):
			continue
		var key := Vector2i(floori(p.x/2.5),floori(p.z/2.5))
		if used.has(key):
			continue
		used[key] = true
		var n: Vector3 = t.normal_at(p.x,p.z)
		var down := Vector3(n.x,0,n.z).normalized()
		var across := Vector3(-down.z,0,down.x)
		paths.stain(p,2.1,2,0.82)
		var tone := tint.lerp(Color(0.31,0.278,0.209),rng.randf()*0.32)
		for i in 27:
			if stones>=MAX_STONES:
				break
			var d := rng.randf_range(-0.88,2.1)
			var pt := p+down*d+across*rng.randf_range(-1.0,1.0)*(1.05+0.42*d)
			pt.y = t.height_at(pt.x,pt.z)
			if not _free(t,pt) or t.normal_at(pt.x,pt.z).y<0.79:
				continue
			var r := rng.randf_range(0.065,0.25) if i>=5 else rng.randf_range(0.23,0.61)
			r *= 1.0-0.44*smoothstep(-0.5,2.0,d)
			var c := tone*rng.randf_range(0.46,1.42)
			_place(groups,pt,Vector3(1.0,rng.randf_range(0.41,0.77),rng.randf_range(0.54,1.11))*r,c)
			if r>0.16:
				paths.stain(pt,r*1.65,3,0.91)
			stones += 1
	return groups

func _leaves(t) -> Dictionary:
	var groups := {}
	var tropical: bool = t.spec.get("biome")=="tropical"
	# Frische Bruchstellen sammeln Rinde und Zweige. Platz für den
	# übrigen Wald lassen, auch auf Karten mit sehr viel Totholz.
	for node in t.get_children():
		if not node is MultiMeshInstance3D or litter>=MAX_LITTER/4:
			continue
		var mm: MultiMesh = node.multimesh
		if mm.mesh.resource_name not in ["RootStock","Windfall"]:
			continue
		for i in mm.instance_count:
			var p := mm.get_instance_transform(i).origin
			if _free(t,p):
				paths.stain(p,1.14,3,0.84)
				_scatter(t,groups,p,tropical,4,0.56,1.42)
	var cells := Vegetation.tree_slots.keys()
	_shuffle(cells)
	for cell in cells:
		if litter>=MAX_LITTER:
			break
		var p: Vector3 = Vegetation.tree_slots[cell][0][2].origin
		if not _free(t,p):
			continue
		paths.stain(p,1.25,3,0.62)
		_scatter(t,groups,p,tropical,3,0.85,3.05)
	return groups

func _scatter(t,groups: Dictionary,p: Vector3,tropical: bool,count: int,inner: float,outer: float) -> void:
	var yaw := rng.randf()*TAU
	for i in count:
		if litter>=MAX_LITTER:
			break
		var angle := yaw+i*TAU/count
		var pt := p+Vector3(cos(angle),0,sin(angle))*rng.randf_range(inner,outer)
		pt.y = t.height_at(pt.x,pt.z)
		if not _free(t,pt) or t.normal_at(pt.x,pt.z).y<0.88:
			continue
		var s := rng.randf_range(0.78,1.25)
		var hue := Color(0.25,0.113,0.025).lerp(Color(0.48,0.29,0.076),rng.randf())
		if tropical or i==1:
			hue = hue.lerp(Color(0.11,0.164,0.038),0.73)
		_place(groups,pt,Vector3(s,s,s*(1.24 if tropical else 0.88)),hue)
		litter += 1

func _triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tone: float,stone := false) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.y<0.0:
		n = -n
	for v in ([a,b,c] if (c-a).cross(b-a).y>0.0 else [a,c,b]):
		var smooth := Vector3(v.x,v.y*1.35,v.z).normalized() if stone else n
		st.set_normal(smooth.lerp(n,0.28).normalized())
		st.set_color(Color(tone,tone,tone))
		st.add_vertex(v)

func _shard() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := [Vector3(-0.93,0,-0.17),Vector3(-0.57,0,-0.69),Vector3(-0.27,0,-0.76),Vector3(0.6,0,-0.58),
		Vector3(1,0,0.03),Vector3(0.85,0,0.46),Vector3(0.32,0,0.78),Vector3(-0.64,0,0.56)]
	var edge := []
	var top := []
	for p in hull:
		edge.append(p*0.94+Vector3(0.0,rng.randf_range(0.16,0.37),0.0))
		top.append(p*0.65+Vector3(-0.07,rng.randf_range(0.52,0.78),0.05))
	for i in hull.size():
		var j := (i+1)%hull.size()
		var a: Vector3 = hull[i]-Vector3.UP*0.22
		var b: Vector3 = hull[j]-Vector3.UP*0.22
		_triangle(st,a,b,edge[i],0.68,true)
		_triangle(st,edge[i],b,edge[j],0.72,true)
		_triangle(st,edge[i],edge[j],top[i],0.86,true)
		_triangle(st,top[i],edge[j],top[j],0.90,true)
		_triangle(st,top[i],top[j],Vector3(-0.08,0.79,0.19),1.0,true)
	return st.commit()

func _litter_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var angle := rng.randf()*TAU
		var a := Vector3(rng.randf_range(-0.72,0.72),0.016,rng.randf_range(-0.61,0.61))
		var d := Vector3(sin(angle),0,cos(angle))*rng.randf_range(0.085,0.23)
		var w := Vector3(-d.z,0,d.x)*rng.randf_range(0.14,0.31)
		var tip := a+d+Vector3.UP*rng.randf_range(0.0,0.043)
		var mid := a+d*0.47+Vector3.UP*0.016
		var tone := rng.randf_range(0.35,1.0)
		for sign_ in [-1,1]:
			var edge: Vector3 = a+d*0.51+w*sign_
			_triangle(st,a,edge,mid,tone)
			_triangle(st,mid,edge,tip,tone*0.88)
	for i in 2:
		var a := Vector3(-0.46,0.017,rng.randf_range(-0.42,0.42))
		var b := a+Vector3(0.39,0.024,rng.randf_range(-0.21,0.25))
		var c := b+Vector3(0.34,-0.021,rng.randf_range(-0.26,0.26))
		var w := Vector3(0,0,0.016)
		_triangle(st,a-w,a+w,b+w,0.22)
		_triangle(st,a-w,b+w,b-w,0.34)
		_triangle(st,b-w,b+w,c,0.26)
		_triangle(st,b,b+w,b+Vector3(0.1,0.034,0.16),0.18)
	return st.commit()
