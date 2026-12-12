extends RefCounted
## Static floor geometry only. Door hinges, actors and movable objects retain
## their original render instances; all collision and interaction nodes stay.
static func apply(map: Node3D):
	# Compatibility's per-object light limit changes the illumination of merged
	# walls as the moving cabin light crosses their enlarged bounds.
	if RenderingServer.get_current_rendering_method()!="forward_plus": return
	var apartment=map.get_node_or_null("Buildings/NPCResidence")
	if not apartment or apartment.has_node("RenderBatches"): return
	var groups={}; var inverse=apartment.global_transform.affine_inverse()
	for mesh in apartment.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or mesh.mesh.get_surface_count()!=1 or mesh.skin or not mesh.is_visible_in_tree(): continue
		if not mesh.find_children("*","GeometryInstance3D",true,false).is_empty(): continue
		var parent: Node=mesh; var moving=false
		while parent!=apartment:
			if parent.get_meta("hinge",false) or parent is CharacterBody3D or parent is RigidBody3D or parent.get_script()!=null or "door" in str(parent.name).to_lower(): moving=true; break
			parent=parent.get_parent()
		if moving: continue
		var mat=mesh.get_active_material(0)
		if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.next_pass or mat.uv1_triplanar or mat.uv2_triplanar: continue
		var pose=inverse*mesh.global_transform
		if pose.basis.determinant()<=0: continue
		var bounds=pose*mesh.mesh.get_aabb(); var cell=(bounds.get_center()/Vector3(8,4,8)).floor()
		var key=[cell,mat.get_instance_id(),mesh.layers,mesh.cast_shadow,mesh.visibility_range_end]
		if not groups.has(key): groups[key]=[]
		groups[key].append([mesh,pose])
	var holder=Node3D.new(); holder.name="RenderBatches"; apartment.add_child(holder)
	var hidden=0
	for key in groups:
		var rows=groups[key]
		if rows.size()<3: continue
		var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center=key[0]*Vector3(8,4,8)+Vector3(4,2,4)
		for row in rows:
			var pose: Transform3D=row[1]; pose.origin-=center
			st.append_from(row[0].mesh,0,pose)
		st.set_material(rows[0][0].get_active_material(0))
		var batch=MeshInstance3D.new(); batch.mesh=st.commit(); batch.position=center; batch.layers=key[2]; batch.cast_shadow=key[3]
		batch.visibility_range_end=key[4]+12 if key[4]>0 else 0; batch.visibility_range_end_margin=4; holder.add_child(batch)
		for row in rows: row[0].hide(); hidden+=1
	apartment.set_meta("render_batch_sources",hidden); apartment.set_meta("render_batch_count",holder.get_child_count())
