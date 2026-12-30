extends RefCounted
## The visual extension of the district has two renditions of every family:
## one complete MultiMesh and its spatial cells. Keep the heavy facades in
## cells for per-lens culling and LOD; submit tiny fixed details only once.
const MAX_TRIS=100
const Walkups=preload("res://scripts/campaign/walkup_shell.gd")

static func flat_tile(mesh: Mesh) -> bool:
	if mesh is PlaneMesh: return mesh.subdivide_width==0 and mesh.subdivide_depth==0
	# Crossings are imported quads rather than procedural planes.
	if not mesh is ArrayMesh or mesh.get_surface_count()!=1: return false
	return mesh.surface_get_array_index_len(0)==6 and mesh.get("_surfaces")[0].get("lods",[]).is_empty()

static func coherent(source: MultiMeshInstance3D,cells: Array) -> bool:
	if not source or source.visible or not source.get_meta("spatially_partitioned",false): return false
	var full=source.multimesh
	if not full or not full.mesh or full.visible_instance_count!=-1 or full.instance_count<=0: return false
	if source.material_override or source.material_overlay or source.visibility_range_begin or source.visibility_range_end: return false
	var count=0
	for node in cells:
		var chunk: MultiMesh=node.multimesh
		if not node.visible or not chunk or chunk.mesh!=full.mesh or chunk.visible_instance_count!=-1: return false
		if chunk.transform_format!=full.transform_format or chunk.use_colors!=full.use_colors or chunk.use_custom_data!=full.use_custom_data: return false
		if node.get_parent()!=source.get_parent() or node.transform!=source.transform or node.layers!=source.layers: return false
		if node.material_override or node.material_overlay or node.visibility_range_begin or node.visibility_range_end: return false
		if node.cast_shadow!=source.cast_shadow or node.lod_bias!=source.lod_bias or node.transparency!=source.transparency: return false
		count+=chunk.instance_count
	return count==full.instance_count

static func split_family(source: MultiMeshInstance3D,cells: Array,rows: Dictionary) -> Array:
	var mesh: ArrayMesh=rows[source][1].mesh
	var low: ArrayMesh=rows[source][2].mesh
	if not mesh.has_meta("skyline_surface") or low.get_surface_count()!=mesh.get_surface_count(): return []
	for node in [source]+cells:
		if not rows.has(node) or rows[node][1].mesh!=mesh or rows[node][2].mesh!=low: return []
		if node.multimesh!=rows[node][1] and node.multimesh!=rows[node][2]: return []
	# Reuse packed surfaces, including tier indices and live haze materials.
	# Only fixed geometry identical at both quality settings may be shared.
	var high_data=mesh.get("_surfaces")
	var low_data=low.get("_surfaces")
	var body=[]; var reduced=[]; var trim=[]
	var skyline=mesh.get_meta("skyline_surface")
	var index=-1
	for i in high_data.size():
		var count=mesh.surface_get_array_index_len(i)
		if i==skyline: index=body.size()
		elif count>0 and count<=3*MAX_TRIS and high_data[i].get("lods",[]).is_empty() and high_data[i]==low_data[i]:
			trim.append(high_data[i])
			continue
		body.append(high_data[i]); reduced.append(low_data[i])
	if trim.is_empty() or index<0: return []
	var facade=ArrayMesh.new(); facade.set("_surfaces",body)
	var distant=ArrayMesh.new(); distant.set("_surfaces",reduced)
	# Changing a cell's bounds can change LOD for narrow camera lenses.
	if facade.get_aabb()!=mesh.get_aabb() or distant.get_aabb()!=low.get_aabb(): return []
	facade.set_meta("skyline_surface",index)
	var detail=ArrayMesh.new(); detail.set("_surfaces",trim)
	return [facade,distant,detail]

