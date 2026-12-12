extends RefCounted
## Exact opaque triangles from the FINAL runtime layout. Openings stay open;
## animated doors, glass and the obsolete base-map bake are never occluders.
static func apply(map: Node3D):
	if map.has_node("CurrentBuildingOcclusion"): return
	var holder=Node3D.new(); holder.name="CurrentBuildingOcclusion"; map.add_child(holder)
	var inverse=map.global_transform.affine_inverse(); var groups={}
	for mesh in map.get_node("Buildings").find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or not mesh.is_visible_in_tree() or mesh.skin: continue
		var parent: Node=mesh; var moving=false
		while parent!=map:
			if parent.get_meta("hinge",false) or parent is CharacterBody3D or parent is RigidBody3D or "door" in str(parent.name).to_lower(): moving=true; break
			parent=parent.get_parent()
		if moving: continue
		var pose=inverse*mesh.global_transform; var bounds: AABB=pose*mesh.mesh.get_aabb()
		if bounds.size.length()<3: continue
		var cell=(bounds.get_center()/Vector3(16,4,16)).floor()
		if not groups.has(cell): groups[cell]=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.no_depth_test or mat.cull_mode==BaseMaterial3D.CULL_FRONT: continue
			var arrays=mesh.mesh.surface_get_arrays(i); var vertices=arrays[Mesh.ARRAY_VERTEX]; var indices=arrays[Mesh.ARRAY_INDEX]
			if indices==null or indices.is_empty(): indices=PackedInt32Array(range(vertices.size()))
			for j in range(0,indices.size(),3):
				var a=pose*vertices[indices[j]]; var b=pose*vertices[indices[j+1]]; var c=pose*vertices[indices[j+2]]
				if (b-a).cross(c-a).length()<1.0: continue
				groups[cell].append_array(PackedVector3Array([a,b,c]))
	var triangles=0
	for vertices in groups.values():
		if vertices.is_empty(): continue
		var occluder=ArrayOccluder3D.new(); occluder.set_arrays(vertices,PackedInt32Array(range(vertices.size())))
		var instance=OccluderInstance3D.new(); instance.occluder=occluder; holder.add_child(instance); triangles+=vertices.size()/3
	holder.set_meta("triangles",triangles)
