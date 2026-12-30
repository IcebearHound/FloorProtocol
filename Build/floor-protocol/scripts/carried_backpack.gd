extends Node3D
## Follow final evaluated chest pose, including crouch, death and costume swaps.
const ASSET="res://assets/library/survival/Backpack.gltf"
var player
var rig: Skeleton3D
var bone=-1
var bone_offset=Transform3D.IDENTITY
var chest_pose=Transform3D.IDENTITY
func _ready():
	var model=load(ASSET).instantiate(); add_child(model)
	model.rotation.y=PI # Shoulder straps face the wearer's torso.
	var box=preload("res://scripts/asset_library.gd").new().bounds(model)
	var factor=.44/box.size.y
	model.scale*=factor; model.position-=box.get_center()*factor
	set_meta("asset_source","Survival PSX / Survival/Models/Survival.dae :: Backpack")
	process_priority=110
func _process(_delta: float):
	if not is_instance_valid(player) or not is_instance_valid(player.avatar): hide(); return
	var next=player.avatar.skeleton as Skeleton3D
	if next!=rig: bind_rig(next)
	visible=is_instance_valid(rig) and bone>=0 and not player.hidden and not player.captured
	# Resting unshoulders the bag; its harness must not pierce the
	# backrest, or prop the sleeper up above the mattress.
	if is_instance_valid(player.equipment) and player.equipment.rest_motion: visible=false
	# A full-size pack is stowed before entering an enclosed seat. Keep
	# the equipped inventory intact and restore the harness on landing.
	if player.traversing and player.avatar.locomotion=="seated":
		visible=false
		return
	for mesh in find_children("*","MeshInstance3D",true,false):
		preload("res://scripts/render_layers.gd").set_mask(mesh,4 if player.local else 1)
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if player.local else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# The temporary modifiers are already undone outside skeleton_updated.
	# Follow movement between skin updates without re-reading the base pose.
	if visible: global_transform=rig.global_transform*chest_pose
func bind_rig(next: Skeleton3D):
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(sync_pose): rig.skeleton_updated.disconnect(sync_pose)
	rig=next; bone=-1
	if not is_instance_valid(rig): return
	var score=-1
	for i in rig.get_bone_count():
		var tag=player.avatar.Motion.tag(rig.get_bone_name(i))
		var rank=2 if tag=="chest" else 1 if tag=="spine" else -1
		if rank>score or (rank==score and rank>=0 and rig.get_bone_global_rest(i).origin.y>rig.get_bone_global_rest(bone).origin.y): bone=i; score=rank
	if bone<0: return
	# Calibrate against rest pose, never the current animated/crouched pose.
	var model=player.avatar.model
	var in_model=Transform3D.IDENTITY; var cursor: Node3D=rig
	while cursor!=model:
		in_model=cursor.transform*in_model; cursor=cursor.get_parent() as Node3D
	var rest_rig: Transform3D=model.get_meta("equipment_rest_transform",model.transform)*in_model
	var rest=rest_rig*rig.get_bone_global_rest(bone)
	# The GLTF centre includes 24 cm of empty space inside the shoulder
	# loops. Put its flat rear face on the back, not a second bag-depth away.
	var desired=Transform3D(Basis.IDENTITY,rest.origin+Vector3(0,-.045,-.11))
	bone_offset=rest.affine_inverse()*desired
	rig.skeleton_updated.connect(sync_pose)
	sync_pose()
func sync_pose():
	if is_inside_tree() and is_instance_valid(rig) and rig.is_inside_tree() and bone>=0:
		chest_pose=rig.get_bone_global_pose(bone)*bone_offset
		global_transform=rig.global_transform*chest_pose
func _exit_tree():
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(sync_pose): rig.skeleton_updated.disconnect(sync_pose)
