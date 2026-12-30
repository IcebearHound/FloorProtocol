extends RefCounted
## Give shared GPU/physics resources stable external paths before paging scenes.
## Every page refers to the same mesh/material/shape instead of duplicating it.
# A page boundary externalizes all geometry shared with other pages.
# Keep each read bounded too: combining both wings in a single resource
# stalls input during finalization even with a threaded loader.
const PAGE_SIZE=1536
# Thermal v3 binds the live mesh. Keep single-page props in their page;
# split only the large vertex payloads to bound individual page reads.
const LARGE_MESH_VERTICES=16*1024
const SHARED_VERTICES_PER_PAGE=256*1024
const INSTANCE_BYTES_PER_PAGE=8*1024*1024
var seen={}
var directory=""
var saved=0
var failed=false
var owners={}
var shared={}
var last_owner={}
var first_scripted_page=-1
var scripted_pages={}

# Run on the final static tree, BEFORE recording per-mesh shadow streams.
# Different doors and floors keep their own instances, masks, materials,
# transforms and colliders. Only the immutable geometry is interchangeable.
static func plain_geometry(mesh: Mesh) -> bool:
	return mesh.is_built_in() and not mesh.resource_local_to_scene and mesh.resource_name.is_empty() and mesh.get_script()==null and mesh.get_meta_list().is_empty()

static func share_boxes(root: Node3D) -> int:
	var boxes={}; var reused=0
	for node in root.find_children("*","MeshInstance3D",true,false):
		var box=node.mesh
		if not box is BoxMesh or box.material or not node.material_override or not plain_geometry(box): continue
		if node.skin or node.get_script()!=null or node.get_surface_override_material(0): continue
		var key=[box.size,box.subdivide_width,box.subdivide_height,box.subdivide_depth,box.flip_faces,
			box.add_uv2,box.uv2_padding,box.lightmap_size_hint,box.custom_aabb]
		var prototype=boxes.get_or_add(key,box)
		if box==prototype: continue
		node.mesh=prototype
		reused+=1
	return reused

static func share_shadows(root: Node3D) -> int:
	var groups={}; var visited={}; var reused=0
	for node in root.find_children("*","MeshInstance3D",true,false):
		var mesh=node.mesh
		if not mesh is ArrayMesh or node.skin or not mesh.shadow_mesh or visited.has(mesh): continue
		visited[mesh]=true
		if mesh.get_script()!=null or not mesh.is_built_in() or mesh.resource_local_to_scene or mesh.get_blend_shape_count(): continue
		var shadow: ArrayMesh=mesh.shadow_mesh
		if not plain_geometry(shadow) or shadow.shadow_mesh or shadow.get_blend_shape_count() or not shadow.get_surface_count(): continue
		var immutable=true
		for i in shadow.get_surface_count():
			if shadow.surface_get_material(i) or shadow.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE:
				immutable=false; break
		if not immutable: continue
		# Cheap buckets avoid a GPU readback for each unique silhouette. For
		# collisions compare complete packed surfaces, including LOD indices,
		# format, winding and vertex bytes, never just bounds or counts.
		var key=[shadow.get_aabb(),shadow.custom_aabb,shadow.lightmap_size_hint,shadow.blend_shape_mode,
			shadow.get_surface_count(),shadow.surface_get_array_len(0),shadow.surface_get_array_index_len(0)]
		groups.get_or_add(key,{}).get_or_add(shadow,[]).append(mesh)
	for shadows in groups.values():
		if shadows.size()<2: continue
		var originals=[]
		for shadow in shadows:
			var surfaces=shadow.get("_surfaces")
			if surfaces.size()!=shadow.get_surface_count(): continue
			var prototype: ArrayMesh=null
			for row in originals:
				if row[0]==surfaces:
					prototype=row[1]; break
			if not prototype:
				originals.append([surfaces,shadow]); continue
			for owner in shadows[shadow]:
				owner.shadow_mesh=prototype
				reused+=1
	return reused

static func share_geometry(map: Node3D) -> Dictionary:
	var boxes=0; var shadows=0
	for path in ["Buildings/NPCResidence","ResidentialElevator"]:
		var branch=map.get_node_or_null(path)
		if branch: boxes+=share_boxes(branch)
	# Scope to the static imported buildings. In particular, leave B01's
	# repair pieces and their authored stock/shadow associations untouched.
	for code in ["A02","A03","A04","A08","B02","B03","B04","B05","B06","B09"]:
		var branch=map.get_node_or_null("Buildings/"+code)
		if branch: shadows+=share_shadows(branch)
	return {"box_rebindings":boxes,"shadow_rebindings":shadows}

