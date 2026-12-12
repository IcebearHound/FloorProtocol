extends RefCounted
## Preserve the complete exterior roof and its collision. The source front
## bedroom's plaster eave protrudes through the slate underside by 1.6 cm.
## Recess only that lining's low edge, keeping the upper ceiling seam fixed.
static func apply(visual: Node3D):
	var lining: MeshInstance3D=visual.get_node("Home_012")
	if lining.has_meta("roof_clearance_repaired"): return
	var pose=visual.global_transform.affine_inverse()*lining.global_transform
	var inverse=pose.affine_inverse()
	var source=lining.mesh
	var repaired=ArrayMesh.new()
	var bounds: AABB=pose*source.get_aabb()
	for surface in source.get_surface_count():
		var arrays=source.surface_get_arrays(surface)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point=pose*vertices[i]
			if point.y<bounds.get_center().y:
				point.y-=.06
				vertices[i]=inverse*point
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var patch=ArrayMesh.new(); patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var st=SurfaceTool.new(); st.create_from(patch,0)
		st.set_material(lining.get_active_material(surface))
		st.generate_normals(); st.generate_tangents(); st.commit(repaired)
	lining.mesh=repaired
	for surface in repaired.get_surface_count(): lining.set_surface_override_material(surface,null)
	for body in lining.get_children():
		if not body is StaticBody3D: continue
		for shape in body.get_children():
			if shape is CollisionShape3D and shape.shape is ConcavePolygonShape3D:
				shape.shape=repaired.create_trimesh_shape()
	lining.set_meta("roof_clearance_repaired",true)
