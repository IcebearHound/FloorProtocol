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
			# The white coat raises the right hand to speak and to warn.
			# Let the idle left sleeve hang low, with a long narrow palm.
			var elbow=rig.find_bone("mixamorig_LeftForeArm")
			var wrist=rig.find_bone("mixamorig_LeftHand")
			if elbow<0 or wrist<0: return
			rig.set_bone_pose_position(elbow,rig.get_bone_rest(elbow).origin*(1.+.14*amount))
			var hand=rig.get_bone_rest(wrist)
			rig.set_bone_pose_position(wrist,hand.origin*(1.+.22*amount))
			rig.set_bone_pose_scale(wrist,hand.basis.get_scale()*Vector3(1.,1.+.28*amount,1.))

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