# Keep repeated geometry together without changing the order nodes enter
# the tree. In particular, the two apartment blocks and the four gates
# share thousands of meshes, shapes and materials across distant branches.

static func affinity(scene: PackedScene):
	var geometry=null
	for item in scene.get("_bundled").variants:
		# Never pull an attached script into an earlier loading phase.
		if item is Script: return null
		if not geometry and (item is ArrayMesh or item is Shape3D): geometry=item
	return geometry

# Keep neighboring pieces on disk together. Coalesce small fringe cells,
# and keep the original slot numbers so the tree never depends on the read order.
static func regional_layout(package) -> Array[PackedInt32Array]:
	var cells={}
	for slot in package.pieces.size():
		var p=package.piece_centers[slot]
		var cell=Vector2i(floori(p.x/48.),floori(p.z/48.))
		cells.get_or_add(cell,[]).append(slot)
	var layout: Array[PackedInt32Array]=[]
	var cluster=[]
	for cell in cells:
		cluster.append_array(cells[cell])
		if cluster.size()>=PAGE_SIZE/4:
			append_region(package,cluster,layout)
			cluster=[]
	if not cluster.is_empty(): append_region(package,cluster,layout)
	return layout

static func append_region(package,cluster: Array,layout: Array[PackedInt32Array]):
	var local=[]
	for slot in cluster: local.append(package.pieces[slot])
	for batch in page_layout(local):
		var slots=PackedInt32Array()
		var center=Vector3.ZERO
		for i in batch:
			var slot=cluster[i]
			slots.append(slot)
			center+=package.piece_centers[slot]
		layout.append(slots)
		package.page_centers.append(center/slots.size())

# Charge all distinct resident geometry in a piece, not just its first
# mesh. A folded parent, distance pair and shadow may upload different
# buffers. Counting MultiMesh rows here avoids a GPU readback of .buffer.
static func upload_cost(value,costs: Dictionary):
	if value is MultiMesh:
		if costs.has(value): return
		var stride=12 if value.transform_format==MultiMesh.TRANSFORM_3D else 8
		if value.use_colors: stride+=4
		if value.use_custom_data: stride+=4
		costs[value]=Vector2i(0,value.instance_count*stride*4)
		upload_cost(value.mesh,costs)
	elif value is ArrayMesh:
		if costs.has(value): return
		var vertices=0
		for surface in value.get_surface_count(): vertices+=value.surface_get_array_len(surface)
		costs[value]=Vector2i(vertices,0)
		if value.shadow_mesh: upload_cost(value.shadow_mesh,costs)
	elif value is Array:
		for item in value: upload_cost(item,costs)
	elif value is Dictionary:
		for item in value.values(): upload_cost(item,costs)

static func page_layout(pieces: Array) -> Array[PackedInt32Array]:
	# A Dictionary preserves first encounter order. Matching by resource
	# identity (not by name or dimensions) can't merge distinct geometry.
	var batches={}
	for i in pieces.size():
		var key=affinity(pieces[i])
		if key==null: key=i
		if not batches.has(key): batches[key]=[]
		batches[key].append(i)
	var layout: Array[PackedInt32Array]=[]
	var slots=PackedInt32Array()
	var charged={}
	var used=Vector2i.ZERO
	for batch in batches.values():
		for i in batch:
			var costs={}
			upload_cost(pieces[i].get("_bundled").variants,costs)
			var added=Vector2i.ZERO
			var alone=Vector2i.ZERO
			for resource in costs:
				alone+=costs[resource]
				if not charged.has(resource): added+=costs[resource]
			var total=used+added
			# A single large mesh is indivisible. More references to that
			# same object add no upload and should not create extra files.
			if not slots.is_empty() and (slots.size()>=PAGE_SIZE or (added.x>0 and total.x>SHARED_VERTICES_PER_PAGE) or (added.y>0 and total.y>INSTANCE_BYTES_PER_PAGE)):
				layout.append(slots)
				slots=PackedInt32Array()
				charged.clear()
				total=alone
			slots.append(i)
			charged.merge(costs)
			used=total
	if not slots.is_empty(): layout.append(slots)
	return layout

