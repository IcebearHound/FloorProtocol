extends SkeletonModifier3D
## One person checks the road behind them once. Upper-body performance
## is independent of foot phase, never a looping head twitch.
const TAKE=preload("res://assets/after_hours/escape_veer.tres")
var joints=[]
var time=-1.

func bind(names: Dictionary):
	# Pivot the ribs about the waist so the trailing hand clears the hip
	# even at the sharpest part of a shoulder check.
	joints=[names.Spine,names.Neck,names.Head]
	active=false

func sample(age: float):
	time=age
	active=age>=0. and age<1.

func _process_modification_with_delta(_delta: float):
	var rig=get_skeleton()
	var at=time*(TAKE.glance.size()-1)
	var i=clampi(floori(at),0,TAKE.glance.size()-2)
	var spin=TAKE.glance[i].lerp(TAKE.glance[i+1],clampf(at-i,0.,1.))
	for j in joints.size():
		var bone=joints[j]
		var parent=rig.get_bone_global_pose(rig.get_bone_parent(bone))
		var axis=((rig.global_basis*parent.basis).inverse()*Vector3.UP).normalized()
		rig.set_bone_pose_rotation(bone,Quaternion(axis,spin[j]*.82)*rig.get_bone_pose_rotation(bone))
