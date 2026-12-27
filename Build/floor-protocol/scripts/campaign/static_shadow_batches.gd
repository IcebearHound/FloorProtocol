extends RefCounted
## Exact opaque shadow triangles, grouped spatially under the SAME parent.
## Render meshes, materials, collisions, doors and interaction nodes stay intact.
const CELL=Vector3(6,4,6)
# Each residence floor spans about 21 × 27 metres. Its short, fixed
# wall and floor sections can share a shadow draw per quadrant. Keep
# the original storey height and all of the smaller outdoor cells.
const FLAT_CELL=Vector3(16,4,16)
const Watch=preload("res://scripts/campaign/shadow_batch_watch.gd")
const CabinetRig=preload("res://scripts/cabinet_rig.gd")
static func geometry(node: MeshInstance3D) -> Mesh:
	if node.mesh is ArrayMesh and node.mesh.shadow_mesh: return node.mesh.shadow_mesh
	return node.mesh
static func shadow_arrays(mesh: Mesh,cache: Dictionary) -> Array:
	if cache.has(mesh): return cache[mesh]
	if mesh is PrimitiveMesh:
		# These all expose the same position/index/normal stream. The material
		# and lightmap UVs aren't part of the shadow submission. Avoid one
		# rendering fence per procedural panel with identical dimensions.
		var identity: Variant=mesh
		if mesh is BoxMesh and mesh.get_script()==null:
			identity=[&"box",mesh.size,mesh.subdivide_width,mesh.subdivide_height,mesh.subdivide_depth,mesh.flip_faces]
		if not cache.has(identity): cache[identity]=[mesh.get_mesh_arrays()]
		return cache[identity]
	var surfaces=[]
	for surface in mesh.get_surface_count():
		var arrays=mesh.surface_get_arrays(surface)
		var format=mesh.surface_get_format(surface)
		# Godot 4.5's compressed, vertex-only unpacker returns before assigning
		# ARRAY_VERTEX. Recover the same UNORM16 positions from the public raw
		# surface API, retaining the exact imported shadow instead of replacing
		# its geometry. Cache this once per shared mesh, not once per instance.
		if arrays[Mesh.ARRAY_VERTEX]==null and format&Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES and not format&Mesh.ARRAY_FORMAT_NORMAL and not format&Mesh.ARRAY_FLAG_USE_2D_VERTICES:
			var data=RenderingServer.mesh_get_surface(mesh.get_rid(),surface)
			var count=mesh.surface_get_array_len(surface)
			var stride=RenderingServer.mesh_surface_get_format_vertex_stride(format,count)
			var offset=RenderingServer.mesh_surface_get_format_offset(format,count,Mesh.ARRAY_VERTEX)
			var bytes: PackedByteArray=data.get("vertex_data",PackedByteArray())
			if count>0 and bytes.size()>=(count-1)*stride+offset+6 and data.has("aabb"):
				var bounds: AABB=data.aabb
				var vertices=PackedVector3Array(); vertices.resize(count)
				for i in count:
					var at=i*stride+offset
					vertices[i]=Vector3(bytes.decode_u16(at),bytes.decode_u16(at+2),bytes.decode_u16(at+4))/65535.0*bounds.size+bounds.position
				arrays[Mesh.ARRAY_VERTEX]=vertices
		surfaces.append(arrays)
	cache[mesh]=surfaces
	return surfaces
static func disable_batch(reference: WeakRef):
	var batch=reference.get_ref()
	if not is_instance_valid(batch) or batch.get_meta("disabled",false): return
	batch.set_meta("disabled",true); batch.hide()
	for reference_guard in batch.get_meta("guards",[]):
		var guard=reference_guard.get_ref()
		if is_instance_valid(guard): guard.deactivate()
	for row in batch.get_meta("sources",[]):
		var source=row[0].get_ref()
		if is_instance_valid(source): source.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
static func validate_batch(reference: WeakRef):
	var batch=reference.get_ref()
	if not is_instance_valid(batch): return
	for row in batch.get_meta("sources",[]):
		var source=row[0].get_ref()
		if not is_instance_valid(source) or source.get_parent()!=batch.get_parent() or source.transform!=row[1] or not source.visible:
			disable_batch(reference); return
