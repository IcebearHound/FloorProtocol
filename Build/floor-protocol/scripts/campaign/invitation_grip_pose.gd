extends "res://scripts/actor_equipment.gd"
## Dedicated contact modifier evaluated after the source animation.
## Reuses the existing rig-relative solver; no root translation or bone scale.
var contact_owner: WeakRef
var receiver=false
var active_pose=false
var pose_blend=0.0
var contact_error=INF
var observed_poses={}
var observed_at=-1
# Supplemental evidence stamps; observed_poses keeps its original world schema.
var rendered_serial=0
var rendered_rig_transform=Transform3D.IDENTITY
var modification_serial=0
var target_receiver_serial=-1
func configure(owner,avatar: Node3D,as_receiver: bool):
	contact_owner=weakref(owner); actor=avatar; receiver=as_receiver
	var rigs=[]; avatar.Motion.find_rigs(avatar.model,rigs)
	if rigs.is_empty(): return
	rig=rigs[0]
	for side in ["left","right"]:
		var found={}
		for i in rig.get_bone_count():
			var part=avatar.Motion.tag(rig.get_bone_name(i))
			if part.begins_with(side+"_"): found[part.trim_prefix(side+"_")]=i
		if found.has("arm") and found.has("forearm") and found.has("hand"): chains[side]=found
	rig.add_child(self); name="InvitationReceivingArm" if receiver else "InvitationActualGrip"
	process_priority=200 # After original avatar animation/dialogue facing.
	set_process(true)
	rig.skeleton_updated.connect(capture_rendered_pose)
func _process(delta: float):
	pose_blend=move_toward(pose_blend,1.0 if active_pose else 0.0,delta/0.14)
	influence=pose_blend
	var owner=contact_owner.get_ref() if contact_owner else null
	if receiver and active_pose and owner: owner.orient_bound_receiver()
func _process_modification_with_delta(_delta: float):
	contact_error=INF
	var owner=contact_owner.get_ref() if contact_owner else null
	if not owner or not is_instance_valid(actor) or not is_instance_valid(rig): return
	if not active_pose and pose_blend<=0: return
	modification_serial+=1
	target_receiver_serial=-1
	if receiver:
		if not chains.has("right"): return
		var held=owner.bound_receiver_hand()
		if held.is_finite():
			# Solve the original unchanged-length chain in its constrained visual
			# torso frame; camera/player yaw remains the original normal input.
			var avatar=actor
			actor=avatar.model; hand_error=0; solve("right",held); actor=avatar
			return
		if not is_instance_valid(owner.aunt_pose) or not is_instance_valid(owner.aunt_pose.rig) or not owner.aunt_pose.chains.has("right"): return
		var shoulder=world_pose(chains.right.arm).origin
		var elbow=world_pose(chains.right.forearm).origin
		var hand=world_pose(chains.right.hand).origin
		var aunt_shoulder=owner.aunt_pose.world_pose(owner.aunt_pose.chains.right.arm).origin
		var toward=aunt_shoulder-shoulder
		var reach=shoulder.distance_to(elbow)+elbow.distance_to(hand)-.005
		if not shoulder.is_finite() or not toward.is_finite() or toward.length_squared()<.0001 or not is_finite(reach) or reach<=0: return
		# Offer the original forearm toward the approaching person within its real reach.
		hand_error=0
		solve("right",shoulder+toward.normalized()*minf(toward.length()*.65,reach))
		return
	# Record the real receiver cache consumed by this actual modifier pass.
	if is_instance_valid(owner.receiver_pose): target_receiver_serial=owner.receiver_pose.rendered_serial
	if not chains.has("right"): return
	var shoulder=world_pose(chains.right.arm).origin
	# The actual modifier owns this current shoulder; target construction must
	# not depend on freshness of its own previous rendered shoulder snapshot.
	var target=owner.forearm_target(shoulder)
	if target.is_empty(): return
	var point: Vector3=target.point
	var elbow=world_pose(chains.right.forearm).origin
	var hand=world_pose(chains.right.hand).origin
	if shoulder.distance_to(point)>=shoulder.distance_to(elbow)+elbow.distance_to(hand)-.005: return
	hand_error=0; solve("right",point)
	# Roll the actual palm toward the receiver, using this rig's finger axis.
	var hand_index=int(chains.right.hand)
	var finger=-1
	for child in rig.get_bone_children(hand_index):
		if "index1" in rig.get_bone_name(child).to_lower(): finger=child; break
	if finger>=0:
		var palm=world_pose(hand_index); var along=(world_pose(finger).origin-palm.origin).normalized()
		var desired: Vector3=target.axis
		if along.length_squared()>.1: orient(hand_index,Basis(Quaternion(along,desired))*palm.basis.orthonormalized())
		# Source low-poly aunt has an index chain; curl only existing joints.
		var joint=finger
		for bend in [0.65,0.85,0.55]:
			var children=rig.get_bone_children(joint)
			if children.is_empty(): break
			var at=world_pose(joint); var next=int(children[0])
			var direction=(world_pose(next).origin-at.origin).normalized()
			var axis=direction.cross(point-at.origin).normalized()
			if axis.length_squared()>.1: orient(joint,Basis(axis,bend)*at.basis.orthonormalized())
			joint=next
	contact_error=world_pose(hand_index).origin.distance_to(point)
	# Hold the same real forearm with the other hand when it is reachable.
	if chains.has("left"):
		var second=point-target.axis*.075
		var left_shoulder=world_pose(chains.left.arm).origin
		var left_elbow=world_pose(chains.left.forearm).origin
		var left_hand=world_pose(chains.left.hand).origin
		if left_shoulder.distance_to(second)<left_shoulder.distance_to(left_elbow)+left_elbow.distance_to(left_hand)-.005: solve("left",second)

func contact_surface(aunt_shoulder: Vector3=Vector3.INF) -> Dictionary:
	if not receiver or not chains.has("right") or not is_instance_valid(rig): return {}
	if not observed_poses.has(chains.right.forearm) or not observed_poses.has(chains.right.hand): return {}
	var elbow=observed_world_pose(chains.right.forearm).origin; var hand=observed_world_pose(chains.right.hand).origin
	var axis=(hand-elbow).normalized()
	# Anchor is a real skeleton forearm point, not a camera-space overlay.
	var owner=contact_owner.get_ref() if contact_owner else null
	var normal=(aunt_shoulder-elbow.lerp(hand,.62)).normalized() if aunt_shoulder.is_finite() else owner.contact_normal(elbow.lerp(hand,.62)) if owner else Vector3.ZERO
	if normal.length_squared()<.1: return {}
	return {"point":elbow.lerp(hand,.62)+normal*.035,"axis":axis,"elbow":elbow,"hand":hand}

func capture_rendered_pose():
	# SkeletonModifier3D restores working poses after skinning. Capture the
	# final blended transforms while skeleton_updated exposes the rendered pose.
	observed_poses.clear()
	for side in chains:
		for part in ["arm","forearm","hand"]:
			var index=int(chains[side][part]); observed_poses[index]=world_pose(index)
	observed_at=Time.get_ticks_msec()
	rendered_rig_transform=rig.global_transform
	rendered_serial+=1
func observed_world_pose(index: int) -> Transform3D:
	return observed_poses.get(index,Transform3D.IDENTITY)
func has_recent_pose() -> bool:
	return observed_at>=0 and Time.get_ticks_msec()-observed_at<=120