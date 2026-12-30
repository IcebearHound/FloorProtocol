extends RefCounted
## Only story roles carry these things. A co-op player wearing the same
## character is not a repairman and never inherits the visitor's clue.
const VEST="res://assets/cast_detail/trades/repair.res"
const FOB="res://assets/cast_detail/trades/nurse.res"
const FIRST="res://assets/cast_detail/trades/gardenia.res"
const RETURN="res://assets/cast_detail/trades/returning.res"
const LISTENER="res://assets/cast_detail/trades/double_bell.res"
const RESIDENTS=preload("res://scripts/campaign/residential_cast.gd").SKINS
const PORCH=.62
const LANDING=.82

# Motion owns bone rotations. Fit only this copy's proportions after the
# shared clips are built, always from rest so a second fitting cannot stack.
static func silhouette(actor,amount: float):
	var rig: Skeleton3D=actor.skeleton
	if not is_instance_valid(rig): return
	match RESIDENTS.find(actor.appearance):
		0:
			stare(actor,amount)
			# Offset the head without rolling it or disturbing the register.
			# Split the shift across the skinned throat above the fixed collar.
			var neck=rig.find_bone("mixamorig_Neck")
			var head=rig.find_bone("mixamorig_Head")
			if neck<0 or head<0: return
			var frame: Basis=actor.Motion.local_transform(rig,actor).basis
			var slip=Vector3(.045,.065,.012)*amount
			for joint in [neck,head]:
				var parent=frame*rig.get_bone_global_rest(rig.get_bone_parent(joint)).basis
				var shift=slip*(.4 if joint==neck else .6)
				rig.set_bone_pose_position(joint,rig.get_bone_rest(joint).origin+parent.inverse()*shift)
		1:
			stare(actor,-amount)
			# The white coat raises the right hand to speak and to warn.
			# Let the idle left sleeve hang low, with a long narrow palm.
			var elbow=rig.find_bone("mixamorig_LeftForeArm")
			var wrist=rig.find_bone("mixamorig_LeftHand")
			if elbow<0 or wrist<0: return
			rig.set_bone_pose_position(elbow,rig.get_bone_rest(elbow).origin*(1.+.14*amount))
			var hand=rig.get_bone_rest(wrist)
			rig.set_bone_pose_position(wrist,hand.origin*(1.+.22*amount))
			rig.set_bone_pose_scale(wrist,hand.basis.get_scale()*Vector3(1.,1.+.28*amount,1.))
		2:
			# The man with the notice still has ordinary proportions.
			stare(actor,.78*amount)

# Capture the final nod/tilt, including the porch and slat modifiers. The
# viewer is resolved by each render pass, not by a host or a chosen target.
static func stare(actor,smile: float):
	var face: MeshInstance3D=actor.detailed_face
	if not is_instance_valid(face) or not face.mesh.has_meta(&"lip_socket"): return
	var rig: Skeleton3D=actor.skeleton
	var head=rig.find_bone("mixamorig_Head")
	if head<0: return
	var socket: Transform3D=face.mesh.get_meta(&"lip_socket")
	var update=eye_axes.bind(rig,face,head,socket.basis)
	if not rig.skeleton_updated.is_connected(update): rig.skeleton_updated.connect(update)
	update.call()
	# Keep the conversational head/eye overlay off this copy only. The
	# ordinary neighbour can wear the very same mesh and still look around.
	if smile!=0.: face.set_meta(&"fixed_stare",true)
	elif face.has_meta(&"fixed_stare"): face.remove_meta(&"fixed_stare")
	face.set_instance_shader_parameter(&"crooked_smile",smile)

static func eye_axes(rig: Skeleton3D,face: MeshInstance3D,head: int,socket: Basis):
	var frame=face.global_basis.inverse()*rig.global_basis*rig.get_bone_global_pose(head).basis*socket
	face.set_instance_shader_parameter(&"stare_right",frame.x.normalized())
	face.set_instance_shader_parameter(&"stare_up",frame.y.normalized())

# The same three callers wait in the wrong queue, still carrying the
# props visible through the timber. No new bodies, skins or scene lights.
static func imitation(actor):
	silhouette(actor,1.)
	if not is_instance_valid(actor.detailed_face): return
	match RESIDENTS.find(actor.appearance):
		0: dress(actor,RETURN)
		1: dress(actor,LISTENER)
		2: dress(actor,VEST)

static func dress(actor,path: String):
	var source: MeshInstance3D=actor.detailed_face
	if not is_instance_valid(source) or not source.skin: return
	var kit=load(path) as ArrayMesh
	if not kit or kit.get_meta("costume")!=actor.appearance: return
	var garment=source.get_node_or_null("Trade")
	if not garment:
		garment=MeshInstance3D.new()
		garment.name="Trade"
		source.add_child(garment)
		garment.skeleton=garment.get_path_to(actor.skeleton)
		garment.skin=source.skin
		garment.cast_shadow=source.cast_shadow
		garment.layers=source.layers
		garment.ignore_occlusion_culling=source.ignore_occlusion_culling
		garment.gi_mode=source.gi_mode
		garment.visibility_range_end=18.
		garment.visibility_range_end_margin=2.
	if garment.mesh!=kit: garment.mesh=kit
