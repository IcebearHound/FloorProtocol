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
const STREAM=&"startup_shadow_input"
# The pages are retained across visits. Bound their extra vertex payload and
# favour the small meshes with the most render fences per byte.
const STREAM_BUDGET=16*1024*1024
const PLATE=&"startup_shadow_plate"
const PART=&"startup_shadow_part"
# Separate ceiling on merged payload, including instanced repetitions.
const PLATE_BUDGET=8*1024*1024
class Inputs:
	var streams={}
	var templates={}
	var prepared={}
	var references={}
	var materials={}
	var hits=0
	var plates=0
	var reads=0
	var boxes=0

	func material_for(cull: int) -> StandardMaterial3D:
		if not materials.has(cull):
			var material=StandardMaterial3D.new()
			material.cull_mode=cull
			materials[cull]=material
		return materials[cull]

static func geometry(node: MeshInstance3D) -> Mesh:
	if node.mesh is ArrayMesh and node.mesh.shadow_mesh: return node.mesh.shadow_mesh
	return node.mesh

static func shadow_channels(arrays: Array) -> Array:
	# Never retain texture, colour, tangent or skin buffers for batching.
	var result=[]; result.resize(Mesh.ARRAY_MAX)
	if arrays.size()==Mesh.ARRAY_MAX:
		for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_INDEX]: result[slot]=arrays[slot]
	return result

static func shadow_arrays(mesh: Mesh,inputs: Inputs) -> Array:
	var cache=inputs.streams
	if cache.has(mesh): return cache[mesh]
	if inputs.prepared.has(mesh):
		inputs.hits+=1
		cache[mesh]=inputs.prepared[mesh]
		return cache[mesh]
	if mesh is PrimitiveMesh:
		var identity: Variant=mesh
		if mesh is BoxMesh and mesh.get_script()==null:
			identity=[&"box",mesh.size,mesh.subdivide_width,mesh.subdivide_height,mesh.subdivide_depth,mesh.flip_faces]
			if cache.has(identity): return cache[identity]
			# Plain box vertices are exactly +/-size/2. Use Godot's own winding
			# and encoded face normals once per orientation, scaling only points.
			if mesh.subdivide_width==0 and mesh.subdivide_height==0 and mesh.subdivide_depth==0:
				if not inputs.templates.has(mesh.flip_faces):
					var unit=BoxMesh.new(); unit.flip_faces=mesh.flip_faces
					inputs.templates[mesh.flip_faces]=shadow_channels(unit.get_mesh_arrays())
					inputs.reads+=1
				var box=inputs.templates[mesh.flip_faces].duplicate()
				box[Mesh.ARRAY_VERTEX]=Transform3D(Basis.from_scale(mesh.size),Vector3.ZERO)*box[Mesh.ARRAY_VERTEX]
				cache[identity]=[box]; inputs.boxes+=1
				return cache[identity]
		inputs.reads+=1
		cache[identity]=[shadow_channels(mesh.get_mesh_arrays())]
		return cache[identity]
	var surfaces=[]
	for surface in mesh.get_surface_count():
		inputs.reads+=1
		var arrays=mesh.surface_get_arrays(surface)
		var format=mesh.surface_get_format(surface)
		# Godot 4.5's compressed, vertex-only unpacker returns before assigning
		# ARRAY_VERTEX. Recover the same UNORM16 positions from the public raw
		# surface API, retaining the exact imported shadow instead of replacing
		# its geometry. Cache this once per shared mesh, not once per instance.
		if arrays[Mesh.ARRAY_VERTEX]==null and format&Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES and not format&Mesh.ARRAY_FORMAT_NORMAL and not format&Mesh.ARRAY_FLAG_USE_2D_VERTICES:
			inputs.reads+=1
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
		surfaces.append(shadow_channels(arrays))
	# Unique live meshes need their arrays for this append only. Do not pin
	# every procedural fitting until the last street batch has uploaded.
	if inputs.references.get(mesh,0)!=1: cache[mesh]=surfaces
	return surfaces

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

