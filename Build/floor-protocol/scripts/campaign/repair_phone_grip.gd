extends "res://scripts/actor_equipment.gd"
## Work-order handset uses the existing visitor skin, evaluated after animation.
const CLEARANCE=.0015
var handset: Node3D
var handset_bounds: AABB
var lens=Vector3.ZERO
var presenting=false
var snapshot={}
var forearm_skin=[]

func configure(avatar: Node3D,phone: Node3D):
	actor=avatar; rig=avatar.skeleton; handset=phone; name="RepairPhoneGrip"
	var found={}
	for bone in rig.get_bone_count():
		var part=avatar.Motion.tag(rig.get_bone_name(bone))
		if part.begins_with("right_"): found[part.trim_prefix("right_")]=bone
	if not found.has("arm") or not found.has("forearm") or not found.has("hand"): return
	chains.right=found
	cache_palms()
	cache_forearm()
	# AssetLibrary.bounds traverses LOCAL node transforms, not world transforms.
	handset_bounds=library.bounds(phone,phone.transform.affine_inverse())
	rig.add_child(self)
	set_process(false) # This NPC has no player equipment/first-person arm update.
	rig.skeleton_updated.connect(sync_handset)

func cache_forearm():
	var meshes=[]; actor.Motion.collect_meshes(actor.model,meshes)
	for mesh in meshes:
		if not mesh.skin or mesh.get_node_or_null(mesh.skeleton)!=rig: continue
		var indices=[]
		for slot in mesh.skin.get_bind_count():
			var bone=mesh.skin.get_bind_bone(slot)
			indices.append(rig.find_bone(mesh.skin.get_bind_name(slot)) if bone<0 else bone)
		for surface in mesh.mesh.get_surface_count():
			var arrays=mesh.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
			if bones==null or weights==null: continue
			var stride=int(bones.size()/vertices.size())
			for v in vertices.size():
				var amount=0.0; var parts=[]
				for j in stride:
					var slot=int(bones[v*stride+j]); var weight=float(weights[v*stride+j]); var bone=int(indices[slot])
					if weight>.0001 and bone>=0: parts.append([bone,mesh.skin.get_bind_pose(slot)*vertices[v],weight])
					if bone==int(chains.right.forearm): amount+=weight
				if amount>=.5: forearm_skin.append(parts)

func _process_modification():
	if not presenting or not is_instance_valid(handset) or not chains.has("right"): return
	# Keep the offer inside the real arm's reach, with the elbow below the phone.
	hand_error=0
	var side=signf(actor.to_local(world_pose(chains.right.arm).origin).x)
	solve("right",actor.to_global(Vector3(side*.23,1.34,.30)))
	var outward=(lens-world_pose(chains.right.hand).origin).normalized()
	var up=(Vector3.UP-outward*Vector3.UP.dot(outward)).normalized()
	var frame=Basis(outward,up,outward.cross(up)).orthonormalized()
	orient(chains.right.hand,frame*palms.right.frame.inverse())
	# This source rig shares one Index chain across its four fingers. Fold that
	# existing chain behind the rear shell, rather than leaving a flat wave.
	for finger in palms.right.fingers:
		orient(finger[0],Basis(frame.z,[0,.28,.65,.40][finger[1]])*world_pose(finger[0]).basis.orthonormalized())

func palm_points(side: String,basis: Basis) -> PackedVector3Array:
	var wrist=world_pose(chains[side].hand); var inverse=basis.inverse()
	var points=PackedVector3Array(); var poses={}
	for vertex in palms[side].skin:
		var point=Vector3.ZERO; var total=0.0
		for part in vertex:
			if not poses.has(part[0]):
				var bone=world_pose(part[0]); bone.origin-=wrist.origin
				poses[part[0]]=bone
			point+=(poses[part[0]]*part[1])*part[2]; total+=float(part[2])
		if total>0: points.append(inverse*(point/total))
	if points.is_empty():
		for point in palms[side].points: points.append(inverse*(wrist.basis*point))
	return points

func sync_handset():
	if not presenting or not is_instance_valid(handset) or not chains.has("right"): return
	# skeleton_updated exposes the final skinned pose, including animation blends.
	var wrist=world_pose(chains.right.hand)
	var frame=wrist.basis.orthonormalized()*palms.right.frame
	var basis=Basis(-frame.z,frame.y,frame.x).orthonormalized()
	var hand_box=palm_bounds("right",basis)
	# Support the rear housing on the complete original hand's front surface.
	# All fingers remain behind the glass, rather than selecting a centre point
	# that leaves the thumb or fingertips inside the thin housing.
	var offset=Vector3(hand_box.get_center().x,hand_box.get_center().y,hand_box.end.z+CLEARANCE)-Vector3(handset_bounds.get_center().x,handset_bounds.position.y+.055,handset_bounds.position.z)
	# A rolled forearm may rise above the wrist during a turn. Keep the lower
	# housing above its actual skin, rather than allowing it through the glass.
	var forearm_top=-INF; var poses={}; var inverse=basis.inverse()
	for vertex in forearm_skin:
		var point=Vector3.ZERO
		for part in vertex:
			if not poses.has(part[0]):
				var bone=world_pose(part[0]); bone.origin-=wrist.origin; poses[part[0]]=bone
			point+=(poses[part[0]]*part[1])*part[2]
		forearm_top=maxf(forearm_top,(inverse*point).y)
	if is_finite(forearm_top): offset.y=maxf(offset.y,forearm_top+CLEARANCE-handset_bounds.position.y)
	handset.global_transform=Transform3D(basis,wrist.origin+basis*offset)
	snapshot={"frame":Engine.get_process_frames(),"hand":wrist,"phone":handset.global_transform,"clearance":offset.z+handset_bounds.position.z-hand_box.end.z,"hand_error":hand_error,"points":palm_points("right",basis)}
