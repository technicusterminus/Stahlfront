extends RefCounted
## Nur der Geländeabschnitt unter dem Ausbruch erhält einen Kollisionskörper.
## Der Ursprung sitzt auf dem Meterraster mit Welt-Y = 0.
static func mount(host: Node3D,t,layer: int) -> void:
	var bed := StaticBody3D.new()
	bed.collision_layer = layer
	bed.collision_mask = 0
	host.add_child(bed)
	var ground := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	const SIDE := 33
	shape.map_width = SIDE
	shape.map_depth = SIDE
	var heights := PackedFloat32Array()
	heights.resize(SIDE*SIDE)
	var origin := host.global_position
	for z in SIDE:
		for x in SIDE:
			heights[z*SIDE+x] = t.height_at(origin.x+x-SIDE/2,origin.z+z-SIDE/2)
	shape.map_data = heights
	ground.shape = shape
	bed.add_child(ground)