static func group_candidate(node: MeshInstance3D,map: Node3D,groups: Dictionary,flats: Node3D,inputs: Inputs=null):
	if inputs and node.has_meta(STREAM):
		var row=node.get_meta(STREAM)
		if geometry(node)==row.mesh and row.surfaces.size()==row.mesh.get_surface_count():
			inputs.prepared[row.mesh]=row.surfaces
	var indoor=flats!=null and flats.is_ancestor_of(node)
	if not eligible(node,map,indoor): return
	var bounds: AABB=node.transform*node.mesh.get_aabb()
	var size=FLAT_CELL if indoor else CELL
	var center=(bounds.get_center()/size).floor()*size+size*.5
	var material=node.get_active_material(0)
	var cull=material.cull_mode if material is StandardMaterial3D else BaseMaterial3D.CULL_BACK
	var target=geometry(node)
	if inputs and target is ArrayMesh:
		inputs.references[target]=inputs.references.get(target,0)+1
	var normals=not target is ArrayMesh or bool(target.surface_get_format(0)&Mesh.ARRAY_FORMAT_NORMAL)
	var key=[node.get_parent(),center,node.layers,cull,node.visibility_range_end,node.visibility_range_end_margin,node.visibility_range_fade_mode,node.ignore_occlusion_culling,node.extra_cull_margin,normals,indoor]
	if not groups.has(key): groups[key]=[]
	groups[key].append(node)

static func surface_count(key: Array,nodes: Array) -> int:
	var count=0
	for node in nodes: count+=node.mesh.get_surface_count()
	return count if count>=(3 if key[10] else 4) else 0

# Called by the existing startup baker, never by an entering player. Store
# one stream beside a real owner of the exact (possibly custom shadow) mesh.
# The current scene still decides membership, visibility and guards.
static func record_inputs(map: Node3D,with_plates: bool=false) -> Dictionary:
	var groups={}; var owners={}
	var flats=map.get_node_or_null("Buildings/NPCResidence")
	for node in candidates_for(map): group_candidate(node,map,groups,flats)
	for key in groups:
		if not surface_count(key,groups[key]): continue
		for node in groups[key]:
			var mesh=geometry(node)
			if mesh is ArrayMesh and not owners.has(mesh): owners[mesh]=node
	var costs=[]
	for mesh in owners:
		var bytes=0
		for i in mesh.get_surface_count():
			var format=mesh.surface_get_format(i)
			if format&Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE:
				bytes=0; break
			bytes+=mesh.surface_get_array_len(i)*(24 if format&Mesh.ARRAY_FORMAT_NORMAL else 12)
			bytes+=4*maxi(0,mesh.surface_get_array_index_len(i))
		if bytes>0: costs.append([float(bytes)/mesh.get_surface_count(),bytes,mesh])
	costs.sort_custom(func(a,b): return a[0]<b[0])
	var used=0; var inputs=Inputs.new()
	for entry in costs:
		if used+entry[1]>STREAM_BUDGET: continue
		var mesh=entry[2]
		var surfaces=shadow_arrays(mesh,inputs)
		owners[mesh].set_meta(STREAM,{"mesh":mesh,"surfaces":surfaces})
		used+=entry[1]
	var report={"meshes":inputs.streams.size(),"bytes":used,"surface_reads":inputs.reads}
	if with_plates: record_plates(groups,inputs,report)
	return report

# A plate is just an immutable shadow mesh in the cell's local space.
# Never serialize a batch node, an instance ID, a watch or a shadow flag.
# Keep source references beside their own mesh, avoiding cross-page links.
static func plate_source(mesh: Mesh):
	if mesh is ArrayMesh: return mesh
	if mesh is BoxMesh and mesh.get_script()==null:
		return [mesh.size,mesh.subdivide_width,mesh.subdivide_height,mesh.subdivide_depth,mesh.flip_faces]
	return null

