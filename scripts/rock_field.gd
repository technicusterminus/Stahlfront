extends Node3D
## Visual layer. The lockstep simulation and its path grid remain authoritative.
const ROCKS := [preload("res://models/strata/slab0.res"),preload("res://models/strata/slab1.res"),
	preload("res://models/strata/slab2.res"),preload("res://models/strata/slab3.res"),
	preload("res://models/strata/slab4.res"),preload("res://models/strata/slab5.res")]
const LIMIT := 1700
const OUTCROP_LIMIT := 390
var material := ShaderMaterial.new()
var loose: ShaderMaterial
var rng := RandomNumberGenerator.new()
var count := 0
var polygons := 0
var guarded := 0
var source := NavigationMeshSourceGeometryData3D.new()
var _batches := {}
var falls := {}

func strike(t,at: Vector3,power: float) -> void:
	if not Game.is_visible_cell(at) or Game.cam.cam.global_position.distance_squared_to(at)>105.0*105.0:
		return
	var h: float = t.height_at(at.x,at.z)
	var n: Vector3 = t.normal_at(at.x,at.z)
	if h<t.WATER_Y or absf(h-at.y)>1.65 or n.y>0.83:
		return
	for slot in 6:
		if not falls.has(slot):
			var debris := preload("res://scripts/rock_fall.gd").new()
			falls[slot] = debris
			add_child(debris)
			debris.tree_exiting.connect(_release.bind(slot))
			debris.launch(self,t,at,n,power,slot)
			return

func _release(slot: int) -> void:
	falls.erase(slot)

