extends SkeletonModifier3D
## Rotate the head after its idle animation, keeping the body and camera still.
var actor: Node3D
var head_index=-1
var turn=Vector2.ZERO
func setup(owner_actor):
	actor=owner_actor
	var rig=get_parent() as Skeleton3D
	for i in rig.get_bone_count():
		if actor.Motion.tag(rig.get_bone_name(i))=="head": head_index=i; break
func _process_modification_with_delta(_delta: float):
	if head_index<0 or not is_instance_valid(actor) or not actor.is_inside_tree() or not is_inside_tree(): return
	var rig=get_parent() as Skeleton3D
	var parent=rig.get_bone_parent(head_index)
	var parent_basis=rig.global_basis if parent<0 else (rig.global_transform*rig.get_bone_global_pose(parent)).basis
	var current=(rig.global_transform*rig.get_bone_global_pose(head_index)).basis
	var axes=actor.global_basis.orthonormalized()
	var delta=axes*Basis.from_euler(Vector3(turn.y,turn.x,0))*axes.inverse()
	rig.set_bone_pose_rotation(head_index,(parent_basis.inverse()*delta*current).orthonormalized().get_rotation_quaternion())
