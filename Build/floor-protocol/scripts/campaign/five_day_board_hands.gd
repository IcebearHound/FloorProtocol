extends SkeletonModifier3D
## Reuse the player's equipment IK and original Skin. A single world kit
## follows final palm surfaces; no held-prop factory or replacement hands.
var _boards: WeakRef
var boards:
	get: return _boards.get_ref() if _boards else null
var player
var equipment
var rig: Skeleton3D
var arms: Node3D
var copies=[]
const Cuff=preload("res://scripts/campaign/insulating_cuff.gd")
var sleeves={}

func build(owner,p):
	_boards=weakref(owner); player=p; equipment=p.equipment; rig=equipment.rig
	name="EmergencyBoardHandContacts"
	rig.skeleton_updated.connect(capture)

func usable() -> bool:
	return boards!=null and boards.w!=null and is_instance_valid(player) and player.inventory.equipped=="window_boards" and is_instance_valid(equipment) and player.equipment==equipment and equipment.rig==rig and boards.carrying(boards.w.c.public,player.peer_id) and not player.downed and not player.hidden and not player.captured and not player.traversing

func _process_modification_with_delta(_delta: float):
	if not usable(): return
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): return
	var basis=player.avatar.global_basis.orthonormalized()
	var low=Vector3(.145,1.055-(.36 if player.crouching else 0.),.295)
	equipment.solve("left",player.avatar.to_global(low))
	open_hand("left",basis.y,basis.z)
	var pose=boards.pushing_pose(player,equipment)
	var chain=equipment.chains.right
	var target=pose*Vector3(-.151,-.032,-boards.TOP)
	# Work back from an actual point on the skinned palm, not the wrist
	# bone. Both hands remain on the original rig even in first person.
	var normal=pose.basis.z
	var fingers=pose.basis.y
	open_hand("right",normal,fingers)
	var contact=equipment.palm_contact("right",pose.basis,2,1.)
	var wrist=target-pose.basis*contact
	equipment.reach_with_clavicle(chain,wrist)
	equipment.solve("right",wrist)
	open_hand("right",normal,fingers)

func open_hand(side: String,normal: Vector3,fingers: Vector3):
	var frame=Basis(normal,fingers,normal.cross(fingers))
	equipment.orient(equipment.chains[side].hand,frame*equipment.palms[side].frame.inverse())
	for digit in equipment.palms[side].fingers:
		rig.reset_bone_pose(digit[0])

func capture():
	if not usable():
		if is_instance_valid(arms): arms.hide()
		return
	boards.bind_hands(player,equipment)
	update_arms()
	if not is_instance_valid(arms) or not arms.visible: return
	for side in ["left","right"]:
		if not equipment.chains.has(side) or not equipment.palms.has(side): continue
		if not sleeves.has(side): sleeves[side]=Cuff.install(arms)
		var bones=equipment.chains[side]
		var wrist=equipment.world_pose(bones.hand)
		var elbow=equipment.world_pose(bones.forearm).origin
		var shoulder=equipment.world_pose(bones.arm).origin
		var across=(wrist.basis.orthonormalized()*equipment.palms[side].frame).x
		Cuff.align(sleeves[side][0],wrist.origin,elbow,across,.232)
		Cuff.align(sleeves[side][1],elbow,shoulder,across,.271)

func arm_bone(bone: int) -> bool:
	for side in equipment.chains:
		var current=bone
		while current>=0:
			if current==int(equipment.chains[side].arm): return true
			current=rig.get_bone_parent(current)
	return false

func extract(source: MeshInstance3D) -> Dictionary:
	var mesh=ArrayMesh.new(); var surfaces=[]; var allowed={}
	for bind in source.skin.get_bind_count():
		var bone=source.skin.get_bind_bone(bind)
		if bone<0: bone=rig.find_bone(source.skin.get_bind_name(bind))
		if bone>=0 and bone<rig.get_bone_count() and arm_bone(bone): allowed[bind]=true
	for surface in source.mesh.get_surface_count():
		if source.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
		var arrays=source.mesh.surface_get_arrays(surface)
		var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
		if vertices==null or vertices.is_empty() or bones==null or weights==null: continue
		var stride=int(bones.size()/vertices.size())
		if stride not in [4,8] or weights.size()!=bones.size(): continue
		var keep={}
		for vertex in vertices.size():
			var amount=0.0
			for influence in stride:
				var slot=vertex*stride+influence
				if allowed.has(int(bones[slot])): amount+=float(weights[slot])
			if amount>.5: keep[vertex]=true
		var indices=arrays[Mesh.ARRAY_INDEX]
		if indices==null or indices.is_empty():
			indices=PackedInt32Array()
			for vertex in vertices.size(): indices.append(vertex)
		var selected=PackedInt32Array()
		for triangle in int(indices.size()/3):
			var a=int(indices[triangle*3]); var b=int(indices[triangle*3+1]); var c=int(indices[triangle*3+2])
			if keep.has(a) and keep.has(b) and keep.has(c): selected.append_array(PackedInt32Array([a,b,c]))
		if selected.is_empty(): continue
		arrays=arrays.duplicate(); arrays[Mesh.ARRAY_INDEX]=selected
		preload("res://scripts/campaign/palm_relief.gd").mark(source.mesh,surface,arrays)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.mesh.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(mesh.get_surface_count()-1,source.get_active_material(surface)); surfaces.append(surface)
	return {"mesh":mesh,"surfaces":surfaces}

func build_arms():
	arms=Node3D.new(); arms.name="EmergencyOriginalSkinArms"; player.add_child(arms)
	var sources=[]; player.avatar.Motion.collect_meshes(player.avatar.model,sources)
	for source in sources:
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=rig: continue
		var extracted=extract(source)
		if extracted.mesh.get_surface_count()==0: continue
		var copy=MeshInstance3D.new(); arms.add_child(copy); copy.mesh=extracted.mesh; copy.skin=source.skin; copy.skeleton=copy.get_path_to(rig)
		copy.layers=1; copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; copy.global_transform=source.global_transform
		copies.append({"source":weakref(source),"copy":copy,"mesh":source.mesh,"skin":source.skin,"surfaces":extracted.surfaces})

func update_arms():
	var visible=usable() and player.local and not player.dev_third_person and player.get_viewport().get_camera_3d()==player.camera and player.avatar.is_visible_in_tree()
	if visible and not is_instance_valid(arms): build_arms()
	if not is_instance_valid(arms): return
	arms.visible=visible
	if not visible: return
	for row in copies:
		var source=row.source.get_ref(); var copy: MeshInstance3D=row.copy
		if not is_instance_valid(source): copy.hide(); continue
		if row.mesh!=source.mesh or row.skin!=source.skin:
			var extracted=extract(source); copy.mesh=extracted.mesh; copy.skin=source.skin
			row.mesh=source.mesh; row.skin=source.skin; row.surfaces=extracted.surfaces
		copy.global_transform=source.global_transform; copy.visible=source.is_visible_in_tree()
		for surface in row.surfaces.size(): copy.set_surface_override_material(surface,source.get_active_material(row.surfaces[surface]))

func _process(_delta: float): update_arms()
func _exit_tree():
	if is_instance_valid(arms): arms.queue_free()
