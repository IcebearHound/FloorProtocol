extends RefCounted
## Static floor geometry only. Door hinges, actors and movable objects retain
## their original render instances; all collision and interaction nodes stay.
# Geometry only: neither the tint nor the receiving/shadow settings
# belong to the box. Non-standard meshes still go through SurfaceTool.
static func plain_box(mesh: Mesh) -> bool:
	var box=mesh as BoxMesh
	return (box!=null and box.get_script()==null and not box.flip_faces and not box.add_uv2
		and box.subdivide_width==0 and box.subdivide_height==0 and box.subdivide_depth==0)

static func merge_original(rows: Array,center: Vector3) -> ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		var pose: Transform3D=row[2]; pose.origin-=center
		st.append_from(row[0].mesh,row[1],pose)
	st.set_material(rows[0][0].get_active_material(rows[0][1]))
	return st.commit()

# The source apartment has thousands of separate box resources. append_from
# reads the mesh buffers back even when only the placement differs. Keep the
# native basis transform (including tangents), then translate that exact
# template in source order. Cache only for the duration of this pass.
static func merge(rows: Array,center: Vector3,templates: Dictionary) -> ArrayMesh:
	for row in rows:
		if not plain_box(row[0].mesh): return merge_original(rows,center)
	var points=PackedVector3Array(); var normals=PackedVector3Array()
	var tangents=PackedFloat32Array(); var uv=PackedVector2Array(); var indices=PackedInt32Array()
	for row in rows:
		var box: BoxMesh=row[0].mesh
		var pose: Transform3D=row[2]
		var key=[box.size,pose.basis]
		if not templates.has(key):
			var st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(box,0,Transform3D(pose.basis,Vector3.ZERO))
			templates[key]=st.commit_to_arrays()
		var faces: Array=templates[key]
		var offset=points.size()
		points.append_array(Transform3D(Basis.IDENTITY,pose.origin-center)*faces[Mesh.ARRAY_VERTEX])
		normals.append_array(faces[Mesh.ARRAY_NORMAL])
		tangents.append_array(faces[Mesh.ARRAY_TANGENT])
		uv.append_array(faces[Mesh.ARRAY_TEX_UV])
		for index in faces[Mesh.ARRAY_INDEX]: indices.append(offset+index)
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points; arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents; arrays[Mesh.ARRAY_TEX_UV]=uv; arrays[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,rows[0][0].get_active_material(0))
	return result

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
		groups[key].append([mesh,0,pose])
	var holder=Node3D.new(); holder.name="RenderBatches"; apartment.add_child(holder)
	var hidden=0; var templates={}
	for key in groups:
		var rows=groups[key]
		if rows.size()<3: continue
		var center=key[0]*Vector3(8,4,8)+Vector3(4,2,4)
		var batch=MeshInstance3D.new(); batch.mesh=merge(rows,center,templates); batch.position=center; batch.layers=key[2]; batch.cast_shadow=key[3]
		batch.visibility_range_end=key[4]+12 if key[4]>0 else 0; batch.visibility_range_end_margin=4; holder.add_child(batch)
		for row in rows: row[0].hide(); hidden+=1
	apartment.set_meta("render_batch_sources",hidden); apartment.set_meta("render_batch_count",holder.get_child_count())
