extends Node3D
## Attach to the palm, after animation evaluation, rather than the actor root.
var rig: Skeleton3D
var hand=-1
var attached=true
var grip=Transform3D.IDENTITY

func bind(actor: Node3D,skeleton: Skeleton3D,bone: int):
	rig=skeleton; hand=bone; process_priority=110
	var finger=-1
	for child in rig.get_bone_children(hand):
		if "index1" in rig.get_bone_name(child).to_lower(): finger=child; break
	var palm=rig.get_bone_rest(finger).origin+Vector3(0,.065,0) if finger>=0 else Vector3(0,.115,0)
	# These resident rigs have opposite wrist rolls. Derive their sign from
	# rest axes so male/female skins both hold the cap above the fist.
	var rest=actor.global_basis.inverse()*rig.global_basis*rig.get_bone_global_rest(hand).basis
	var up=Vector3.RIGHT*(1.0 if rest.x.z>=0 else -1.0)
	grip=Transform3D(Basis(up.cross(Vector3.UP),up,Vector3.UP),palm)
	rig.skeleton_updated.connect(sync)
	sync()

func sync():
	if not attached or not is_instance_valid(rig) or not rig.is_inside_tree() or hand<0: return
	var wrist=rig.global_transform*rig.get_bone_global_pose(hand)
	global_transform=Transform3D(wrist.basis.orthonormalized()*grip.basis,wrist*grip.origin)

func _process(_delta): sync()
