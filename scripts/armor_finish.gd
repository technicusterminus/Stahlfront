extends RefCounted
## Materialvarianten werden geteilt. Belag, Motor und Schäden sind pro Fahrzeug.
const M = preload("res://scripts/models.gd")
const Surfaces = preload("res://scripts/art_surfaces.gd")
const SOIL := {"west":Color("#564b3b"),"red":Color("#503e32"),"shadow":Color("#70573c")}
static var cache := {}

static func coating(f: String, kind: String, tint: Color, baked: ShaderMaterial = null) -> ShaderMaterial:
	var key := "%s/%s/%s/%d" % [f,kind,tint.to_html(),baked.get_instance_id() if baked else 0]
	if not cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/armor_finish.gdshader")
		mat.set_shader_parameter("tint",tint)
		mat.set_shader_parameter("soil",SOIL[f])
		mat.set_shader_parameter("age",{"west":0.59,"red":0.81,"shadow":0.94}[f])
		mat.set_shader_parameter("dirt_map",M._shared("grime"))
		mat.set_shader_parameter("metal_data",Surfaces._texture_for("metal","data"))
		mat.set_shader_parameter("colors",kind in ["deck","hub","hardware","engine"])
		mat.set_shader_parameter("tread",kind=="link")
		mat.set_shader_parameter("wheel",kind in ["wheel","hub"])
		mat.set_shader_parameter("skirt",kind in ["skirt","mark"])
		mat.set_shader_parameter("markings",kind=="mark")
		mat.set_shader_parameter("upper",kind in ["turret","hardware","engine"])
		mat.set_shader_parameter("hardware",kind in ["hardware","engine"])
		mat.set_shader_parameter("engine",kind=="engine")
		if baked!=null:
			mat.set_shader_parameter("baked",true)
			mat.set_shader_parameter("paint",baked.get_shader_parameter("paint"))
			mat.set_shader_parameter("relief",baked.get_shader_parameter("relief"))
		cache[key] = mat
	return cache[key]

static func fit(out: Dictionary, f: String) -> void:
	if not Surfaces.active():
		return
	for node in out.root.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if not part.visible or not part.mesh or part.name==&"Pennant":
			continue
		if part.name in [&"MainGun",&"SecondGun",&"TurretGear",&"PowerPack",&"TurretFittings",&"Sight"]:
			part.material_override = coating(f,"engine" if part.name==&"PowerPack" else "hardware",Color.WHITE)
			out.field_drive.surfaces.append(part)
			continue
		if part.name in [&"Bodywork",&"Welds"]:
			part.material_override = coating(f,"deck",Color.WHITE)
			out.field_drive.surfaces.append(part)
			continue
		var skirt := String(part.name).begins_with("SidePanel")
		var upper: bool = out.turret!=null and out.turret.is_ancestor_of(part)
		for i in part.mesh.get_surface_count():
			var src := part.get_active_material(i)
			var tint: Color
			var kind := "skirt" if skirt else ("turret" if upper or "Turret" in part.name else "hull")
			var baked: ShaderMaterial
			if src is ShaderMaterial and src.shader==preload("res://shaders/hardsurface.gdshader"):
				if upper and src.get_shader_parameter("use_camo"):
					continue
				tint = src.get_shader_parameter("base_col")
			elif src is ShaderMaterial and src.shader==preload("res://shaders/vehicle_paint.gdshader"):
				tint = src.get_shader_parameter("tint")
				baked = src
			elif src is BaseMaterial3D and src.resource_name.begins_with("ConcreteDark"):
				tint = Color("#5e614e")
			elif src is BaseMaterial3D and src.resource_name.begins_with("Olive") and f=="red":
				tint = Color("#635e4a")
			elif src is BaseMaterial3D and src.resource_name.begins_with("Optics"):
				tint = Color("#3d626b")
			elif skirt and src is BaseMaterial3D:
				tint = src.albedo_color
				if src.emission_enabled:
					tint = Color("#98b7bf")
				if tint.s>0.45 or src.emission_enabled:
					kind = "mark"
			else:
				continue
			var mat := coating(f,kind,tint,baked)
			if not out.field_drive.surfaces.has(part):
				out.field_drive.surfaces.append(part)
			if part.material_override:
				part.material_override = mat
				break
			part.set_surface_override_material(i,mat)
	var tracks = out.get("track_visual",out.get("track_belt"))
	if tracks!=null:
		for view in tracks.get_children():
			if view is MultiMeshInstance3D:
				var kind := "link" if view.multimesh.instance_count>20 else ("hub" if out.has("track_belt") or view.name==&"HubCaps" else "wheel")
				var shade := {"link":Color("#49413b"),"wheel":Color("#3e423e"),"hub":Color.WHITE}
				view.material_override = coating(f,kind,shade[kind])
				out.field_drive.surfaces.append(view)
