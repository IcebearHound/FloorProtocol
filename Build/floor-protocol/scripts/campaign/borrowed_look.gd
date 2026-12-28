extends SkeletonModifier3D
## Wait for the audience to pick a face. Eyes find the crack first,
## then the chin follows, coming to rest a little too squarely.
## No actor motion, network transform or base animation is changed.
var skull=-1
var spine=-1
var dip=0.
var mouth=Transform3D.IDENTITY
var face: MeshInstance3D
var target=Vector3.ZERO
var seconds=0.

func follow(avatar,where: Vector3,index: int) -> bool:
	face=avatar.detailed_face
	if not is_instance_valid(face) or not face.mesh.has_meta(&"lip_socket"): return false
	var rig=avatar.skeleton
	for i in rig.get_bone_count():
		match avatar.Motion.tag(rig.get_bone_name(i)):
			"spine": spine=i
			"head": skull=i
	# The two workers lean out of line with the figures behind them.
	# Do not disturb the loaded arms of the woman offering her key.
	dip=[-.243,.211,0.][index]
	if skull<0: return false
	target=where
	mouth=face.mesh.get_meta(&"lip_socket")
	name="NoticedYou"
	rig.add_child(self)
	return true

func release():
	active=false
	if is_instance_valid(face): face.set_instance_shader_parameter(&"offer",Vector4.ZERO)
	face=null
	queue_free()

func _process_modification_with_delta(_delta: float):
	if not is_instance_valid(face) or seconds<=.14: return
	var rig=get_skeleton()
	var cant=Basis.IDENTITY
	if spine>=0 and dip!=0.:
		var parent_spine=rig.global_transform*rig.get_bone_global_pose(rig.get_bone_parent(spine))
		var waist=rig.global_transform*rig.get_bone_global_pose(spine)
		var roll=dip*smoothstep(.28,1.34,seconds)
		var direction=target-waist.origin
		direction.y=0.
		var lean=Basis(direction.normalized(),roll)
		cant=Basis(direction.normalized(),-.52*roll)
		var at_waist=parent_spine.basis.inverse()*lean*waist.basis
		rig.set_bone_pose_rotation(spine,at_waist.orthonormalized().get_rotation_quaternion())
	var head=rig.global_transform*rig.get_bone_global_pose(skull)
	var socket=head*mouth
	var eye=socket*Vector3(0,.068,-.013)
	var toward=(target-eye).normalized()
	var swivel=Quaternion((cant*socket.basis.z).normalized(),toward)
	var distance=swivel.get_angle()
	var amount=smoothstep(.46,1.37,seconds)*minf(1.,.24/maxf(.001,distance))
	var adjust=Basis(Quaternion.IDENTITY.slerp(swivel,amount))*cant
	var parent=rig.global_transform*rig.get_bone_global_pose(rig.get_bone_parent(skull))
	var local=parent.basis.inverse()*adjust*head.basis
	rig.set_bone_pose_rotation(skull,local.orthonormalized().get_rotation_quaternion())
	var glance=(adjust*socket.basis.orthonormalized()).inverse()*toward*12.
	var cue=Vector4(clampf(glance.x,-3.,3.),clampf(glance.y,-2.7,1.9),smoothstep(.95,1.69,seconds)*.51,.09)
	face.set_instance_shader_parameter(&"offer",cue*smoothstep(.14,.28,seconds))