static func record_plates(groups: Dictionary,inputs: Inputs,report: Dictionary):
	var used=0
	var serial=0
	for key in groups:
		var nodes: Array=groups[key]
		if not surface_count(key,nodes): continue
		var cost=0
		for node in nodes:
			var shape=geometry(node)
			# Only the bounded non-dynamic streams above and ordinary boxes.
			if shape is ArrayMesh and inputs.streams.has(shape):
				for surface in shape.get_surface_count():
					var vertices=shape.surface_get_array_len(surface)
					var indices=shape.surface_get_array_index_len(surface)
					cost+=24*vertices+4*(indices if indices>0 else vertices)
			elif shape is BoxMesh and shape.get_script()==null and shape.subdivide_width==0 and shape.subdivide_depth==0 and shape.subdivide_height==0:
				cost+=24*24+36*4
			else:
				cost=0; break
		if cost==0 or used+cost>PLATE_BUDGET: continue
		var mesh=merged_mesh(key,nodes,inputs)
		if not mesh: continue
		used+=cost
		serial+=1
		nodes[0].set_meta(PLATE,{"mesh":mesh,"id":serial,"count":nodes.size(),"center":key[1],"cull":key[3]})
		for i in nodes.size():
			var node=nodes[i]
			node.set_meta(PART,[serial,i,node.transform,plate_source(geometry(node))])
	report.plates=serial
	report.plate_bytes=used

static func prepared_plate(key: Array,nodes: Array) -> ArrayMesh:
	if not nodes[0].has_meta(PLATE): return null
	var row=nodes[0].get_meta(PLATE)
	if row.count!=nodes.size() or row.center!=key[1] or row.cull!=key[3]: return null
	for i in nodes.size():
		var node=nodes[i]
		if not node.has_meta(PART): return null
		var part=node.get_meta(PART)
		if part[0]!=row.id or part[1]!=i or part[2]!=node.transform: return null
		var source=plate_source(geometry(node))
		if typeof(source)!=typeof(part[3]) or source!=part[3]: return null
	return row.mesh

static func merged_mesh(key: Array,nodes: Array,inputs: Inputs) -> ArrayMesh:
	var center: Vector3=key[1]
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
			if surface.size()!=Mesh.ARRAY_MAX or not surface[Mesh.ARRAY_VERTEX] is PackedVector3Array: return null
			var points: PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
			if points.is_empty() or (surface[Mesh.ARRAY_NORMAL]!=null)!=key[9]: return null
			var first=positions.size()
			positions.append_array(pose*points)
			if key[9]:
				var directions: PackedVector3Array=surface[Mesh.ARRAY_NORMAL]
				if directions.size()!=points.size(): return null
				normals.append_array(direction*directions)
			var start=indices.size()
			if surface[Mesh.ARRAY_INDEX]==null or surface[Mesh.ARRAY_INDEX].is_empty():
				if points.size()%3: return null
				indices.resize(start+points.size())
				for j in points.size(): indices[start+j]=first+j
			else:
				var faces: PackedInt32Array=surface[Mesh.ARRAY_INDEX]
				if faces.size()%3: return null
				indices.append_array(faces)
				if first>0:
					for j in range(start,indices.size()): indices[j]+=first
	var vertex_count=indices.size()
	if vertex_count==0: return null
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	if key[9]: arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if mesh.get_surface_count()!=1: return null
	mesh.surface_set_material(0,inputs.material_for(key[3]))
	return mesh

