extends SceneTree
## Only for the offline Godot Voxel Tools build with Terrain3D.
func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var land := Terrain3D.new()
	land.free_editor_textures = false
	land.region_size = 256
	root.add_child(land)
	var camera := Camera3D.new()
	root.add_child(camera)
	await process_frame
	var image := Image.create_from_data(256,256,false,Image.FORMAT_RF,FileAccess.get_file_as_bytes("res://strata.f32"))
	var layers: Array[Image] = [image,null,null]
	land.data.import_images(layers,Vector3.ZERO,0.0,1.0)
	await process_frame
	var probe: float = land.data.get_height(Vector3(38,0,45))
	if not is_finite(probe) or absf(image.get_pixel(38,45).r-probe)>0.001:
		push_error("Terrain3D height import failed")
		quit(1)
		return
	print("Terrain3D height ",probe)
	for variant in 6:
		if not make_rock(land.data,variant):
			quit(1)
			return
	for file in ["schiefer_heightmap","schiefer_normal","grit"]:
		var src := Image.load_from_file("res://"+file+".png")
		if not src or src.is_empty():
			quit(1)
			return
		src.convert(Image.FORMAT_RGBA8 if file=="grit" else Image.FORMAT_RGB8)
		src.generate_mipmaps(file=="schiefer_normal")
		var tex := ImageTexture.create_from_image(src)
		if ResourceSaver.save(tex,"res://"+file+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit(0)

func make_rock(data: Terrain3DData,id: int) -> bool:
	var mesher := VoxelMesherTransvoxel.new()
	var vox := VoxelBuffer.new()
	const N := 15
	var dim := N+mesher.get_minimum_padding()+mesher.get_maximum_padding()
	vox.create(dim,dim,dim)
	vox.set_channel_depth(VoxelBuffer.CHANNEL_SDF,VoxelBuffer.DEPTH_32_BIT)
	for z in dim:
		for x in dim:
			var p := Vector3(12+id%3*80+x*3,0,15+id/3*95+z*3)
			var h := data.get_height(p)
			var tilt := data.get_normal(p)
			for y in dim:
				var q := Vector3(x,y,z)-Vector3.ONE*(dim-1)*0.5
				# Tilted beds with a recessed plane where two strata meet.
				q.y += q.x*(0.05+0.02*id)+q.z*0.11
				var joint := smoothstep(0.7,1.0,cos(q.y*1.72+id+q.x*0.16))
				q.x += q.y*tilt.x*0.45
				q.z += q.x*(0.09*id-0.18)
				var d := q.abs()-Vector3(4.54,2.7+0.26*(id%3),3.22)
				var dist := d.max(Vector3.ZERO).length()+minf(maxf(d.x,maxf(d.y,d.z)),0.0)-1.12
				dist = maxf(dist,absf(q.x*0.71+q.z*0.7)-5.13)
				dist += clampf(h*0.45,-0.75,0.75)+joint*(0.46+0.46*tilt.y)
				vox.set_voxel_f(dist,x,y,z,VoxelBuffer.CHANNEL_SDF)
	var shape := mesher.build_mesh(vox,[])
	if not shape or shape.get_surface_count()==0:
		return false
	var a := shape.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bbox := shape.get_aabb()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,idx.size(),3):
		var face := (v[idx[i+2]]-v[idx[i]]).cross(v[idx[i+1]]-v[idx[i]]).normalized()
		for k in 3:
			var j := idx[i+k]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][j]
			st.set_normal((n.lerp(face,0.57)*bbox.size).normalized())
			st.add_vertex((v[j]-bbox.get_center())/bbox.size)
	var mesh := st.commit()
	print("Voxel Tools ",id," faces ",idx.size()/3," box ",mesh.get_aabb())
	return idx.size()>120 and ResourceSaver.save(mesh,"res://slab%d.res"%id,ResourceSaver.FLAG_COMPRESS)==OK