static func eligible(node: MeshInstance3D,map: Node3D,residence: bool=false) -> bool:
	if not node.mesh or node.skin or node.top_level or not node.is_visible_in_tree() or not node.visible: return false
	if not node.mesh is ArrayMesh and not node.mesh is PrimitiveMesh: return false
	if node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON or node.material_overlay or node.transparency!=0 or node.visibility_range_begin!=0: return false
	if node.mesh is ArrayMesh and node.mesh.get_blend_shape_count()>0: return false
	if node.mesh is ArrayMesh and node.mesh.get_surface_count()>0 and node.mesh.surface_get_array_len(0)>50000: return false
	var parent: Node=node
	while parent!=map:
		var label=str(parent.name).to_lower()
		# A whole parent may move (gate/elevator/cabinet leaf): every merged
		# source and the batch inherit exactly that SAME transform. A source's
		# independent motion still invalidates the batch through its guard.
		if parent.get_script()!=null and (parent==node or parent.get_script()!=CabinetRig): return false
		if parent is CharacterBody3D or parent is RigidBody3D: return false
		if parent.has_meta("campaign_target") or parent.get_meta("gameplay_dynamic",false): return false
		if parent==node:
			for part in ["door","hatch","drawer","handle","lid"]:
				if part in label: return false
		parent=parent.get_parent()
	var cull=-1
	for i in node.mesh.get_surface_count():
		if node.mesh is ArrayMesh and node.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES: return false
		var material=node.get_active_material(i)
		# The original slabs and the finished masonry use colour-only
		# projections. No vertex displacement, alpha or custom culling.
		if residence and node.mesh is BoxMesh and material is ShaderMaterial and not material.next_pass and material.shader in [
				preload("res://assets/materials/apartment_terrazzo.gdshader"),preload("res://shaders/landing_stone.gdshader")]:
			cull=BaseMaterial3D.CULL_BACK
			continue
		if not material is StandardMaterial3D or material.next_pass or material.no_depth_test or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or material.grow or material.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED or material.proximity_fade_enabled or material.distance_fade_mode!=BaseMaterial3D.DISTANCE_FADE_DISABLED: return false
		if cull>=0 and cull!=material.cull_mode: return false
		cull=material.cull_mode
	# Inspect only the surface descriptors here. Many meshes never form a
	# viable group; reading those buffers would stall the GPU.
	var shadow=geometry(node)
	if shadow.get_surface_count()==0 or shadow is PointMesh: return false
	if shadow is ArrayMesh:
		var normals=shadow.surface_get_format(0)&Mesh.ARRAY_FORMAT_NORMAL
		for i in shadow.get_surface_count():
			if shadow.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES: return false
			var format=shadow.surface_get_format(i)
			if format&Mesh.ARRAY_FLAG_USE_2D_VERTICES or (format&Mesh.ARRAY_FORMAT_NORMAL)!=normals: return false
	return cull>=0 and node.transform.basis.determinant()>0
static func supported() -> bool:
	return DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]

static func apply(map: Node3D) -> Dictionary:
	if not supported(): return {"reason":"no_shadow_renderer"}
	return build(map)
static func candidates_for(map: Node3D) -> Array:
	var candidates=[]
	for root_name in ["Buildings","StreetLights","Ground","Underground","AccessShafts","ResidentialElevator","CompoundGates","Cabinets"]:
		var root=map.get_node_or_null(root_name)
		if root: candidates.append_array(root.find_children("*","MeshInstance3D",true,false))
	return candidates

static func group_candidate(node: MeshInstance3D,map: Node3D,groups: Dictionary,flats: Node3D=null):
	var indoor=flats!=null and flats.is_ancestor_of(node)
	if not eligible(node,map,indoor): return
	var bounds: AABB=node.transform*node.mesh.get_aabb()
	var size=FLAT_CELL if indoor else CELL
	var center=(bounds.get_center()/size).floor()*size+size*.5
	var material=node.get_active_material(0)
	var cull=material.cull_mode if material is StandardMaterial3D else BaseMaterial3D.CULL_BACK
	var target=geometry(node)
	var normals=not target is ArrayMesh or bool(target.surface_get_format(0)&Mesh.ARRAY_FORMAT_NORMAL)
	var key=[node.get_parent(),center,node.layers,cull,node.visibility_range_end,node.visibility_range_end_margin,node.visibility_range_fade_mode,node.ignore_occlusion_culling,node.extra_cull_margin,normals,indoor]
	if not groups.has(key): groups[key]=[]
	groups[key].append(node)