static func merge_group(key: Array,groups: Dictionary,inputs: Inputs) -> Array:
	var nodes: Array=groups[key]; var original_surfaces=surface_count(key,nodes)
	if not original_surfaces: return [0,0,0,0]
	var center: Vector3=key[1]
	var mesh=prepared_plate(key,nodes)
	if mesh: inputs.plates+=1
	else: mesh=merged_mesh(key,nodes,inputs)
	if not mesh: return [0,0,0,0]
	var vertex_count=mesh.surface_get_array_index_len(0)
	var sources=[]
	for node in nodes: sources.append([weakref(node),node.transform])
	var batch=MeshInstance3D.new(); batch.name="StaticShadowBatch"; batch.mesh=mesh; batch.position=center
	batch.layers=key[2]; batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	batch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED; batch.ignore_occlusion_culling=key[7]; batch.extra_cull_margin=key[8]
	batch.visibility_range_end_margin=key[5]; batch.visibility_range_fade_mode=key[6]
	var offset=0.0; var batch_center=center+mesh.get_aabb().get_center()
	for node in nodes:
		var bounds: AABB=node.transform*node.mesh.get_aabb(); offset=maxf(offset,bounds.get_center().distance_to(batch_center))
	batch.visibility_range_end=key[4]+offset if key[4]>0 else 0.0
	batch.set_meta("sources",sources); batch.set_meta("static_shadow_batch",true)
	# The physical sources already have thermal proxies. A shadow-only copy
	# would otherwise register again as a solid, independently heated object.
	batch.set_meta("optical_only",true)
	# Baked streets already contain @MeshInstance3D@… names. A second
	# automatic batch name can shadow an imported sibling and its collider.
	batch.name="StaticShadowBatch_%d"%nodes[0].get_index()
	# The merged caster belongs only to this group. Duplicating a complete
	# room must not also copy its frozen shadow and original source metadata.
	key[0].add_child(batch,true,Node.INTERNAL_MODE_BACK)
	var guards=[]
	var validation=Watch.Batch.new()
	validation.target=weakref(batch)
	batch.set_meta("validation",validation)
	var parent=weakref(key[0])
	for i in nodes.size():
		var node=nodes[i]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var watch=Watch.new(); watch.name="StaticShadowWatch"; watch.source=sources[i][0]; watch.parent=parent; watch.pose=node.transform
		watch.batch=validation
		# Shared mesh/material edits wake the guard without an idle callback.
		validation.resources[node.mesh]=true
		if node.mesh is ArrayMesh and node.mesh.shadow_mesh: validation.resources[node.mesh.shadow_mesh]=true
		for surface in node.mesh.get_surface_count():
			validation.resources[node.get_active_material(surface)]=true
		node.add_child(watch)
		guards.append(weakref(watch))
	batch.set_meta("guards",guards)
	batch.tree_exiting.connect(validation.stop)
	batch.tree_entered.connect(validation.start)
	validation.start()
	return [nodes.size(),original_surfaces,vertex_count/3,1]

static func complete(map: Node3D,totals: Array,start: int,inputs: Inputs) -> Dictionary:
	var result={"sources":totals[0],"surfaces":totals[1],"triangles":totals[2],"batches":totals[3],"build_ms":(Time.get_ticks_usec()-start)/1000.0}
	result.prepared_batches=inputs.plates
	result.prepared_meshes=inputs.hits; result.box_sizes=inputs.boxes; result.surface_reads=inputs.reads
	map.set_meta("static_shadow_batches",result)
	return result

static func build(map: Node3D) -> Dictionary:
	if map.has_meta("static_shadow_batches"): return map.get_meta("static_shadow_batches")
	var groups={}; var inputs=Inputs.new(); var start=Time.get_ticks_usec()
	var flats=map.get_node_or_null("Buildings/NPCResidence")
	for node in candidates_for(map): group_candidate(node,map,groups,flats,inputs)
	var totals=[0,0,0,0]
	for key in groups:
		var row=merge_group(key,groups,inputs)
		for i in 4: totals[i]+=row[i]
	return complete(map,totals,start,inputs)

static func apply_async(map: Node3D,loading,ticket: int) -> bool:
	if ticket!=loading.generation or not is_instance_valid(map): return false
	if not supported() or map.has_meta("static_shadow_batches"): return true
	var groups={}; var inputs=Inputs.new(); var start=Time.get_ticks_usec(); var clock=start
	# Collect cheap descriptors first. Read geometry only for viable groups.
	var flats=map.get_node_or_null("Buildings/NPCResidence")
	var scanned=0
	var candidates=candidates_for(map)
	for node in candidates:
		group_candidate(node,map,groups,flats,inputs)
		scanned+=1
		if (scanned%32==0 or scanned==candidates.size()) and Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
			clock=Time.get_ticks_usec()
	var totals=[0,0,0,0]
	for key in groups:
		var row=merge_group(key,groups,inputs)
		for i in 4: totals[i]+=row[i]
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
			clock=Time.get_ticks_usec()
	complete(map,totals,start,inputs)
	return ticket==loading.generation
