extends SkeletonModifier3D
## Nur die Nahfigur reagiert. Der Simulationskörper, die Füße und die
## gemeinsame Animation der Formation behalten ihre Ausgangstransformation.
var chest: int
var head: int
var chest_axes: Quaternion
var head_axes: Quaternion
var impulse := Vector3.ZERO
var age := 0.0

func bind(rig: Skeleton3D) -> void:
	chest = rig.find_bone("chest")
	head = rig.find_bone("head")
	chest_axes = rig.get_bone_global_rest(chest).basis.get_rotation_quaternion()
	head_axes = rig.get_bone_global_rest(head).basis.get_rotation_quaternion()
	rig.add_child(self)

func hit(local: Vector3, fraction: float) -> void:
	age = 0.0
	impulse = Vector3(0.055+local.z*0.12,local.x*0.16,-local.x*0.13)*clampf(0.42+fraction*2.4,0.5,1.35)
	active = true

func _process_modification_with_delta(delta: float) -> void:
	age += delta
	if age>=0.42:
		active = false
		return
	var rig := get_skeleton()
	var peak := smoothstep(0.0,0.065,age)*(1.0-smoothstep(0.08,0.31,age))
	var settle := 0.15*sin(PI*clampf((age-0.23)/0.19,0,1))
	var turn := Quaternion.from_euler(impulse*(peak-settle))
	rig.set_bone_pose_rotation(chest,rig.get_bone_pose_rotation(chest)*chest_axes.inverse()*turn*chest_axes)
	var nod := Quaternion.from_euler(Vector3(0.12,-impulse.y*0.5,impulse.z*0.5)*peak)
	rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*head_axes.inverse()*nod*head_axes)
