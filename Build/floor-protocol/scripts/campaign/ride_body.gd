extends Node3D
## One view skin per local resident. The full resident stays on layer 4 for
## shadows, reflections and selfies. The eye sees this layer-2 subset of
## the very same Skeleton3D, including the live grip, feet and pillion IK.
var rig_id=0
var pieces=[]

func fitted(e) -> bool:
	if rig_id!=e.rig.get_instance_id(): return false
	for part in pieces:
		var source=part.source.get_ref()
		if not is_instance_valid(source) or source.mesh!=part.mesh or source.skin!=part.skin: return false
	return true

func member(e,bone: int) -> bool:
	if bone<0 or bone>=e.rig.get_bone_count(): return false
	if e.actor.Motion.tag(e.rig.get_bone_name(bone)) in ["hips","spine"]: return true
	for chain in e.chains.values():
		if e.belongs_to(bone,chain.arm): return true
		if chain.has("thigh") and e.belongs_to(bone,chain.thigh): return true
	return false

func fit(e):
	for part in pieces: part.copy.free()
	pieces.clear()
	rig_id=e.rig.get_instance_id()
	var sources=[]
	e.actor.Motion.collect_meshes(e.actor.model,sources)
	for source in sources:
		if not source.mesh or not source.skin or source.get_node_or_null(source.skeleton)!=e.rig: continue
		var allowed=PackedByteArray()
		for bind in source.skin.get_bind_count():
			var bone=source.skin.get_bind_bone(bind)
			if bone<0: bone=e.rig.find_bone(source.skin.get_bind_name(bind))
			allowed.append(int(member(e,bone)))
		var cut=e.select_skin(source,allowed)
		if cut.surfaces.is_empty(): continue
		var copy=MeshInstance3D.new()
		copy.name="RiderPart"+str(pieces.size())
		copy.set_meta("optical_only",true)
		copy.layers=2
		copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		add_child(copy)
		copy.skeleton=copy.get_path_to(e.rig)
		copy.skin=source.skin; copy.mesh=cut.mesh
		pieces.append({"source":weakref(source),"mesh":source.mesh,"skin":source.skin,"copy":copy,"surfaces":cut.surfaces})

func follow(e):
	if not is_instance_valid(e) or not is_instance_valid(e.rig):
		hide(); return
	if not fitted(e): fit(e)
	for part in pieces:
		var source=part.source.get_ref()
		var copy: MeshInstance3D=part.copy
		copy.visible=source.is_visible_in_tree()
		if not copy.visible: continue
		if copy.global_transform!=source.global_transform: copy.global_transform=source.global_transform
		for i in part.surfaces.size():
			var material=source.get_active_material(part.surfaces[i])
			if material!=copy.get_active_material(i): copy.set_surface_override_material(i,material)
	visible=not pieces.is_empty()
