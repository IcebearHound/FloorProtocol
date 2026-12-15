extends RefCounted
## The patio and entry have opposing faces. Keep their geometry and collision,
## but give only the outward-facing triangles the exterior sunlight layer.
static func panel(mesh: MeshInstance3D) -> bool:
	var source=str(mesh.get_meta("source_node",mesh.name))
	return source.begins_with("garden_gate") or str(mesh.get_parent().name)=="NightPaneAndFrame"

static func split(mesh: MeshInstance3D,frame: Node3D,interior_layer: int,outward=Vector3.FORWARD):
	if mesh.has_meta("home_portal_side") or not mesh.mesh is ArrayMesh: return
	var source=mesh.mesh
	if source.get_blend_shape_count()>0 or mesh.skin: return
	var inside=ArrayMesh.new(); var outside=ArrayMesh.new()
	var normal_basis=frame.global_basis.inverse()*mesh.global_basis.inverse().transposed()
	for s in source.get_surface_count():
		if source.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES: return
		var arrays=source.surface_get_arrays(s); var vertices=arrays[Mesh.ARRAY_VERTEX]
		var normals=arrays[Mesh.ARRAY_NORMAL]; var indices=arrays[Mesh.ARRAY_INDEX]
		if normals==null or normals.size()!=vertices.size(): return
		if indices==null or indices.is_empty():
			indices=PackedInt32Array()
			for i in vertices.size(): indices.append(i)
		var inner=PackedInt32Array(); var outer=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var normal=(normal_basis*(normals[indices[i]]+normals[indices[i+1]]+normals[indices[i+2]])).normalized()
			# The garden faces -Z in house space; the entry faces +Z in hinge space.
			# Frame edges and handles belong to the dim indoor receiving side.
			var target=outer if normal.dot(outward)>.5 else inner
			for j in 3: target.append(indices[i+j])
		var material=mesh.get_active_material(s)
		if material is BaseMaterial3D:
			material=material.duplicate(); material.emission_enabled=false
			material.emission_energy_multiplier=0; material.cull_mode=BaseMaterial3D.CULL_BACK
		for entry in [[inside,inner],[outside,outer]]:
			if entry[1].is_empty(): continue
			var part=arrays.duplicate(); part[Mesh.ARRAY_INDEX]=entry[1]
			entry[0].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part)
			var surface=entry[0].get_surface_count()-1
			entry[0].surface_set_material(surface,material)
			entry[0].surface_set_name(surface,source.surface_get_name(s))
	if inside.get_surface_count()==0 or outside.get_surface_count()==0: return
	# Story glass rebuilds its own breakable pane from these complete arrays.
	mesh.set_meta("home_portal_source",source)
	mesh.set_meta("home_portal_side","inside")
	mesh.mesh=inside; mesh.material_override=null
	for s in inside.get_surface_count(): mesh.set_surface_override_material(s,null)
	preload("res://scripts/render_layers.gd").set_mask(mesh,(mesh.layers & ~1)|interior_layer)
	mesh.visibility_range_begin=0; mesh.visibility_range_end=0; mesh.ignore_occlusion_culling=true
	var skin=MeshInstance3D.new(); skin.name="OutdoorFaces"; skin.mesh=outside
	skin.layers=(mesh.layers & ~interior_layer)|1; skin.cast_shadow=mesh.cast_shadow
	skin.ignore_occlusion_culling=true
	skin.set_meta("home_portal_side","outside"); skin.set_meta("home_exterior",true)
	mesh.add_child(skin)