func setup(t) -> void:
	var start := Time.get_ticks_msec()
	rng.seed = t.seed_used+55641
	var bio: Dictionary = preload("res://scripts/biome.gd").of(t)
	var palette := Vector3(0.218,0.187,0.148)
	match t.spec.get("biome",""):
		"ashland","steppe": palette = Vector3(0.314,0.152,0.087)
		"boreal","highland","alpine": palette = Vector3(0.203,0.198,0.184)
		"volcanic": palette = Vector3(0.104,0.095,0.093)
		"tropical","coast": palette = Vector3(0.293,0.278,0.216)
	material.shader = preload("res://shaders/strata.gdshader")
	material.set_shader_parameter("bed",preload("res://models/strata/schiefer_heightmap.res"))
	material.set_shader_parameter("grain",preload("res://models/strata/schiefer_normal.res"))
	material.set_shader_parameter("stone",preload("res://models/resources/bio_stone_albedo.png"))
	material.set_shader_parameter("fog_tex",Game.fog_tex)
	material.set_shader_parameter("scars",t.battle.scars.texture)
	material.set_shader_parameter("cut",Vector2(-t.battle.scars.DEPTH,t.battle.scars.RIM))
	material.set_shader_parameter("chalk",palette)
	material.set_shader_parameter("snow_y",float(bio.get("snow_y",999.0)))
	material.set_shader_parameter("moss_amount",0.08 if t.spec.get("biome") in ["steppe","ashland","volcanic"] else 0.86)
	loose = material.duplicate()
	loose.set_shader_parameter("cut",Vector2.ZERO)
	t.mat.set_shader_parameter("cliff_tint",palette)
	var routes := _recast(t)
	var cells := PackedInt32Array()
	var grid := Game.GRID
	for z in range(6,grid-6):
		for x in range(6,grid-6):
			var i := z*grid+x
			if t.blocked[i]==0 or t.road_cells[i]!=0:
				continue
			var h: float = t.heights[(2*z+1)*t.N+2*x+1]
			if h<t.WATER_Y-2.0 or h>18.0:
				continue
			if routes[i] and h>0.35:
				guarded += 1
				continue
			cells.append(i)
	# Uniform coverage even on maps that reach the draw budget.
	for i in range(cells.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var prev := cells[i]
		cells[i] = cells[j]
		cells[j] = prev
	var state := rng.state
	_outcrops(t,cells,routes,float(bio.get("snow_y",999.0)))
	rng.state = state
	for index in cells:
		if count>=LIMIT-6:
			break
		var point := Vector3(index%grid*2+1-Game.HALF,0,index/grid*2+1-Game.HALF)
		point.y = t.height_at(point.x,point.z)
		var n: Vector3 = t.normal_at(point.x,point.z)
		if n.y>0.83:
			continue
		if point.y<1.6:
			_shore(t,point,n)
		elif not t.sea[index] and rng.randf()<minf(0.95,0.54+0.29*bio.get("rocks",1.0)):
			_cluster(t,point,n)
	_flush()
	if OS.get_cmdline_user_args().has("--rock-check"):
		print("RECAST polygons ",polygons," guarded ",guarded," rocks ",count," ms ",Time.get_ticks_msec()-start)

## Embed plates parallel to the cliff face. The rotated bounding box fits
## inside the 3x3 cells around the anchor, including the offset of its base.
func _outcrops(t,cells: PackedInt32Array,routes: PackedByteArray,snow_y: float) -> void:
	var grid := Game.GRID
	var dry: bool = t.spec.get("biome") in ["steppe","ashland"]
	var volcanic: bool = t.spec.get("biome")=="volcanic"
	var crater := preload("res://scripts/maps.gd").volcano_center(t.SIZE)
	var used := PackedByteArray()
	used.resize(grid*grid)
	for c in t.tree_cells:
		routes[c.y*grid+c.x] = 1
	var neighbors := [-grid-1,-grid,-grid+1,-1,0,1,grid-1,grid,grid+1]
	for i in cells:
		if count>=OUTCROP_LIMIT:
			break
		var h: float = t.heights[(2*(i/grid)+1)*t.N+2*(i%grid)+1]
		if h<4.2 or h>snow_y+0.65 or used[i]:
			continue
		var p := Vector3(i%grid*2+1-Game.HALF,h,i/grid*2+1-Game.HALF)
		# The lava cone has continuous dark clinker, no pale sediment beds.
		if volcanic and Vector2(p.x,p.z).distance_squared_to(crater)<40.0*40.0:
			continue
		var n: Vector3 = t.normal_at(p.x,p.z)
		if n.y>0.76 or n.y<0.24:
			continue
		var clear := true
		for offset in neighbors:
			var j: int = i+offset
			if routes[j] or t.sea[j] or t.road_cells[j] or not t.blocked[j]:
				clear = false
				break
		if not clear:
			continue
		for offset in neighbors:
			used[i+offset] = 1
		var dir := Vector3(n.x,0,n.z).normalized()
		var az := atan2(dir.x,dir.z)+rng.randf_range(-0.2,0.2)
		var tilt := rng.randf_range(-0.18,0.14) if dry else rng.randf_range(-0.67,0.39)
		var depth := rng.randf_range(1.26,1.79)
		var width := rng.randf_range(2.7,3.9) if dry else rng.randf_range(1.8,3.3)
		var rise := rng.randf_range(0.66,1.1) if dry else rng.randf_range(2.2,3.2)
		# Local +Z points out of the slope. A negative X rotation lifts
		# that normal and seats the top of the plate inside the hillside.
		var dip := -asin(n.y)*rng.randf_range(0.51,0.97)
		var rot := Basis.from_euler(Vector3(dip,az,tilt))
		# Two joint families: stacked, broken beds in dry regions and
		# steeply tilted, interlocking ribs on the colder slopes.
		var axis := rot.y if dry else rot.x
		var pieces := mini(rng.randi_range(2,4),OUTCROP_LIMIT-count)
		for j in pieces:
			var u := float(j)/(pieces-1)-0.5 if pieces>1 else 0.0
			var bevel := 1.0-absf(u)*rng.randf_range(0.28,0.83)
			var thick := 2.05/float(pieces)
			var dims := Vector3(width*bevel,rise*thick,depth*0.81) if dry else Vector3(width*thick*0.47,rise*bevel*1.36,depth*0.85)
			var pos := p+axis*(u*1.76)-n*rng.randf_range(0.31,0.58)
			var face := rot*Basis(Vector3.FORWARD,rng.randf_range(-0.19,0.19))
			# Keep the entire footprint inside the tested 3x3 area.
			var shape := face.scaled_local(dims)
			var extent := (shape.x.abs()+shape.y.abs()+shape.z.abs())*0.5+(pos-p).abs()
			if maxf(extent.x,extent.z)<2.99 and t.height_at(pos.x,pos.z)>pos.y-0.18:
				_add(pos,shape)
	if OS.get_cmdline_user_args().has("--rock-check"):
		print("Felsvorsprünge ",count)

# Recast also finds ledges traversable across part of an otherwise blocked
# 2-metre cell. Keep those terraces clear without altering multiplayer paths.
func _recast(t) -> PackedByteArray:
	var surface := NavigationMesh.new()
	surface.cell_size = 1.0
	surface.cell_height = 0.2
	surface.agent_max_slope = 35.0
	surface.agent_max_climb = 0.4
	surface.agent_radius = 0.0
	surface.agent_height = 1.6
	surface.region_min_size = 2.0
	NavigationServer3D.bake_from_source_geometry_data(surface,source)
	source = null
	var grid := Game.GRID
	var mask := PackedByteArray()
	mask.resize(grid*grid)
	var vertices := surface.get_vertices()
	polygons = surface.get_polygon_count()
	for i in polygons:
		var poly := PackedVector2Array()
		var lo := Vector2.ONE*grid
		var hi := Vector2.ZERO
		for idx in surface.get_polygon(i):
			var p := (Vector2(vertices[idx].x,vertices[idx].z)+Vector2.ONE*Game.HALF)*0.5
			lo = lo.min(p)
			hi = hi.max(p)
			poly.append(p)
		for y in range(maxi(0,int(lo.y)),mini(grid,ceili(hi.y))):
			for x in range(maxi(0,int(lo.x)),mini(grid,ceili(hi.x))):
				var k := y*grid+x
				if t.blocked[k] and not mask[k] and Geometry2D.is_point_in_polygon(Vector2(x+0.5,y+0.5),poly):
					mask[k] = 1
	return mask

func _shore(t,p: Vector3,n: Vector3) -> void:
	var dir := Vector3(n.x,0,n.z).normalized()
	var right := Vector3(dir.z,0,-dir.x)
	var az := atan2(dir.x,dir.z)
	# Find the actual waterline between terrain samples, including diagonal banks.
	var a := p-dir*1.35
	var b := p+dir*1.35
	if t.height_at(a.x,a.z)<0.0 or t.height_at(b.x,b.z)>t.WATER_Y:
		return
	for step in 6:
		var mid := a.lerp(b,0.5)
		if t.height_at(mid.x,mid.z)>t.WATER_Y:
			a = mid
		else:
			b = mid
	var anchor := a
	anchor.y = t.WATER_Y
	var band := sin(p.x*0.68+p.z*0.53)+0.4*sin(p.x*1.65-p.z*0.32)
	if band< -0.75:
		return
	var w := rng.randf_range(1.55,2.78)
	var layers := 3 if band>0.42 else 2
	var rise := 0.0
	for level in layers:
		var depth := rng.randf_range(1.28,1.94)*(1.0-0.2*level)
		var h := rng.randf_range(0.49,0.98)*(1.0-0.12*level)
		var pos := anchor+right*rng.randf_range(-0.27,0.27)-dir*rise*n.y
		pos.y += rise+h*0.21
		if not _edge_free(t,pos) or t.height_at(pos.x-dir.x*0.49,pos.z-dir.z*0.49)<pos.y-h*0.38:
			break
		var rot := Basis(Vector3.UP,az+rng.randf_range(-0.43,0.43))*Basis.from_euler(Vector3(0.24,0,rng.randf_range(-0.28,0.28)))
		_add(pos,rot.scaled_local(Vector3(w,h,depth)))
		rise += 0.67*h
		w *= rng.randf_range(0.66,1.0)
	for chip in 3:
		var pos := anchor+right*rng.randf_range(-1.32,1.32)+dir*rng.randf_range(-0.05,0.33)
		pos.y = t.height_at(pos.x,pos.z)+0.07
		if pos.y<t.WATER_Y-0.34 or not _edge_free(t,pos):
			continue
		var r := rng.randf_range(0.26,0.64)
		_add(pos,Basis.from_euler(Vector3(rng.randf_range(-0.6,0.6),rng.randf()*TAU,rng.randf_range(-0.5,0.5))).scaled_local(Vector3(1.4,0.82,1)*r))

func _edge_free(t,pos: Vector3) -> bool:
	var cell := Game.world_to_cell(pos)
	var i := cell.y*Game.GRID+cell.x
	return t.blocked[i]!=0 and t.road_cells[i]==0

func _cluster(t,p: Vector3,n: Vector3) -> void:
	var outward := Vector3(n.x,0,n.z).normalized()
	var along := Vector3(outward.z,0,-outward.x)
	var yaw := atan2(outward.x,outward.z)
	# Loose talus collects at the foot of a cliff. Follow the gradient until
	# the slope flattens instead of attaching piles to the vertical face.
	if n.y<0.44:
		return
	var toe := p+outward*1.25
	if t.normal_at(toe.x,toe.z).y<0.8:
		return
	var spread := rng.randf_range(0.7,1.32)
	for piece in 4:
		var s := spread*(1.0 if piece==0 else rng.randf_range(0.24,0.65))
		var center := p+along*rng.randf_range(-0.93,0.93)+outward*(0.25 if piece==0 else rng.randf_range(0.44,1.05))
		center.y = t.height_at(center.x,center.z)
		if center.y<t.WATER_Y or not _edge_free(t,center):
			continue
		var size := Vector3(rng.randf_range(1.3,1.9),rng.randf_range(0.66,1.13),1.2)*s
		var rot := Basis(Vector3.UP,yaw+rng.randf_range(-0.65,0.65))*Basis.from_euler(Vector3(0.29,0,rng.randf_range(-0.48,0.48)))
		_add(center,rot.scaled_local(size))

func _add(pos: Vector3,basis: Basis) -> void:
	var key := Vector3i(floori(pos.x/56.0),rng.randi_range(0,5),floori(pos.z/56.0))
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(Transform3D(basis,pos))
	count += 1

func _flush() -> void:
	for key in _batches:
		var transforms: Array = _batches[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = ROCKS[key.y]
		mesh.instance_count = transforms.size()
		for i in transforms.size():
			mesh.set_instance_transform(i,transforms[i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = mesh
		draw.material_override = material
		draw.visibility_range_end = 145.0
		draw.visibility_range_end_margin = 12.0
		draw.extra_cull_margin = 1.0
		add_child(draw)
	_batches.clear()
