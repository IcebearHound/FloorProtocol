extends Node3D
## Extract original skinned left-arm triangles, preserving Skin and materials.
## Render in the shared world depth buffer; no own-world equipment overlay.
var player_ref: WeakRef
var rig: Skeleton3D
var copies=[]
var error=""
var source_avatar_id=0
var surfaces=[]
var observed_at=-1
func setup(p,source_rig: Skeleton3D,side: String="left",hand_only: bool=false) -> bool:
	player_ref=weakref(p); rig=source_rig; source_avatar_id=p.avatar.model.get_instance_id()
	name="InvitationOriginalPlayerForearm"; p.add_child(self)
	for source in p.avatar.model.find_children("*","MeshInstance3D",true,false):
		if not source.mesh or not source.skin: continue
		var allowed={}
		for bind in source.skin.get_bind_count():
			var bone=source.skin.get_bind_bone(bind)
			if bone<0: bone=rig.find_bone(source.skin.get_bind_name(bind))
			if bone<0 or bone>=rig.get_bone_count(): continue
			var low=rig.get_bone_name(bone).to_lower()
			if side+"hand" in low or (not hand_only and (side+"forearm" in low)): allowed[bind]=true
		if allowed.is_empty(): continue
		var arm_mesh=ArrayMesh.new()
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
				for influence_index in stride:
					var index=vertex*stride+influence_index
					if allowed.has(bones[index]): amount+=float(weights[index])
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
			arm_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.mesh.surface_get_format(surface))
			arm_mesh.surface_set_material(arm_mesh.get_surface_count()-1,source.get_active_material(surface))
			surfaces.append({"vertices":vertices,"bones":bones,"weights":weights,"indices":selected,"skin":source.skin,"stride":stride})
		if arm_mesh.get_surface_count()==0: continue
		var copy=MeshInstance3D.new(); add_child(copy); copy.mesh=arm_mesh; copy.skin=source.skin; copy.skeleton=rig.get_path(); copy.layers=1
		copy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		copy.global_transform=source.global_transform
		copies.append({"copy":copy,"source":weakref(source)})
	if copies.is_empty(): error="Original player Skin/bone triangle mapping unavailable"; return false
	rig.skeleton_updated.connect(capture_rendered_surface)
	return true
func _process(_delta):
	for row in copies:
		var source=row.source.get_ref()
		if is_instance_valid(source): row.copy.global_transform=source.global_transform
func skinned_world(row: Dictionary,index: int) -> Vector3:
	var vertex: Vector3=row.vertices[index]; var point=Vector3.ZERO
	for k in int(row.stride):
		var slot=index*int(row.stride)+k; var weight=float(row.weights[slot])
		if weight<=.00001: continue
		var bind=int(row.bones[slot]); var bone=row.skin.get_bind_bone(bind)
		if bone<0: bone=rig.find_bone(row.skin.get_bind_name(bind))
		if bone<0: continue
		point+=(rig.get_bone_global_pose(bone)*row.skin.get_bind_pose(bind)*vertex)*weight
	return rig.global_transform*point
func surface_target(reference: Vector3) -> Dictionary:
	if not is_instance_valid(rig) or observed_at<0 or Time.get_ticks_msec()-observed_at>120: return {}
	var best=INF; var result={}
	for row in surfaces:
		var cache=row.get("rendered_vertices",{})
		for triangle in int(row.indices.size()/3):
			var indices=[int(row.indices[triangle*3]),int(row.indices[triangle*3+1]),int(row.indices[triangle*3+2])]
			for index in indices:
				if not cache.has(index): return {}
			var a: Vector3=cache[indices[0]]; var b: Vector3=cache[indices[1]]; var c: Vector3=cache[indices[2]]
			var point=closest_triangle(reference,a,b,c); var distance=point.distance_squared_to(reference)
			if distance<best: best=distance; result={"point":point,"normal":(b-a).cross(c-a).normalized()}
	# A source/bind transform mismatch cannot become a fabricated contact point.
	if best>.10*.10: error="Original skinned forearm surface mapping not near real forearm"; return {}
	return result
func closest_triangle(p: Vector3,a: Vector3,b: Vector3,c: Vector3) -> Vector3:
	var ab=b-a; var ac=c-a; var ap=p-a; var d1=ab.dot(ap); var d2=ac.dot(ap)
	if d1<=0 and d2<=0: return a
	var bp=p-b; var d3=ab.dot(bp); var d4=ac.dot(bp)
	if d3>=0 and d4<=d3: return b
	var vc=d1*d4-d3*d2
	if vc<=0 and d1>=0 and d3<=0: return a+ab*(d1/(d1-d3))
	var cp=p-c; var d5=ab.dot(cp); var d6=ac.dot(cp)
	if d6>=0 and d5<=d6: return c
	var vb=d5*d2-d1*d6
	if vb<=0 and d2>=0 and d6<=0: return a+ac*(d2/(d2-d6))
	var va=d3*d6-d5*d4
	if va<=0 and d4-d3>=0 and d5-d6>=0: return b+(c-b)*((d4-d3)/((d4-d3)+(d5-d6)))
	var sum=va+vb+vc
	if absf(sum)<.0000001: return a
	return a+ab*(vb/sum)+ac*(vc/sum)

func skinned_world_with_capture_cache(row: Dictionary,index: int,pose_cache: Dictionary,bind_cache: Dictionary) -> Vector3:
	var vertex: Vector3=row.vertices[index]; var point=Vector3.ZERO
	for k in int(row.stride):
		var slot=index*int(row.stride)+k; var weight=float(row.weights[slot])
		if weight<=.00001: continue
		var bind=int(row.bones[slot])
		if not bind_cache.has(bind):
			var lookup_bone=row.skin.get_bind_bone(bind)
			if lookup_bone<0: lookup_bone=rig.find_bone(row.skin.get_bind_name(bind))
			bind_cache[bind]={"bone":lookup_bone}
			if lookup_bone>=0: bind_cache[bind]["pose"]=row.skin.get_bind_pose(bind)
		var binding=bind_cache[bind]; var bone=int(binding.bone)
		if bone<0: continue
		if not pose_cache.has(bone): pose_cache[bone]=rig.get_bone_global_pose(bone)
		var bone_pose: Transform3D=pose_cache[bone]; var bind_pose: Transform3D=binding.pose
		point+=(bone_pose*bind_pose*vertex)*weight
	return rig.global_transform*point

func capture_rendered_surface():
	# Match the original Skin at the final blended skeleton update; reading
	# bone poses later from the host tick would miss temporary modifier poses.
	# Local caches exist only during this synchronous original capture signal.
	# No await or pose mutation occurs between these same-pass matrix reads.
	var pose_cache={}
	for row in surfaces:
		var vertices={}; var bind_cache={}
		for index in row.indices:
			if not vertices.has(int(index)): vertices[int(index)]=skinned_world_with_capture_cache(row,int(index),pose_cache,bind_cache)
		row["rendered_vertices"]=vertices
	observed_at=Time.get_ticks_msec()
