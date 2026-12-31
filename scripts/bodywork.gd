extends RefCounted
## Profile in Modellkoordinaten. Pro Variante ein gemeinsames Netz mit Vertexfarben.
static var meshes := {}
static var finishes := {}
var vehicle_edges := false
var pane_uv := {}
var st := SurfaceTool.new()
const TRIM := Color("#34383c")
const ALLOY := Color("#9a9990")
const GLASS := Color("#233c4b")
const WOOD := Color("#6a4630")
const PAINT := {"west": Color("#555f68"), "red": Color("#706a53"), "shadow": Color("#795235")}

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.is_zero_approx():
		return
	var reverse := normal.dot(a-inside) < 0
	st.set_normal(-normal if reverse else normal)
	st.set_uv(Vector2.ZERO)
	if color == GLASS:
		# Heller Himmel oben, dunkle Armatur unten, ohne zusätzliche Oberfläche.
		for point: Vector3 in [a,c if reverse else b,b if reverse else c]:
			st.set_uv(pane_uv[point])
			st.set_color(Color("#14252d").lerp(Color("#63889a"),clampf(0.48+point.y-inside.y,0,1)))
			st.add_vertex(point)
		return
	st.set_color(color)
	st.add_vertex(a)
	st.add_vertex(c if reverse else b)
	st.add_vertex(b if reverse else c)

