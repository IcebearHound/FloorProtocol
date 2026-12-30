extends RefCounted
## Exact opaque triangles from the FINAL runtime layout. Openings stay open;
## animated doors, glass and the obsolete base-map bake are never occluders.
const Batches=preload("res://scripts/campaign/apartment_render_batches.gd")

# Cache positions and indices only for repeated surfaces. Keep transforms,
# active materials and the area cut local to each actual instance.
static func faces(source: Mesh,surface: int,shared: Dictionary,streams: Dictionary) -> Array:
	var key=null
	if Batches.plain_box(source): key=(source as BoxMesh).size
	elif shared.get(source,false): key=[source,surface]
	if key!=null and streams.has(key): return streams[key]
	var arrays=source.surface_get_arrays(surface)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices=arrays[Mesh.ARRAY_INDEX]
	if indices==null or indices.is_empty(): indices=PackedInt32Array(range(vertices.size()))
	var result=[vertices,indices]
	if key!=null: streams[key]=result
	return result

static func apply(map: Node3D,loading=null,ticket: int=0):
	if map.has_node("CurrentBuildingOcclusion"): return
	var inverse=map.global_transform.affine_inverse(); var groups={}
	var clock=Time.get_ticks_usec()
	var meshes=map.get_node("Buildings").find_children("*","MeshInstance3D",true,false)
	var shared={}; var streams={}
	for node in meshes:
		var source=node.mesh
		if source is ArrayMesh and source.get_script()==null: shared[source]=shared.has(source)
	for mesh in meshes:
		if loading and Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return
			clock=Time.get_ticks_usec()
		if not is_instance_valid(mesh) or not mesh.mesh or not mesh.is_visible_in_tree() or mesh.skin: continue
		var pose: Transform3D=inverse*mesh.global_transform; var bounds: AABB=pose*mesh.mesh.get_aabb()
		if bounds.size.length()<3: continue
		var parent: Node=mesh; var moving=false
		while parent!=map:
			if parent.get_meta("hinge",false) or parent is CharacterBody3D or parent is RigidBody3D or "door" in str(parent.name).to_lower(): moving=true; break
			parent=parent.get_parent()
		if moving: continue
		var cell=(bounds.get_center()/Vector3(16,4,16)).floor()
		if not groups.has(cell): groups[cell]=PackedVector3Array()
		var accepted=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.no_depth_test or mat.cull_mode==BaseMaterial3D.CULL_FRONT: continue
			var stream=faces(mesh.mesh,i,shared,streams)
			var vertices: PackedVector3Array=pose*stream[0]
			var indices: PackedInt32Array=stream[1]
			for j in range(0,indices.size(),3):
				var a=vertices[indices[j]]; var b=vertices[indices[j+1]]; var c=vertices[indices[j+2]]
				if (b-a).cross(c-a).length()<1.0: continue
				accepted.append(a); accepted.append(b); accepted.append(c)
		if not accepted.is_empty(): groups[cell].append_array(accepted)
	# The holder is also the completion marker. Never leave it on a
	# cancelled map while a source scan is still yielding.
	var holder=Node3D.new(); holder.name="CurrentBuildingOcclusion"; map.add_child(holder)
	var triangles=0
	for vertices in groups.values():
		if vertices.is_empty(): continue
		var occluder=ArrayOccluder3D.new(); occluder.set_arrays(vertices,PackedInt32Array(range(vertices.size())))
		var instance=OccluderInstance3D.new(); instance.occluder=occluder; holder.add_child(instance); triangles+=vertices.size()/3
	holder.set_meta("triangles",triangles)