func collect(value,owner: int):
	if typeof(value)==TYPE_OBJECT and not is_instance_valid(value): return
	if value is Resource:
		# Owners are visited in physical page order. Follow stored resources
		# as well as packed node properties; a nested script also ends the prefix.
		if owner>=0 and (value is Script or value.get_script()!=null):
			scripted_pages[owner]=true
			if first_scripted_page<0: first_scripted_page=owner
		if value is Script or value is Shader or value is Font or value is AudioStream or value is VideoStream: return
		if value is Texture2D and not value.is_built_in() and not value is ImageTexture: return
		if owners.has(value) and owners[value]!=owner: shared[value]=true
		else: owners[value]=owner
		if last_owner.get(value,-999)==owner: return
		last_owner[value]=owner
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE: collect(value.get(property.name),owner)
	elif value is Array:
		for child in value: collect(child,owner)
	elif value is Dictionary:
		for child in value.values(): collect(child,owner)
# A large standalone mesh can still share a material with a page-local
# sibling. Give it its own owner so both see the exact same dependencies.
func split_large_meshes():
	for value in owners.keys():
		if not value is ArrayMesh or shared.has(value): continue
		var vertices=0
		for i in value.get_surface_count():
			vertices+=value.surface_get_array_len(i)
		if vertices>=LARGE_MESH_VERTICES: collect(value,-2)

func externalize(value):
	if failed: return
	if typeof(value)==TYPE_OBJECT and not is_instance_valid(value): return
	if value is Resource:
		if seen.has(value): return
		seen[value]=true
		if value is Script or value is Shader or value is Font or value is AudioStream or value is VideoStream: return
		if value is Texture2D and not value.is_built_in() and not value is ImageTexture: return
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE: externalize(value.get(property.name))
		if shared.has(value) and not value is PackedScene:
			var path=directory+"/shared_%05d.res"%saved
			saved+=1
			value.take_over_path(path)
			if ResourceSaver.save(value,path,ResourceSaver.FLAG_COMPRESS)!=OK:
				failed=true; push_error("Cannot save shared startup resource: "+path)
	elif value is Array:
		for child in value: externalize(child)
	elif value is Dictionary:
		for child in value.values(): externalize(child)
func write(package,path: String,can_publish: Callable=Callable()) -> Dictionary:
	assert(package.pages.is_empty() and not package.pieces.is_empty())
	directory=path.get_basename()+"_pages_"+str(Time.get_unix_time_from_system()).replace(".","_")
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(directory)) or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))!=OK:
		push_error("Cannot create startup page directory: "+directory); return {}
	for value in [package.shell,package.motion_libraries,package.cast_profiles,package.geometry_cuts,package.geometry_inputs,package.fitting_patterns,package.entry_props]: collect(value,-1)
	package.page_slots=regional_layout(package) if package.piece_centers.size()==package.pieces.size() else page_layout(package.pieces)
	for number in package.page_slots.size():
		for i in package.page_slots[number]: collect(package.pieces[i],number)
	package.geometry_prefix=package.page_slots.size() if first_scripted_page<0 else first_scripted_page
	# A single scripted piece only fences its own page. Keep later pure
	# geometry eligible for spare I/O slots without changing replay order.
	for number in range(package.geometry_prefix+1,package.page_slots.size()):
		if not scripted_pages.has(number): package.geometry_tail.append(number)
	split_large_meshes()
	externalize(package)
	if failed: discard_unpublished(); return {}
	var count=package.pieces.size(); var pages=PackedStringArray()
	for slots in package.page_slots:
		var page=preload("res://scripts/campaign/neighborhood_package.gd").new()
		for i in slots:
			page.pieces.append(package.pieces[i])
			page.parents.append(package.parents[i])
		var page_path=directory+"/page_%04d.res"%pages.size()
		if ResourceSaver.save(page,page_path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Cannot save startup page: "+page_path); discard_unpublished(); return {}
		pages.append(page_path)
	package.pieces.clear(); package.parents.clear(); package.pages=pages
	var temporary=path+".pages.res"
	if ResourceSaver.save(package,temporary,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot save startup index: "+temporary); discard_unpublished(); return {}
	if can_publish.is_valid() and not can_publish.call():
		push_error("Static inputs changed during preparation; keeping previous startup index.")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		discard_unpublished(); return {}
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))!=OK:
		push_error("Cannot replace startup index: "+path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary)); discard_unpublished(); return {}
	return {"pages":pages.size(),"geometry_prefix":package.geometry_prefix,"extra_geometry":package.geometry_tail.size(),"pieces":count,"shared_resources":saved,"directory":directory}

func discard_unpublished():
	# Only this call's previously nonexistent directory. Never sweep old
	# generations: their indices may still be live or retained for recovery.
	var dir=DirAccess.open(directory)
	if not dir: return
	for file in dir.get_files():
		if file.ends_with(".res") and (file.begins_with("page_") or file.begins_with("shared_")):
			dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
