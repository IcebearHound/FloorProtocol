extends RefCounted
## Merge only static apartment BoxMeshes with world-space materials.
## Keep source nodes (and all collisions) for interaction paths and QA toggles.
const CELL=Vector3(8,4,8)

static func safe_material(material: Material) -> bool:
	if not material or material.next_pass: return false
	# This opaque shader uses only world position and transformed normals.
	if material is ShaderMaterial:
		return material.shader and material.shader.resource_path=="res://assets/materials/apartment_terrazzo.gdshader"
	if not material is StandardMaterial3D: return false
	return material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not material.grow and not material.proximity_fade_enabled and material.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_DISABLED and (not material.uv1_triplanar or material.uv1_world_triplanar) and (not material.uv2_triplanar or material.uv2_world_triplanar)

static func apply(map: Node3D) -> Dictionary:
	# Compatibility selects a limited set of lights per object. Merging its
	# bounds changes that selection; keep its original lighting and geometry.
	if RenderingServer.get_current_rendering_method()!="forward_plus":
		return {"sources":0,"surfaces":0,"batches":0,"reason":"preserve_per_object_lighting"}
	var apartment=map.get_node_or_null("Buildings/NPCResidence")
	if not apartment: return {}
	if apartment.has_node("SurfaceBatches"): return apartment.get_meta("surface_batches",{})
	var holder=Node3D.new(); holder.name="SurfaceBatches"; apartment.add_child(holder)
	var inverse=apartment.global_transform.affine_inverse()
	var groups={}; var sources=[]; var source_surfaces=0
	var started=Time.get_ticks_usec()
	for node in apartment.find_children("*","MeshInstance3D",true,false):
		if not node.mesh is BoxMesh or not node.is_visible_in_tree() or node.skin: continue
		if node.material_overlay or node.transparency!=0 or node.visibility_range_begin!=0: continue
		if not node.find_children("*","VisualInstance3D",true,false).is_empty(): continue
		var parent: Node=node; var moving=false
		while parent!=apartment:
			if parent.get_script()!=null or parent.get_meta("hinge",false) or parent is CollisionObject3D or "door" in str(parent.name).to_lower() or parent.name in [&"RenderBatches",&"SurfaceBatches"]:
				moving=true; break
			parent=parent.get_parent()
		if moving: continue
		var pose: Transform3D=inverse*node.global_transform
		if pose.basis.determinant()<=0 or not pose.basis.is_conformal(): continue
		var mat=node.get_active_material(0)
		if not safe_material(mat): continue
		var bounds: AABB=pose*node.mesh.get_aabb(); var cell=(bounds.get_center()/CELL).floor()
		var geometry_key=[cell,node.layers,node.cast_shadow,node.ignore_occlusion_culling,node.gi_mode,node.extra_cull_margin,node.lod_bias,node.visibility_range_end,node.visibility_range_end_margin,node.visibility_range_fade_mode]
		for surface in node.mesh.get_surface_count():
			var key=geometry_key+[mat.get_instance_id()]
			if not groups.has(key): groups[key]=[]
			groups[key].append([node,surface,pose])
	for key in groups:
		var rows: Array=groups[key]
		if rows.size()<3: continue
		var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center: Vector3=key[0]*CELL+CELL*.5
		for row in rows:
			var pose: Transform3D=row[2]; pose.origin-=center
			st.append_from(row[0].mesh,row[1],pose)
		st.set_material(rows[0][0].get_active_material(rows[0][1]))
		var batch=MeshInstance3D.new(); batch.mesh=st.commit(); batch.position=center
		batch.layers=key[1]; batch.cast_shadow=key[2]; batch.ignore_occlusion_culling=key[3]
		batch.gi_mode=key[4]; batch.extra_cull_margin=key[5]; batch.lod_bias=key[6]
		# Compensate for the actual bounding-center shift, including long walls
		# that cross cells, so no source disappears earlier than its old cutoff.
		var offset=0.0; var batch_center: Vector3=center+batch.mesh.get_aabb().get_center()
		for row in rows:
			var bounds: AABB=row[2]*row[0].mesh.get_aabb()
			offset=maxf(offset,bounds.get_center().distance_to(batch_center))
		batch.visibility_range_end=key[7]+offset if key[7]>0 else 0.0
		batch.visibility_range_end_margin=key[8]; batch.visibility_range_fade_mode=key[9]
		var batch_sources=[]
		for row in rows:
			sources.append(row[0]); source_surfaces+=1; batch_sources.append(apartment.get_path_to(row[0]))
		batch.set_meta("source_paths",batch_sources)
		holder.add_child(batch)
	if sources.is_empty():
		holder.free(); return {"sources":0,"surfaces":0,"batches":0}
	var paths=[]
	for source in sources:
		paths.append(apartment.get_path_to(source)); source.hide()
	holder.set_meta("source_paths",paths)
	var result={"sources":sources.size(),"surfaces":source_surfaces,"batches":holder.get_child_count(),"build_ms":(Time.get_ticks_usec()-started)/1000.0}
	apartment.set_meta("surface_batches",result)
	return result

static func set_enabled(map: Node3D,enabled: bool):
	var apartment=map.get_node("Buildings/NPCResidence")
	var holder=apartment.get_node_or_null("SurfaceBatches")
	if not holder: return
	holder.visible=enabled
	for path in holder.get_meta("source_paths",[]): apartment.get_node(path).visible=not enabled