static func variant(original: MultiMesh,mesh: Mesh,data: PackedFloat32Array) -> MultiMesh:
	var result=MultiMesh.new()
	result.transform_format=original.transform_format
	result.physics_interpolation_quality=original.physics_interpolation_quality
	result.use_colors=original.use_colors; result.use_custom_data=original.use_custom_data
	result.custom_aabb=original.custom_aabb; result.mesh=mesh
	result.instance_count=original.instance_count
	result.buffer=data
	return result

static func mount(map: Node3D,loading=null,ticket: int=0) -> bool:
	if loading and ticket!=loading.generation: return false
	if map.get_meta("layout_revision","")!="huaiyin-v6" or not map.has_meta("native_city_rows") or map.has_meta("city_detail_batches"): return true
	var root=map.get_node_or_null("Backdrop/ContinuousNeighborhood")
	if not root: return true
	var rows={}; var groups={}
	for row in map.get_meta("native_city_rows"): rows[row[0]]=row
	for node in root.get_children():
		if not node is MultiMeshInstance3D or not node.has_meta("spatial_chunk_source"): continue
		var path=node.get_meta("spatial_chunk_source")
		if not groups.has(path): groups[path]=[]
		groups[path].append(node)
	var reveal=[]; var hide=[]; var changes=[]; var air_groups=[]
	var flats={}; var facades={}
	var clock=Time.get_ticks_usec()
	for path in groups:
		var source=map.get_node_or_null(path) as MultiMeshInstance3D
		if not source or source.get_parent()!=root or not source.multimesh: continue
		var cells=groups[path]
		if flat_tile(source.multimesh.mesh):
			if coherent(source,cells):
				hide.append_array(cells)
				reveal.append(source)
			continue
		var walkup=not rows.has(source) and Walkups.matches(source)
		if (not walkup and not rows.has(source)) or not coherent(source,cells): continue
		var shape: ArrayMesh
		var parts=[]
		if walkup:
			var old=source.multimesh.mesh.surface_get_material(0)
			if not old or not old.next_pass is ShaderMaterial: continue
			var atlas=old.next_pass.get_shader_parameter("alpha_texture")
			if not atlas or not atlas.resource_path.ends_with("_houses.png"): continue
			shape=Walkups.new().build(source)
			# Startup pages may own different material objects for the same sheet.
			facades[atlas.resource_path]=shape.surface_get_material(0)
		else:
			parts=split_family(source,cells,rows)
			if parts.is_empty(): continue
			air_groups.append([source,parts,rows[source][1].mesh.get_aabb()])
			var trim=variant(rows[source][1],parts[2],rows[source][1].buffer)
			changes.append([rows[source],trim,trim])
			reveal.append(source)
		for node in cells:
			if walkup:
				# One opaque surface with two index tiers instead of a second
				# haze draw. Keep the hidden master and all source buffers.
				var cell=variant(node.multimesh,shape,node.multimesh.buffer)
				var bounds=cell.custom_aabb
				if bounds.has_volume():
					cell.custom_aabb=AABB(bounds.position-Vector3(1,0,1),bounds.size+Vector3(2,6,2))
				flats[node]=cell
			else:
				# Both quality presets use the same transforms. Read them only once.
				var row=rows[node]
				var data=row[1].buffer
				changes.append([row,variant(row[1],parts[0],data),variant(row[2],parts[1],data)])
			if loading and Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
				await loading.get_tree().process_frame
				if ticket!=loading.generation or not is_instance_valid(map) or map.is_queued_for_deletion(): return false
				clock=Time.get_ticks_usec()
	# Publish together. A cancelled load leaves even the hidden resources
	# and the quality switch untouched. Never edit a shared MultiMesh.
	for change in changes:
		var row=change[0]
		row[0].multimesh=change[2 if row[0].multimesh==row[2] else 1]
		row[1]=change[1]; row[2]=change[2]
	for node in hide: node.hide()
	for node in reveal: node.show()
	for node in flats: node.multimesh=flats[node]
	if not facades.is_empty(): map.set_meta("walkup_facades",facades)
	if not air_groups.is_empty(): map.set_meta("city_air_groups",air_groups)
	map.set_meta("city_detail_batches",true)
	return true