# Zwei achteckige Querschnitte, versetzte Oberkante für geneigte Flächen.
func _solid(p: Vector3, size: Vector3, color: Color, cut := 0.0, taper := 1.0, shift := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var x := size.x*0.5
	var z := size.z*0.5
	var k := minf(cut, minf(x,z)*0.95)
	var basis := Basis.from_euler(rot)
	var h := basis.y*size.y*0.5
	var lower := PackedVector3Array()
	var upper := PackedVector3Array()
	for v in [Vector3(-x+k,0,-z),Vector3(x-k,0,-z),Vector3(x,0,-z+k),Vector3(x,0,z-k),
			Vector3(x-k,0,z),Vector3(-x+k,0,z),Vector3(-x,0,z-k),Vector3(-x,0,-z+k)]:
		if k == 0 and lower.has(p-h+basis*v):
			continue
		lower.append(p-h+basis*v)
		upper.append(p+h+basis*v*taper+shift)
	if color==GLASS:
		# UV.x ab 1 markiert Glas. Normierte Koordinaten folgen auch geneigten Scheiben.
		pane_uv.clear()
		for i in lower.size():
			var v := basis.inverse()*(lower[i]-p)
			var u := 1.5+0.5*(v.x/x if x>z else v.z/z)
			pane_uv[lower[i]] = Vector2(u,0)
			pane_uv[upper[i]] = Vector2(u,1)
	var inside := p+shift*0.5
	var lip := PackedVector3Array()
	if vehicle_edges and cut>=0.08 and color!=GLASS:
		var depth := minf(0.035,minf(minf(x,z)*0.23,size.y*0.27))
		for i in upper.size():
			lip.append(upper[i].lerp(lower[i],depth/size.y))
			var v := basis.inverse()*(upper[i]-p-h-shift)
			upper[i] -= basis*Vector3(v.x*depth/(x*taper),0,v.z*depth/(z*taper))
	var edge := upper if lip.is_empty() else lip
	for i in lower.size():
		var j := (i+1)%lower.size()
		_tri(lower[i],lower[j],edge[j],inside,color)
		_tri(lower[i],edge[j],edge[i],inside,color)
		if not lip.is_empty():
			var rim := color.lightened(0.065)
			_tri(lip[i],lip[j],upper[j],inside,rim)
			_tri(lip[i],upper[j],upper[i],inside,rim)
		if i > 0 and j != 0:
			_tri(lower[0],lower[i],lower[j],inside,color)
			_tri(upper[0],upper[i],upper[j],inside,color)

func _beam(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var dir := (b-a).normalized()
	var axis := Vector3.RIGHT if absf(dir.y)>0.99 else Vector3.UP
	_solid((a+b)*0.5,Vector3(width,width,a.distance_to(b)),color,0,1,Vector3.ZERO,Basis.looking_at(dir,axis).get_euler())

func _mount(parent: Node3D, key: String, label: String, offset := Transform3D.IDENTITY) -> void:
	if not meshes.has(key):
		var kind := "concrete" if label=="Plinth" or key=="red/crown" else ("timber" if key=="shadow/crown" else "metal")
		if key.begins_with("uniform/"):
			kind = "fabric"
		if not finishes.has(kind):
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://shaders/weathered.gdshader")
			finish.set_shader_parameter("metal",kind=="metal")
			finish.set_shader_parameter("cloth",kind=="fabric")
			preload("res://scripts/art_surfaces.gd").apply_shader(finish,kind)
			finishes[kind] = finish
		st.index()
		st.set_material(finishes[kind])
		meshes[key] = st.commit()
	var part := MeshInstance3D.new()
	part.mesh = meshes[key]
	part.name = label
	part.transform = offset
	parent.add_child(part)

func shell(parent: Node3D, size: Vector3, center: Vector3, material: Material, cut: float, taper: float) -> void:
	var key := "shell/%s/%s/%s" % [size,cut,taper]
	if not meshes.has(key):
		_solid(Vector3.ZERO,size,Color.WHITE,cut,taper)
		st.index()
		meshes[key] = st.commit()
	preload("res://scripts/models.gd")._mi(parent,meshes[key],center,material,Vector3.ZERO)

func vehicle(out: Dictionary, faction: String, model: String) -> void:
	vehicle_edges = true
	var key := faction+"/"+model
	if not meshes.has(key):
		if model == "truck":
			_cab(faction)
		else:
			_deck(faction,model)
	var parent: Node3D = out.get("chassis",out.root)
	_mount(parent,key,"Bodywork",preload("res://scripts/models.gd")._rel(parent,out.root).affine_inverse())
	if model in preload("res://scripts/squad_support.gd").TANKS:
		out.glacis = parent.get_child(-1)
	if model!="truck":
		load("res://scripts/armor_joints.gd").new().glacis(out,faction,model)
	if model == "truck":
		# Die importierten Scheinwerfer überstrahlen bei Tageslicht den ganzen Kühler.
		for part in out.root.find_children("*","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				var src := part.get_active_material(i) as BaseMaterial3D
				if src == null or not src.emission_enabled:
					continue
				if not finishes.has(src):
					var lamp := src.duplicate() as BaseMaterial3D
					lamp.emission_energy_multiplier = minf(0.85, src.emission_energy_multiplier)
					finishes[src] = lamp
				part.set_surface_override_material(i, finishes[src])

func _arch(hub: Vector3, side: float, radius: float, paint: Color) -> void:
	# Durchgehender Blechbogen mit umgelegtem Rand und dunkler Innenfläche.
	var profile := [Vector2(-0.37,0.04),Vector2(-0.04,0.04),Vector2(0.018,-0.015),
		Vector2(0.018,-0.09),Vector2(-0.37,-0.09)]
	var prev := PackedVector3Array()
	for i in 9:
		var a := (i-4)*0.30625
		var radial := Vector3(0,cos(a),sin(a))
		var ring := PackedVector3Array()
		for v in profile:
			ring.append(hub+Vector3.RIGHT*side*v.x+radial*(radius+v.y))
		if i>0:
			var inside := (prev[0]+prev[3]+ring[0]+ring[3])*0.25
			for k in profile.size():
				var j := (k+1)%profile.size()
				var tint := paint if k==0 else (paint.lightened(0.21) if k==1 else TRIM)
				_tri(prev[k],prev[j],ring[j],inside,tint)
				_tri(prev[k],ring[j],ring[k],inside,tint)
			if i==1 or i==8:
				var cap := prev if i==1 else ring
				for k in range(1,4):
					_tri(cap[0],cap[k],cap[k+1],inside,TRIM)
		prev = ring

func utility(root: Node3D, faction: String, model: String) -> void:
	vehicle_edges = true
	var key := faction+"/utility/"+model
	if not meshes.has(key):
		var pickup := model.begins_with("technical")
		var long_body := model=="scud"
		var west := model=="rocketlauncher"
		var w := 0.85 if pickup else (1.05 if long_body else (1.0 if west else 0.95))
		var front := 1.27 if pickup else (3.11 if long_body else (2.31 if west else 2.17))
		var top := 1.78 if pickup else (2.38 if long_body else (2.18 if west else 2.10))
		var bottom := 1.34 if pickup else top-0.62
		var back := front-(1.29 if pickup else (1.4 if long_body else 1.2))
		var trim: Color = PAINT[faction]
		var slope := atan(0.31)
		var center := (bottom+top)*0.5
		var glass := Vector3(0,center,front+0.055-(center-bottom)*0.31)
		_solid(glass,Vector3(1.88*w,(top-bottom)*1.02,0.048),GLASS,0,1,Vector3.ZERO,Vector3(-slope,0,0))
		var span := Vector3(0,(top-bottom)*0.5,-(top-bottom)*0.155)
		for offset in [-0.94,0.0,0.94]:
			var mid := glass+Vector3(offset*w,0,0.034)
			_beam(mid-span,mid+span,0.044 if offset==0 else 0.068,TRIM)
		for end in [-1,1]:
			_solid(glass+span*end,Vector3(1.94*w,0.059,0.093),trim)
		_solid(Vector3(0,top+0.065,(front+back)/2-0.084),Vector3(2*w+0.06,0.092,front-back-0.02),trim,0.091,0.94)
		var nose := 2.11 if pickup else front+0.053
		for i in 5:
			_solid(Vector3(0,bottom-0.14-i*0.06,nose),Vector3(w*1.22,0.039,0.076),TRIM)
		for sign_x in [-1,1]:
			var x: float = sign_x*w
			var foot := glass+Vector3(sign_x*w*0.62,0,0.06)-span*0.84
			var arm := foot+Vector3(-sign_x*w*0.17,0.082,-0.021)
			var blade := Vector3(0.26,0.038,-0.012)
			_beam(foot,arm,0.021,TRIM)
			_beam(arm-blade,arm+blade,0.023,TRIM)
			var pane := Vector3(x,center,(front+back)/2)
			_solid(pane,Vector3(0.038,top-bottom-0.075,front-back-0.25),GLASS,0,0.88,Vector3(-x*0.042,0,-0.098))
			_beam(Vector3(x,top,back+0.39),Vector3(x,bottom,back+0.39),0.052,trim)
			_solid(pane+Vector3(0,bottom-center-0.122,-0.3),Vector3(0.086,0.05,0.18),TRIM)
			_beam(Vector3(x,top-0.12,front-0.24),Vector3(x*1.23,top-0.19,front-0.2),0.035,TRIM)
			_solid(Vector3(x*1.23,top-0.27,front-0.2),Vector3(0.124,0.235,0.081),TRIM,0.024)
			_solid(Vector3(x,0.69,(front+back)/2-0.56),Vector3(0.29,0.072,0.63),TRIM,0.028)
			var radius := 0.4 if pickup else (0.55 if long_body else (0.52 if west else 0.5))
			var axle := 1.3 if pickup else (2.4 if long_body else (1.4 if west else 1.5))
			_arch(Vector3(sign_x*(1.18 if pickup else (1.28 if long_body else 1.23)),radius,axle),sign_x,radius+0.121,trim)
	_mount(root,key,"Cabin")

func tractor(root: Node3D) -> void:
	vehicle_edges = true
	if not meshes.has("tractor"):
		var paint := Color("#b18940")
		_solid(Vector3(0,2.09,0.054),Vector3(1.18,0.64,0.05),GLASS)
		for side in [-1,1]:
			var x: float = side*0.68
			_solid(Vector3(x,2.095,-0.6),Vector3(0.035,0.61,0.89),GLASS)
			_solid(Vector3(x,2.09,-0.84),Vector3(0.07,0.67,0.045),TRIM)
			_solid(Vector3(x,1.68,-0.34),Vector3(0.074,0.061,0.21),TRIM)
			_solid(Vector3(x,1.51,0.85),Vector3(0.054,0.345,0.84),TRIM)
			for i in 9:
				_solid(Vector3(x*1.05,1.51,0.51+i*0.091),Vector3(0.036,0.31,0.038),paint)
			_beam(Vector3(x,2.44,0),Vector3(x*1.34,2.4,0.18),0.034,TRIM)
			_solid(Vector3(x*1.34,2.33,0.18),Vector3(0.13,0.22,0.055),TRIM,0.026)
			for i in 2:
				_solid(Vector3(side*(0.81+i*0.13),1.35-i*0.11,-0.56),Vector3(0.24,0.06,0.74),paint)
		for i in 12:
			_solid(Vector3((i-5.5)*0.212,0.32,2.321),Vector3(0.047,0.047,0.049),ALLOY)
	_mount(root,"tractor","Cabin")

func _cab(f: String) -> void:
	var west := f == "west"
	var red := f == "red"
	var paint: Color = Color("#758792") if west else (Color("#52533c") if red else Color("#79422c"))
	var stripe: Color = {"west":Color("#215481"),"red":Color("#982d23"),"shadow":Color("#d79130")}[f]
	var front := 2.49 if west else (1.99 if red else 1.79)
	var top := 2.41 if west else (2.52 if red else 2.28)
	var sill := 1.59 if west else 1.88
	var rake := 0.49 if west else 0.15
	var w := 2.05 if f != "shadow" else 1.94
	var back := 0.58 if west else 0.25
	var depth := front-back
	var center := Vector3(0,(top+sill)*0.5,front-depth*0.5)
	_solid(center,Vector3(w,top-sill,depth),TRIM,0.14,0.97,Vector3(0,0,-rake))
	var slope := atan2(rake+depth*0.015,top-sill)
	var pane := Vector3(0,center.y,front-rake*0.5-depth*0.0075+0.014)
	_solid(pane,Vector3(w-0.34,(top-sill-0.08)/cos(slope),0.035),GLASS,0,1,Vector3.ZERO,Vector3(-slope,0,0))
	if not west:
		_beam(Vector3(0,sill,front+0.04),Vector3(0,top,front-rake+0.02),0.052,paint)
	_solid(Vector3(0,top+0.065,center.z-rake*0.45),Vector3(w+0.14,0.15,depth-rake+0.36),paint,0.19,0.91)
	for sign_x in [-1.0,1.0]:
		var x: float = sign_x*w*0.5
		# Wischer mit geneigtem Blatt und Sonnenblende
		var foot := Vector3(sign_x*0.58,sill+0.045,front+0.056)
		var joint := Vector3(sign_x*0.38,sill+0.146,front+0.067-tan(slope)*0.146)
		_beam(foot,joint,0.028,TRIM)
		var blade := Vector3(0.27,0.052,-tan(slope)*0.052)
		_beam(joint-blade,joint+blade,0.026,Color("#101a21"))
		_solid(Vector3(x*1.052,sill-0.29,center.z-0.12),Vector3(0.032,0.16,1.07),stripe)
		for j in 3:
			_solid(Vector3(x*1.073,sill-0.29,center.z+0.04-0.12*j),Vector3(0.021,0.14,0.052),Color("#ded4af"),0,1,Vector3(0,0,0.07))
		# Radläufe mit abgesetzter Gummilippe und Schmutzfängern
		var axles := [1.5,-1.0,-2.1] if west else ([2.0,-0.55,-1.95] if red else [1.45,-1.55])
		for axle in axles:
			var radius := 0.585 if west else 0.72
			var hub := Vector3(sign_x*(1.19 if west else 1.305),0.48 if west else 0.59,axle)
			_arch(hub,sign_x,radius+0.068,paint)
			_solid(hub+Vector3(-sign_x*0.18,0,-radius),Vector3(0.45,0.58,0.052),TRIM)
		if west:
			for z in [-0.08,-3.16]:
				_solid(Vector3(sign_x*1.072,1.98,z),Vector3(0.12,1.75,0.095),TRIM,0.025)
			_solid(Vector3(sign_x*1.1,1.52,-1.59),Vector3(0.052,0.18,3.11),stripe)
			for j in 3:
				_solid(Vector3(sign_x*1.113,1.93,-0.58-j*0.24),Vector3(0.048,0.88,0.146),stripe,0,1,Vector3(0,0,-0.39))
		elif red:
			for j in 5:
				var z := -0.14-j*0.67
				_beam(Vector3(sign_x*1.045,1.42,z),Vector3(sign_x*1.045,2.57,z),0.047,TRIM)
				_beam(Vector3(sign_x*1.045,2.57,z),Vector3(sign_x*0.83,2.79,z),0.047,TRIM)
				if sign_x>0:
					_beam(Vector3(-0.83,2.79,z),Vector3(0.83,2.79,z),0.047,TRIM)
				_solid(Vector3(sign_x*1.056,1.69,z),Vector3(0.046,0.11,0.094),ALLOY)
		else:
			_beam(Vector3(x,top+0.13,0.32),Vector3(x,1.48,-1.78),0.087,TRIM)
			_beam(Vector3(x,top+0.13,0.32),Vector3(x*0.65,top+0.25,0.46),0.081,TRIM)
			for j in 5:
				_solid(Vector3(x*0.63,top+0.21,0.46+j*0.28),Vector3(0.085,0.09,0.11),TRIM)
			_beam(Vector3(x*0.65,top+0.3,0.34),Vector3(x*0.65,top+0.3,1.7),0.074,ALLOY)
		_beam(Vector3(x,sill,front-0.16),Vector3(x*0.98,top,front-rake-0.16),0.076,paint)
		_beam(Vector3(x,sill,back+0.29),Vector3(x,top,back+0.29),0.085,paint)
		_beam(Vector3(x,sill,back+0.11),Vector3(x,sill,front-0.16),0.062,paint)
		_solid(Vector3(x,center.y,center.z-rake*0.2),Vector3(0.032,top-sill-0.11,depth-0.46-rake*0.6),GLASS,0,1,Vector3(0,0,-rake*0.45))
		_solid(Vector3(x,sill-0.26,center.z-0.12),Vector3(0.085,0.53,1.06),paint,0.035)
		_solid(Vector3(x*1.055,sill-0.11,center.z-0.45),Vector3(0.06,0.054,0.22),TRIM)
		_beam(Vector3(x,top-0.08,front-rake-0.15),Vector3(x*1.25,top-0.14,front-rake),0.052,TRIM)
		_solid(Vector3(x*1.25,top-0.26,front-rake),Vector3(0.145,0.29,0.105),TRIM,0.04)
		_solid(Vector3(x,0.95,center.z-0.17),Vector3(0.26,0.08,0.86),ALLOY)
		for z in [-0.43,0.10]:
			_beam(Vector3(x,0.95,center.z+z),Vector3(x*0.9,sill-0.44,center.z+z),0.07,TRIM)
	var nose := 2.53 if west else (3.57 if red else 2.86)
	_solid(Vector3(0,top+0.045,front-rake+0.046),Vector3(w+0.08,0.102,0.31),paint,0.08,0.93)
	for j in 5:
		_solid(Vector3((j-2)*0.34,top+0.123,front-rake+0.11),Vector3(0.135,0.056,0.083),Color("#e79935"))
	if not red:
		for j in 3:
			_beam(Vector3(-0.78,top+0.26,0.52+j*0.44),Vector3(0.78,top+0.26,0.52+j*0.44),0.065,TRIM)
	if west:
		_solid(Vector3(0,top+0.15,0.91),Vector3(1.92,0.35,1.02),paint,0.14,0.88,Vector3(0,0,-0.27))
		for j in 4:
			_solid(Vector3(0,2.9,-0.72-j*0.68),Vector3(1.88,0.06,0.57),Color("#344b63"),0.07)
	elif red:
		for j in 7:
			_solid(Vector3(0,1.945,2.26+0.107*j),Vector3(0.78,0.05,0.06),TRIM)
	var y := 1.32 if west else 1.44
	# Stoßfänger mit abgewinkelten Enden, eingelassenem Tritt und Reflektoren.
	var bar := Vector3(0,0.79 if west else 0.89,nose+0.13)
	_solid(bar,Vector3(2.18,0.36,0.31),paint.darkened(0.24),0.14,0.97)
	_solid(bar+Vector3(0,0.015,0.16),Vector3(0.82,0.13,0.028),TRIM)
	for s in [-1,1]:
		_solid(bar+Vector3(s*0.81,0.035,0.16),Vector3(0.22,0.07,0.026),Color("#d79848"))
		_solid(bar+Vector3(s*0.56,0.0,0.1),Vector3(0.105,0.3,0.21),TRIM)
	_solid(Vector3(0,y,nose),Vector3(1.11,0.5,0.12),TRIM,0.05)
	for i in 6:
		var vertical := red
		_solid(Vector3((i-2.5)*0.166 if vertical else 0,y if vertical else y+(i-2.5)*0.068,nose+0.072),
			Vector3(0.05,0.42,0.04) if vertical else Vector3(1,0.024,0.04),ALLOY if f!="shadow" else PAINT[f])

func _hull(f: String, model: String, scale: float, y: float) -> void:
	# Längsschnitte von Heck bis Bug. Bei importierten Modellen bleibt der
	# untere Teil mit den beweglichen Laufwerken im Originalnetz.
	var full := model in ["scorpion","laser_tank","flame_tank"]
	var rounded := f=="red"
	var stations := [
		Vector4(-2.12,0.82,-0.16,0.19), Vector4(-1.90,1.03,0.02,0.16),
		Vector4(-1.37,1.09,0.065,0.14),Vector4(0.94,1.08,0.03,0.12),
		Vector4(1.31,1.07,0.09,0.14),Vector4(1.56,1.04,0.075,0.15),
		Vector4(1.92,0.99,-0.035,0.17),Vector4(2.21,0.92,-0.178,0.18),
		Vector4(2.39,0.79,-0.27,0.12)]
	var prev := PackedVector3Array()
	var color: Color = PAINT[f]
	for i in range(0 if full else 3,stations.size()):
		var station: Vector4 = stations[i]
		var z := station.x*scale
		var w := station.y*scale*(0.87 if f=="west" else 1.0)
		var top := y+station.z
		var bottom := y-(0.73 if full else 0.55)+smoothstep(1.72,2.4,absf(station.x))*0.19
		var bevel := minf(station.w,(top-bottom)*0.4)
		var ring := PackedVector3Array()
		for side in [-1.0,1.0]:
			var edge := [Vector3(0,bottom,z),Vector3(side*w*0.83,bottom,z),
				Vector3(side*w,bottom+bevel,z),Vector3(side*w,top-bevel,z)]
			var steps := 6 if rounded else 3
			for step in range(1,steps+1):
				var a := step*PI*0.5/steps
				edge.append(Vector3(side*(w-bevel+bevel*cos(a)),top-bevel+bevel*sin(a),z))
			if side>0:
				edge.reverse()
				edge.pop_back()
			ring.append_array(PackedVector3Array(edge))
		ring.insert(1+ring.size()/2,Vector3(0,top+(0.044 if rounded else 0.023),z))
		if not prev.is_empty():
			var inside := Vector3(0,(top+bottom)*0.5,(z+prev[0].z)*0.5)
			for k in ring.size():
				var j := (k+1)%ring.size()
				var shade := color.darkened(0.24) if minf(ring[k].y,ring[j].y)<bottom+0.02 else color
				_tri(prev[k],prev[j],ring[j],inside,shade)
				_tri(prev[k],ring[j],ring[k],inside,shade)
			if i==(1 if full else 4) or i==stations.size()-1:
				var cap := ring if i==stations.size()-1 else prev
				var center := Vector3(0,(cap[0].y+cap[cap.size()/2].y)*0.5,cap[0].z)
				for k in cap.size():
					_tri(center,cap[k],cap[(k+1)%cap.size()],inside,color.darkened(0.16))
		prev = ring

func _deck(f: String, model: String) -> void:
	var west := f=="west"
	var heavy := model=="heavy_tank"
	var scale := 0.82 if model=="scorpion" else (1.15 if heavy else 1.0)
	var y := 1.57 if heavy else (1.19 if model=="tank" else 1.27)
	var paint: Color = PAINT[f]
	var reach := 2.30 if west else 2.36
	_hull(f,model,scale,y)
	for side in [-1.0,1.0]:
		var x: float = side*scale
		var shoulder := Vector3(x*1.21,y-0.105,(1.33 if west else 1.53)*scale)
		_solid(shoulder-Vector3.UP*0.068,Vector3(0.63*scale,0.356,1.15*scale),paint,0.13,0.85,Vector3(0,0,-0.08))
		_solid(shoulder+Vector3(0,0.12,0),Vector3(0.39*scale,0.035,0.76*scale),TRIM,0.06)
		var fins := 7 if west else (5 if f=="red" else 4)
		for i in fins:
			var z := ((i+0.5)/fins-0.5)*0.71*scale
			_solid(shoulder+Vector3(0,0.15,z),Vector3(0.36*scale,0.045,0.052),paint.lightened(0.15),0,1,Vector3.ZERO,Vector3(0.36,0,0))
		var rail: float = (0.54 if west else 0.69)*x
		_beam(Vector3(rail,y+0.055,1.43*scale),Vector3(rail,y+0.055,(reach-0.43)*scale),0.046,TRIM)
		var lip := Vector3(x*1.21,y-0.28,scale*(2.05 if west else 2.23))
		_solid(lip,Vector3(0.69*scale,0.13,0.58*scale),paint,0.095,0.96,Vector3.ZERO,Vector3(0.33,0,0))
		_solid(lip+Vector3(0,-0.235,0.24*scale),Vector3(0.61*scale,0.33,0.05),TRIM,0.016,1.08,Vector3(0,0,-0.05))
		for j in [-1,1]:
			_solid(lip+Vector3(j*0.205*scale,-0.053,0.284*scale),Vector3(0.066,0.085,0.051),ALLOY)

func building(root: Node3D, d: Dictionary) -> void:
	var f: String = d.faction
	var half := float(d.size)
	var key := "base/%s/%s/%s" % [f,half,d.role=="dock"]
	if not meshes.has(key):
		_foundation(f,half,d.role=="dock")
	_mount(root,key,"Plinth")
	if d.role not in ["hq","factory"]:
		return
	key = f+"/crown" if d.role=="hq" else f+"/factory"
	if not meshes.has(key):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if d.role=="factory":
			_factory(f)
		else:
			match f:
				"west": _gallery()
				"red": _cornices()
				"shadow": _lookout()
	_mount(root,key,"Crown")

func _factory(f: String) -> void:
	if f=="red":
		# Die fünf Shedfenster bis zur Hallendecke abstützen.
		for i in 5:
			var ridge := Vector3(-0.4,4.87,1.5-i*1.16)
			_solid(ridge,Vector3(7.28,0.11,0.15),TRIM)
			for j in 7:
				var p := ridge+Vector3((j-3)*1.17,0,0)
				_beam(p,p-Vector3.UP*1.16,0.085,TRIM)
				_beam(p,p+Vector3(0,-0.65,1),0.085,ALLOY)
	elif f=="shadow":
		for z in [-3.12,2.15]:
			var y: float = 3.17-(z+0.3)*0.14
			_solid(Vector3(-1,y,z),Vector3(6.7,0.19,0.18),WOOD)
			for x in [-3.9,1.9]:
				_beam(Vector3(x,1.55,z),Vector3(x+(-0.94 if x>0 else 0.94),y,z),0.15,WOOD)
		for i in 13:
			var x := -4.15+i*0.525
			_beam(Vector3(x,2.85,2.73),Vector3(x,3.70,-3.31),0.061,ALLOY)
	else:
		# Tragende Bögen und Längspfetten am äußeren Hallenrand.
		for z in [-3.71,3.71]:
			var prev := Vector3(-4.31,1.45,z)
			for i in range(1,17):
				var angle := PI*i/16
				var p := Vector3(-1.3-3.01*cos(angle),1.45+2.28*sin(angle),z)
				_beam(prev,p,0.16,PAINT.west)
				if i%4==0 and i!=16 and z<0:
					_beam(p,Vector3(p.x,p.y,-z),0.105,ALLOY)
				prev = p

func _foundation(f: String, half: float, dock: bool) -> void:
	# Offene Zufahrt, zurückgesetzte Kanten an den vier Ecken.
	var edge := half-0.13
	var color := Color("#879095") if f=="west" else (Color("#84786c") if f=="red" else Color("#826046"))
	for side in [-1,1]:
		for end in [-1,1]:
			if dock and end < 0:
				continue
			var p := Vector3(edge*side,0,edge*end)
			var span := minf(half*0.5,1.65)
			var h := 0.34 if f=="red" else 0.24
			for axis in [Vector3(side,0,0),Vector3(0,0,end)]:
				var mid: Vector3 = p-axis*span*0.5
				var size: Vector3 = Vector3(0.29,h+0.32,0.29)+axis.abs()*span
				_solid(mid+Vector3.UP*(h-0.32)*0.5,size,color,0.12,0.9)
			_solid(p+Vector3.UP*0.14,Vector3(0.48,0.62,0.48),color.darkened(0.27),0.09,0.75)
			_solid(p+Vector3.UP*0.46,Vector3(0.38,0.07,0.38),color.lightened(0.25),0.065)
			# Unterschiedliche Abschlüsse der Fundamentpfosten.
			if f=="shadow":
				for i in 3:
					_solid(p+Vector3.UP*(0.22+i*0.061),Vector3(0.46,0.045,0.46),WOOD,0.112)
			else:
				_solid(p+Vector3.UP*0.515,Vector3(0.245,0.058,0.245),TRIM,0.052)
				_solid(p+Vector3.UP*0.561,Vector3(0.116,0.064,0.116),ALLOY,0.034)

func _gallery() -> void:
	# Westbund: auskragende Lamellen vor der achteckigen Glasfassade.
	for i in 8:
		var a := i*PI/4.0
		var dir := Vector3(sin(a),0,cos(a))
		var right := Vector3(dir.z,0,-dir.x)
		# Schmale Sonnenblenden mit seitlichen Konsolen vor der unteren Fensterreihe.
		for j in 3:
			var ledge := dir*(3.59+0.047*j)+Vector3.UP*(3.54+0.196*j)
			_solid(ledge,Vector3(2.95,0.065,0.37),PAINT.west.lightened(0.14),0.025,1,Vector3.ZERO,Vector3(0.22,a,0))
		for side in [-1,1]:
			var support: Vector3 = dir*3.45+right*side*1.15+Vector3.UP*3.32
			_beam(support,support+dir*0.28+Vector3.UP*0.72,0.082,TRIM)
		for h in [4.59,5.53,5.69]:
			_solid(dir*2.46+Vector3.UP*h,Vector3(2.12,0.075,0.45),ALLOY if h!=5.53 else TRIM,0.06,0.97,Vector3.ZERO,Vector3(0,a,0))
		for offset in [-0.88,0.88]:
			var foot: Vector3 = dir*2.26+right*offset+Vector3.UP*3.61
			_beam(foot,foot+dir*0.30+Vector3.UP*2.13,0.088,PAINT.west)
		_beam(dir*2.28+Vector3.UP*3.93,dir*2.63+Vector3.UP*4.56,0.066,ALLOY)

func _cornices() -> void:
	# Rote Allianz: abgestufte Traufen und schwere risalitartige Eckstützen.
	var stone := Color("#ac9480")
	for tier in [Vector4(4.2,3.3,2.86,-0.2),Vector4(3.2,2.5,5.32,-0.5),Vector4(2,1.6,7.58,-0.8)]:
		var top := Vector3(0,tier.z,tier.w)
		var size := Vector3(tier.x*2+0.45,0.12,tier.y*2+0.45)
		_solid(top-Vector3.UP*0.22,size,stone,0.15,1.025)
		_solid(top+Vector3.UP*0.05,size,Color("#83382e"),0.13,0.96)
		# Gefalzte Dachhaut mit Patina und abgesetzter Regenrinne.
		var ribs := int(tier.x/0.48)
		for rib in range(-ribs,ribs+1):
			_solid(top+Vector3(rib*0.48,0.139,0),Vector3(0.049,0.07,size.z-0.19),Color("#763531"))
		for end in [-1,1]:
			var gutter := top+Vector3(0,-0.067,end*(tier.y+0.22))
			_solid(gutter,Vector3(size.x,0.115,0.105),Color("#544438"))
			for side in [-1,1]:
				var neck := gutter+Vector3(side*(tier.x-0.25),0,0)
				var elbow := neck+Vector3(0,-0.31,-end*0.18)
				_beam(neck,elbow,0.091,TRIM)
				_beam(elbow,elbow-Vector3.UP*1.85,0.091,TRIM)
		var h: float = tier.y*0.22+1.49
		for i in [-1,1]:
			for j in [-1,1]:
				var corner: Vector3 = top+Vector3(i*(tier.x-0.08),-0.29,j*(tier.y-0.08))
				_solid(corner-Vector3.UP*h*0.5,Vector3(0.49,h,0.49),stone.darkened(0.16),0.08,0.78)
				_solid(corner-Vector3.UP*0.16,Vector3(0.48,0.28,0.48),stone,0.07,1.35)

func _lookout() -> void:
	# Schattenfront: verbreiterter Laufsteg, tragende Streben und gefalztes Satteldach.
	var center := Vector3(4.1,3.78,1.7)
	# Durchhängende Stoffblende am Rand des Aussichtsturms.
	var last := Vector3.ZERO
	for i in 13:
		var t := i/12.0
		var knot := center+Vector3(2.28*t-1.14,0.94-0.26*sin(PI*t),1.24)
		if i>0:
			_beam(last,knot,0.039,WOOD)
			var hem := Vector3(0,-0.34-0.055*sin(t*19),0.035+0.07*sin(t*23))
			var prev_hem := Vector3(0,-0.34-0.055*sin((t-1.0/12)*19),0.035+0.07*sin((t-1.0/12)*23))
			var fabric := Color("#aa7941") if i%4 else Color("#946035")
			_tri(last,knot,knot+hem,center,fabric)
			_tri(last,knot+hem,last+prev_hem,center,fabric)
		last = knot
	for i in 11:
		_solid(center+Vector3((i-5)*0.205,0,0),Vector3(0.196,0.14,2.16),WOOD.lightened(0.05*(i%3)))
	for side in [-1,1]:
		var eave := center+Vector3(1.36*side,0.90,0)
		var ridge := center+Vector3.UP*1.81
		var angle: float = -side*0.59
		_solid((eave+ridge)*0.5,Vector3(1.66,0.09,2.43),PAINT.shadow,0,1,Vector3.ZERO,Vector3(0,0,angle))
		for i in 9:
			var offset := Vector3(0,0.055,(i-4)*0.29)
			_beam(eave+offset,ridge+offset,0.045,WOOD)
		for j in [-1,1]:
			var p := center+Vector3(side*1.01,0,j*0.96)
			_beam(p,center+Vector3(side*0.54,-1.34,j*0.54),0.13,WOOD)
			_beam(p,p+Vector3.UP*1.04,0.09,WOOD)
		_beam(center+Vector3(side,0.56,-1),center+Vector3(side,0.56,1),0.09,WOOD)
		_beam(center+Vector3(-1,0.56,side),center+Vector3(1,0.56,side),0.09,WOOD)
