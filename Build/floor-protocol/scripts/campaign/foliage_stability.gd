extends RefCounted
## Leaf cards encode a whole crown in a handful of triangles. Simplifying
## their indices removes branches, especially when MultiMesh chooses a LOD
## for an entire tile. Keep the cheap authored geometry; retain dense-tree LODs.
const MAX_CARD_INDICES=24576

static func is_foliage(mesh: Mesh) -> bool:
	if not mesh is ArrayMesh or mesh.get_blend_shape_count()>0: return false
	var indices=0; var cutout=false
	for s in mesh.get_surface_count():
		indices+=maxi(mesh.surface_get_array_index_len(s),mesh.surface_get_array_len(s))
		var material=mesh.surface_get_material(s)
		if material is BaseMaterial3D and material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,BaseMaterial3D.TRANSPARENCY_ALPHA_HASH,BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			var key=material.resource_name.to_lower()
			var texture=material.albedo_texture.resource_path.to_lower() if material.albedo_texture else ""
			cutout=cutout or texture.begins_with("res://assets/courtyard/forest/")
			for name in ["tree","branch","bush","hedge","natureplant","grass","flower","fern"]:
				if name in key: cutout=true
	return cutout and indices<=MAX_CARD_INDICES

static func without_lods(source: ArrayMesh) -> ArrayMesh:
	# ArrayMesh returns new dictionaries around the packed buffers. Removing
	# a dictionary entry doesn't change any vertex, index or source resource.
	return strip_surface_lods(source,source.get("_surfaces"))

# Consumes a private _surfaces snapshot on the main thread. Interior
# preparation already fetched these exact bytes to inspect their LODs.
static func strip_surface_lods(source: ArrayMesh,surfaces: Array) -> ArrayMesh:
	var changed=false
	for surface in surfaces:
		if not surface.get("lods",[]).is_empty():
			surface.erase("lods"); changed=true
	if not changed: return source
	# duplicate() would read every buffer back from the GPU again, upload
	# the old surfaces and immediately clear them. Reuse the packed bytes
	# from the LOD check for plain imported receivers and their shadows.
	var result: ArrayMesh
	if source.get_script()!=null or source.get_class()!="ArrayMesh" or source.get_blend_shape_count()>0:
		result=source.duplicate()
		result.clear_surfaces()
		result.set("_surfaces",surfaces)
	else:
		result=ArrayMesh.new()
		# Set the packed data first so Godot creates the RID in one pass.
		result.set("_surfaces",surfaces)
		result.resource_name=source.resource_name
		result.resource_local_to_scene=source.resource_local_to_scene
		result.lightmap_size_hint=source.lightmap_size_hint
		if result.blend_shape_mode!=source.blend_shape_mode: result.blend_shape_mode=source.blend_shape_mode
		if source.custom_aabb!=AABB(): result.custom_aabb=source.custom_aabb
		for key in source.get_meta_list(): result.set_meta(key,source.get_meta(key))
	if source.shadow_mesh: result.shadow_mesh=without_lods(source.shadow_mesh)
	return result

static func apply(map: Node3D) -> Dictionary:
	if map.has_meta("foliage_stability"): return map.get_meta("foliage_stability")
	var meshes={}; var instances=0; var batches=0; var fades=0
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	for node in map.find_children("*","GeometryInstance3D",true,false):
		var mesh: Mesh
		if node is MeshInstance3D: mesh=node.mesh
		elif node is MultiMeshInstance3D and node.multimesh: mesh=node.multimesh.mesh
		if not mesh or not is_foliage(mesh): continue
		if not meshes.has(mesh): meshes[mesh]=without_lods(mesh)
		if node is MeshInstance3D: node.mesh=meshes[mesh]
		else:
			# Preserve transforms, colors, custom data and bounds. Do not mutate
			# a MultiMesh shared with the source package or another map instance.
			node.multimesh=node.multimesh.duplicate(); node.multimesh.mesh=meshes[mesh]; batches+=1
		node.set_meta("foliage_source_mesh",mesh)
		var bounds: AABB=node.global_transform*node.get_aabb()
		var tree=bounds.size.y>2.0
		if tree or not forward:
			# Cheap tree silhouettes remain across the playable compound. GL
			# cannot fade visibility ranges, so keep its cheap card detail too.
			node.visibility_range_begin=0; node.visibility_range_end=0
			node.visibility_range_begin_margin=0; node.visibility_range_end_margin=0
		else:
			node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if node.visibility_range_end>0:
				node.visibility_range_end_margin=maxf(12,node.visibility_range_end_margin); fades+=1
		instances+=1
	var result={"instances":instances,"meshes":meshes.size(),"batches":batches,"fades":fades}
	map.set_meta("foliage_stability",result)
	return result