static func merge_group(key: Array,groups: Dictionary,inputs: Dictionary) -> Array:
	var nodes: Array=groups[key]; var original_surfaces=0
	for node in nodes: original_surfaces+=node.mesh.get_surface_count()
	if original_surfaces<(3 if key[10] else 4): return [0,0,0,0]
	var center: Vector3=key[1]
	var sources=[]
	var positions=PackedVector3Array()
	var normals=PackedVector3Array()
	var indices=PackedInt32Array()
	# Transform the cached CPU vertices once, not by uploading stripped
	# copies and re-reading them through SurfaceTool for every instance.
	# A single indexed draw must also reference nonindexed triangles.
	for node in nodes:
		var pose: Transform3D=node.transform; pose.origin-=center
		# The shader transforms smooth normals by the inverse transpose on
		# nonuniform instances. The merged mesh no longer has that basis.
		# Mesh octahedral encoding already normalizes each result.
		var direction=Transform3D(pose.basis.inverse().transposed(),Vector3.ZERO) if key[9] else Transform3D.IDENTITY
		for surface in shadow_arrays(geometry(node),inputs):
			if surface.size()!=Mesh.ARRAY_MAX or not surface[Mesh.ARRAY_VERTEX] is PackedVector3Array: return [0,0,0,0]
			var points: PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
			if points.is_empty() or (surface[Mesh.ARRAY_NORMAL]!=null)!=key[9]: return [0,0,0,0]
			var first=positions.size()
			positions.append_array(pose*points)
			if key[9]:
				var directions: PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
				if directions.size()!=points.size(): return [0,0,0,0]
				normals.append_array(direction*directions)
			var start=indices.size()
			if surface[Mesh.ARRAY_INDEX]==null or surface[Mesh.ARRAY_INDEX].is_empty():
				if points.size()%3: return [0,0,0,0]
				indices.resize(start+points.size())
				for j in points.size(): indices[start+j]=first+j
			else:
				var faces: PackedInt32Array=surface[Mesh.ARRAY_INDEX]
				if faces.size()%3: return [0,0,0,0]
				indices.append_array(faces)
				if first>0:
					for j in range(start,indices.size()): indices[j]+=first
		sources.append([weakref(node),node.transform])
	var vertex_count=indices.size()
	if vertex_count==0: return [0,0,0,0]
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	if key[9]: arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if mesh.get_surface_count()!=1: return [0,0,0,0]
	var material=StandardMaterial3D.new(); material.cull_mode=key[3]; mesh.surface_set_material(0,material)
	var batch=MeshInstance3D.new(); batch.name="StaticShadowBatch"; batch.mesh=mesh; batch.position=center
	batch.layers=key[2]; batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	batch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED; batch.ignore_occlusion_culling=key[7]; batch.extra_cull_margin=key[8]
	batch.visibility_range_end_margin=key[5]; batch.visibility_range_fade_mode=key[6]
	var offset=0.0; var batch_center=center+mesh.get_aabb().get_center()
	for node in nodes:
		var bounds: AABB=node.transform*node.mesh.get_aabb(); offset=maxf(offset,bounds.get_center().distance_to(batch_center))
	batch.visibility_range_end=key[4]+offset if key[4]>0 else 0.0
	batch.set_meta("sources",sources); batch.set_meta("static_shadow_batch",true)
	# Baked streets already contain @MeshInstance3D@… names. A second
	# automatic batch name can shadow an imported sibling and its collider.
	batch.name="StaticShadowBatch_%d"%nodes[0].get_index()
	key[0].add_child(batch,true)
	var guards=[]
	for node in nodes:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var watch=Watch.new(); watch.name="StaticShadowWatch"; watch.source=weakref(node); watch.parent=weakref(node.get_parent()); watch.pose=node.transform
		watch.invalidate=disable_batch.bind(weakref(batch)); watch.revalidate=validate_batch.bind(weakref(batch))
		# Shared mesh/material edits wake the guard without an idle callback.
		watch.resources.append(node.mesh)
		if node.mesh is ArrayMesh and node.mesh.shadow_mesh: watch.resources.append(node.mesh.shadow_mesh)
		for surface in node.mesh.get_surface_count():
			var source_material=node.get_active_material(surface)
			if source_material not in watch.resources: watch.resources.append(source_material)
		node.add_child(watch)
		guards.append(weakref(watch))
	batch.set_meta("guards",guards)
	return [nodes.size(),original_surfaces,vertex_count/3,1]

static func complete(map: Node3D,totals: Array,start: int) -> Dictionary:
	var result={"sources":totals[0],"surfaces":totals[1],"triangles":totals[2],"batches":totals[3],"build_ms":(Time.get_ticks_usec()-start)/1000.0}
	map.set_meta("static_shadow_batches",result)
	return result

static func build(map: Node3D) -> Dictionary:
	if map.has_meta("static_shadow_batches"): return map.get_meta("static_shadow_batches")
	var groups={}; var inputs={}; var start=Time.get_ticks_usec()
	var flats=map.get_node_or_null("Buildings/NPCResidence")
	for node in candidates_for(map): group_candidate(node,map,groups,flats)
	var totals=[0,0,0,0]
	for key in groups:
		var row=merge_group(key,groups,inputs)
		for i in 4: totals[i]+=row[i]
	return complete(map,totals,start)

static func apply_async(map: Node3D,loading,ticket: int) -> bool:
	if ticket!=loading.generation or not is_instance_valid(map): return false
	if not supported() or map.has_meta("static_shadow_batches"): return true
	var groups={}; var inputs={}; var start=Time.get_ticks_usec(); var clock=start
	# Collect cheap descriptors first. Read geometry only for viable groups.
	var flats=map.get_node_or_null("Buildings/NPCResidence")
	var scanned=0
	var candidates=candidates_for(map)
	for node in candidates:
		group_candidate(node,map,groups,flats)
		scanned+=1
		if (scanned%32==0 or scanned==candidates.size()) and Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
			clock=Time.get_ticks_usec()
	var totals=[0,0,0,0]
	var merged=0
	for key in groups:
		var row=merge_group(key,groups,inputs)
		for i in 4: totals[i]+=row[i]
		merged+=1
		if (merged%4==0 or merged==groups.size()) and Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
			clock=Time.get_ticks_usec()
	complete(map,totals,start)
	return ticket==loading.generation
