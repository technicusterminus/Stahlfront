extends RefCounted
## Aus den Originalanimationen eine gemeinsame Tabelle für die Fernansicht erzeugen.
## Drei RGBA-Texel je Gelenk enthalten die drei Zeilen der affinen Transformation.
const STEPS := 24
const CLIPS := ["Idle", "Walk", "Shoot", "Die", "Crouch", "LowWalk", "CoverShot",
	"field/Dive", "field/Wounded", "field/Limp", "field/Aid",
	"field/Brace", "field/Pull", "field/Dragged", "field/Escape"]

static func bake(rig: Skeleton3D, player: AnimationPlayer) -> ImageTexture:
	var count := rig.get_bone_count()
	var image := Image.create(count*3, CLIPS.size()*(STEPS+1), false, Image.FORMAT_RGBAF)
	var rest: Array[Transform3D] = []
	var inverse: Array[Transform3D] = []
	var cumulative: Array[Transform3D] = []
	for i in count:
		rest.append(rig.get_bone_rest(i))
		inverse.append(rig.get_bone_global_rest(i).affine_inverse())
		cumulative.append(Transform3D.IDENTITY)
	for c in CLIPS.size():
		var clip := player.get_animation(CLIPS[c])
		var joints := PackedInt32Array()
		for track in clip.get_track_count():
			joints.append(rig.find_bone(clip.track_get_path(track).get_subname(0)))
		for step in STEPS+1:
			var t := clip.length*step/STEPS
			var pose := rest.duplicate()
			for track in joints.size():
				var bone := joints[track]
				if bone == -1:
					continue
				match clip.track_get_type(track):
					Animation.TYPE_POSITION_3D:
						pose[bone].origin = clip.position_track_interpolate(track,t)
					Animation.TYPE_ROTATION_3D:
						pose[bone].basis = Basis(clip.rotation_track_interpolate(track,t))
					Animation.TYPE_SCALE_3D:
						pose[bone].basis = pose[bone].basis.scaled(clip.scale_track_interpolate(track,t))
			for i in count:
				var parent := rig.get_bone_parent(i)
				cumulative[i] = pose[i] if parent < 0 else cumulative[parent]*pose[i]
				var m := cumulative[i]*inverse[i]
				var row := c*(STEPS+1)+step
				for axis in 3:
					image.set_pixel(i*3+axis,row,Color(m.basis.x[axis],m.basis.y[axis],m.basis.z[axis],m.origin[axis]))
	return ImageTexture.create_from_image(image)

## Körper und Ausrüstung verwenden im Import unterschiedliche Bindematrizen.
## Die beiden stärksten Gewichte reichen im Abstand der Übersichtskamera aus.
static func append_body(rig: Skeleton3D, body: MeshInstance3D, arrays: Array) -> void:
	var slots := PackedInt32Array()
	var bind: Array[Transform3D] = []
	for i in body.skin.get_bind_count():
		var bone := body.skin.get_bind_bone(i)
		if bone < 0:
			bone = rig.find_bone(body.skin.get_bind_name(i))
		slots.append(bone)
		bind.append(rig.get_bone_global_rest(bone)*body.skin.get_bind_pose(i))
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var joints: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var mix_weight: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for s in body.mesh.get_surface_count():
		var source := body.mesh.surface_get_arrays(s)
		var material := body.get_active_material(s)
		var shade: Color = material.albedo_color if material is BaseMaterial3D else material.get_shader_parameter("base_col")
		var linear := shade.srgb_to_linear()
		var offset := points.size()
		var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var a: int = source[Mesh.ARRAY_BONES][i*4]
			var b: int = source[Mesh.ARRAY_BONES][i*4+1]
			var w: float = source[Mesh.ARRAY_WEIGHTS][i*4]
			var v: float = source[Mesh.ARRAY_WEIGHTS][i*4+1]
			points.append(bind[a]*vertices[i])
			normals.append((bind[a].basis*Vector3(source[Mesh.ARRAY_NORMAL][i])).normalized())
			colors.append(linear)
			joints.append(Vector2(slots[a],slots[b]))
			mix_weight.append(Vector2(v/maxf(0.001,w+v),0))
		for index in source[Mesh.ARRAY_INDEX]:
			indices.append(index+offset)
