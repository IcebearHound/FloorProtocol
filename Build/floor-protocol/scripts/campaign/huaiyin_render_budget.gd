extends RefCounted
const Street=preload("res://scripts/campaign/street_visibility.gd")
const TREE_LOD="res://assets/huaiyin-v6-tree-canopy-lod.res"
const CITY_INDICES=preload("res://assets/huaiyin-city-index-lods.res")
const SKYLINE=preload("res://assets/huaiyin-skyline-indices.res")

static func city_signature(source: ArrayMesh) -> String:
	var hash=HashingContext.new(); hash.start(HashingContext.HASH_SHA256)
	for surface in source.get("_surfaces"):
		var row=[]
		for key in ["format","primitive","vertex_count","vertex_data","attribute_data","skin_data","index_count","index_data","aabb","uv_scale"]: row.append(surface.get(key))
		hash.update(var_to_bytes(row))
	return hash.finish().hex_encode()

static func city_lod(source: ArrayMesh) -> ArrayMesh:
	# Only the reviewed complex meshes benefit. Light authored facades retain
	# their original identity, including every window. Unknown assets stay whole.
	var indices=0
	for surface in source.get_surface_count(): indices+=source.surface_get_array_index_len(surface)
	if indices<30000 or CITY_INDICES.get_meta("version",0)!=1: return source
	var entry: Dictionary=CITY_INDICES.get_meta("entries",{}).get(city_signature(source),{})
	if entry.is_empty() or int(entry.after_triangles)>=int(entry.before_triangles) or entry.surfaces.size()!=source.get_surface_count(): return source
	var surfaces=source.get("_surfaces").duplicate(true)
	for surface in source.get_surface_count():
		var selected: Dictionary=entry.surfaces[surface]
		var count=int(selected.index_count); var stride=int(selected.stride)
		var bytes: PackedByteArray=selected.index_data
		var vertex_count=source.surface_get_array_len(surface)
		if count<=0 or count%3!=0 or stride not in [2,4] or bytes.size()!=count*stride: return source
		for index in count:
			var vertex=bytes.decode_u16(index*2) if stride==2 else bytes.decode_u32(index*4)
			if vertex>=vertex_count: return source
		surfaces[surface].index_count=count; surfaces[surface].index_data=bytes
		# Low quality has a different first index buffer. Retain the
		# distant tiers only if even the closest tier is lighter than it.
		if surface!=source.get_meta("skyline_surface",-1) or surfaces[surface].lods[1].size()>=bytes.size():
			surfaces[surface].erase("lods")
		# Bind the live material, including runtime distance haze, never an
		# editor snapshot. Every other original packed attribute stays intact.
		surfaces[surface].material=source.surface_get_material(surface)
	var mesh=ArrayMesh.new(); mesh.set("_surfaces",surfaces)
	mesh.resource_name=source.resource_name; mesh.custom_aabb=source.custom_aabb
	return mesh

static func city_sources(map: Node3D) -> Dictionary:
	var sources={}; var backdrop=map.get_node_or_null("Backdrop")
	if not backdrop: return sources
	for node in backdrop.find_children("*","MultiMeshInstance3D",true,false):
		if not node.multimesh or not node.multimesh.mesh is ArrayMesh: continue
		var source=node.multimesh.mesh
		if not sources.has(source): sources[source]=[]
		sources[source].append(node)
	return sources

static func restore_legacy_city(map: Node3D):
	if not map.has_meta("low_city_rows"): return
	var backdrop=map.get_node_or_null("Backdrop")
	var haze: Array=backdrop.get_meta("distance_materials",[]) if backdrop else []
	for row in map.get_meta("low_city_rows"):
		if is_instance_valid(row[0]):
			if row[0].multimesh: row[0].multimesh.mesh=row[1]
			row[0].material_override=row[2]
		haze.erase(row[4])
	if backdrop: backdrop.set_meta("distance_materials",haze)
	map.remove_meta("low_city_rows"); map.remove_meta("city_quality")

# The page owns both immutable MultiMeshes (same materials, opposite index
# tiers). Store paths, not pointers into the baker's temporary scene tree.
static func bake_city(map: Node3D):
	prepare_city(map)
	if not map.has_meta("native_city_rows"): return
	var paths: Array[NodePath]=[]
	for row in map.get_meta("native_city_rows"):
		row[0].set_meta("startup_distance_pair",[row[1],row[2]])
		paths.append(map.get_path_to(row[0]))
	map.remove_meta("native_city_rows")
	map.set_meta("startup_city_paths",paths)

static func restore_city(map: Node3D) -> bool:
	if not map.has_meta("startup_city_paths"): return false
	var rows=[]
	for path in map.get_meta("startup_city_paths"):
		var node=map.get_node_or_null(path) as MultiMeshInstance3D
		if not node: return false
		var pair=node.get_meta("startup_distance_pair",[])
		if pair.size()!=2 or node.multimesh!=pair[0] or not pair[1] is MultiMesh: return false
		rows.append([node,pair[0],pair[1]])
	map.set_meta("native_city_rows",rows)
	return true

static func prepare_city(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	restore_legacy_city(map)
	if map.has_meta("native_city_rows") or restore_city(map): return
	var rows=[]; var sources=city_sources(map); var instances={}
	for source in sources:
		var mesh=city_lod(source)
		if mesh==source: continue
		for node in sources[source]:
			var original=node.multimesh
			if not instances.has(original):
				var reduced=original.duplicate(); reduced.mesh=mesh; instances[original]=reduced
			rows.append([node,original,instances[original]])
	map.set_meta("native_city_rows",rows)

static func prepare_city_async(map: Node3D,loading,ticket: int) -> bool:
	if ticket!=loading.generation or not is_instance_valid(map): return false
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("native_city_rows"): return true
	if restore_city(map): return true
	# Build locally; cancellation never installs a partial cache or changes
	# visible meshes. This runs after static capture, before gameplay input.
	var rows=[]; var sources=city_sources(map); var instances={}
	for source in sources:
		var mesh=city_lod(source)
		if mesh!=source:
			for node in sources[source]:
				var original=node.multimesh
				if not instances.has(original):
					# Changing MultiMesh.mesh can synchronously rebuild renderer
					# state for every instance. Prepare both immutable buffers now;
					# a quality click only selects the already-ready resource.
					var reduced=original.duplicate(); reduced.mesh=mesh; instances[original]=reduced
				rows.append([node,original,instances[original]])
				if rows.size()%8==0:
					await loading.get_tree().process_frame
					if ticket!=loading.generation or not is_instance_valid(map): return false
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(map): return false
	map.set_meta("native_city_rows",rows)
	return true

static func set_quality(map: Node3D,level: int):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	restore_legacy_city(map)
	if map.get_meta("city_quality",-1)==level: return
	prepare_city(map)
	for row in map.get_meta("native_city_rows",[]):
		if not is_instance_valid(row[0]) or not row[0].multimesh: continue
		var instances=row[2] if level==0 else row[1]
		if row[0].multimesh!=instances: row[0].multimesh=instances
	map.set_meta("city_quality",level)
static func retire_base_occluders(map: Node3D) -> int:
	if map.get_meta("layout_revision","")!="huaiyin-v6": return 0
	var baked=map.get_node_or_null("BakedOcclusion")
	if not baked: return 0
	# This bake describes the BASE map, before runtime hospital rotation,
	# service-building moves, replacement ground, transparent windows and
	# new door/window apertures. Those invisible old solids must not reject
	# current geometry as the camera moves. Keep spatial batches, frustum
	# culling, detail distances and LODs; only retire the stale occlusion data.
	# A future bake must be made after ALL runtime geometry changes to be safe.
	baked.hide()
	map.set_meta("retired_base_occluders",baked.get_child_count())
	return baked.get_child_count()

static func apply_tree_lods(map: Node3D) -> int:
	if RenderingServer.get_current_rendering_method() not in ["forward_plus","gl_compatibility"]: return 0
	var decoration=map.get_node_or_null("Decoration")
	if not decoration: return 0
	var candidate: ArrayMesh=load(TREE_LOD)
	var leaves: ShaderMaterial
	var bark: ShaderMaterial
	var count=0
	for feature in decoration.get_children():
		if not str(feature.name).begins_with("FEATURE-"): continue
		for node in feature.get_children():
			if not node is MeshInstance3D: continue
			if node.has_meta("lod_source_mesh"): count+=1; continue
			var source=node.mesh
			if not source is ArrayMesh or source.get_surface_count()!=1: continue
			if source.surface_get_array_len(0)!=220050 or source.surface_get_array_index_len(0)!=1244160: continue
			if not leaves:
				leaves=ShaderMaterial.new()
				leaves.shader=preload("res://shaders/street_sophora.gdshader")
				bark=ShaderMaterial.new()
				bark.shader=preload("res://shaders/avenue_bark.gdshader")
				bark.set_shader_parameter("bark",preload("res://huaiyin_v6/assets/trailer/BarkDecidious.jpg"))
				bark.set_shader_parameter("grain",preload("res://assets/fieldwork/ash.png"))
				bark.set_shader_parameter("wash",preload("res://assets/fieldwork/rain_limewash.png"))
			# Keep every branch, placement, collision and the authored source
			# unmodified. Only fit the four parts of this specific prefab.
			for limb in feature.get_children():
				if limb is MeshInstance3D and limb.mesh is ArrayMesh and limb.mesh.get_surface_count()==1 and limb.mesh.surface_get_array_len(0) in [332,4648,2988,664]:
					limb.material_override=bark
			node.set_meta("lod_source_mesh",source)
			node.mesh=candidate
			node.material_override=leaves
			node.extra_cull_margin=.12
			node.lod_bias=1.0
			count+=1
	return count

# Only the distant metal and cornice trim gets new index levels. Godot picks
# the level from the projected error of each city cell for EACH lens. Near
# geometry, glass, windows, lighting and haze retain the original attributes.
# These three buffers are coupled to specific packed vertices in the district
# (the same geometry keys as CITY_INDICES), not a node or material name.
static func skyline_mesh(source: ArrayMesh) -> ArrayMesh:
	if source.has_meta("skyline_surface"): return source
	var heavy=false
	for i in source.get_surface_count():
		if source.surface_get_array_index_len(i)>=30000: heavy=true; break
	if not heavy: return source
	var tier: Dictionary=SKYLINE.get_meta("entries").get(city_signature(source),{})
	if tier.is_empty(): return source
	var surface=int(tier.surface)
	var surfaces=source.get("_surfaces").duplicate(true)
	surfaces[surface].lods=tier.lods
	var result=ArrayMesh.new()
	result.set("_surfaces",surfaces)
	result.resource_name=source.resource_name
	result.custom_aabb=source.custom_aabb
	result.shadow_mesh=source.shadow_mesh
	result.set_meta("skyline_surface",surface)
	return result

static func fit_skyline(map: Node3D):
	if map.has_meta("native_city_rows") or map.get_meta("layout_revision","")!="huaiyin-v6": return
	var families=city_sources(map)
	for source in families:
		var mesh=skyline_mesh(source)
		if mesh==source: continue
		# The imported MultiMeshes can also be in a second, still loading scene.
		# Keep instance transforms intact and never modify a shared source.
		var variants={}
		for node in families[source]:
			var original=node.multimesh
			if not variants.has(original):
				var variant=original.duplicate()
				variant.mesh=mesh
				variants[original]=variant
			node.multimesh=variants[original]

## Forward+ uses both spatial tiers. GL keeps cheap ground batches intact;
## splitting only the expensive distant buildings avoids extra submissions.
static func select_spatial_batches(map: Node3D):
	fit_skyline(map)
	var shapes={}
	var split_ground=RenderingServer.get_current_rendering_method()!="gl_compatibility"
	for node in map.find_children("*","MultiMeshInstance3D",true,false):
		var path=str(node.get_meta("spatial_chunk_source",str(map.get_path_to(node))))
		var enabled=split_ground or path.begins_with("Backdrop/")
		if node.has_meta("spatially_partitioned"): node.visible=not enabled
		elif node.has_meta("spatial_chunk_source"): node.visible=enabled
		if node.visible and path.begins_with("Ground/Ground_"):
			preload("res://scripts/campaign/ground_slab.gd").fit(node,shapes)
	return "all" if split_ground else "background"

static func preserve_tunnel_ends(map: Node3D) -> int:
	# These close 200 m tunnels. Their 7 m size must not classify them as
	# dispensable nearby detail, or the sky leaks through the track envelope.
	var count=0
	for side in ["West","East"]:
		var cap=map.get_node_or_null("Underground/DistantTrackTunnels/"+side+"/BlackTermination")
		if not cap: continue
		cap.visibility_range_begin=0; cap.visibility_range_end=0
		cap.visibility_range_end_margin=0
		count+=1
	return count

## Size-based detail distances retain large building silhouettes. Rendering
## visibility never disables collisions, interactions or authoritative actors.
static func apply(map: Node3D):
	var count=0
	# Background city blocks never cast useful shadows into the playable
	# compound. Their eight million distant triangles dominated gate frames.
	var backdrop=map.get_node_or_null("Backdrop")
	if backdrop:
		for geometry in backdrop.find_children("*","GeometryInstance3D",true,false): geometry.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh in map.find_children("*","MeshInstance3D",true,false):
		if mesh.has_meta(Street.MANAGED): continue
		var path=str(map.get_path_to(mesh))
		# Preserve the authored distances for the batched flowers, tools and tiles.
		if not mesh.mesh or path.begins_with("Backdrop/") or path.begins_with("Buildings/ParkLodges/"): continue
		if path.begins_with("Ground/CourtyardPlanters/") or path.begins_with("Ground/GardenLandscape/"):
			mesh.visibility_range_end=200; mesh.visibility_range_end_margin=10; continue
		if mesh.ignore_occlusion_culling: continue # Authored indoor furniture.
		var bounds: AABB=mesh.global_transform*mesh.mesh.get_aabb()
		var extent=maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
		var distance=22.0 if extent<.3 else 42.0 if extent<1 else 75.0 if extent<3 else 130.0 if extent<8 else 360.0
		# The west gallery alone is 138 m long. Its small end wall and
		# individual arch segments must outlive the longest sightline.
		if path.begins_with("Underground/") and (str(mesh.get_meta("source_node","")).begins_with("Serwers_") or
				mesh.name in ["WestTunnelCap","NorthTunnelCap","SouthSewerEnd","ServiceEndWall_3","ServiceEndWall_4"]):
			distance=maxf(distance,180.)
		elif path.begins_with("AccessShafts/") and (str(mesh.name).begins_with("ShaftLining_") or path.contains("/AlignedLadder/") or mesh.name=="LadderAnchors"):
			distance=180.
		elif mesh.has_meta("pipe_station") or mesh.name=="PipeClosures":
			distance=130.
		elif path.begins_with("Underground/MetroLayoutStudy/") and path.contains("Fixture"):
			distance=75. # Keep the suspension rods as long as their lamp.
		mesh.visibility_range_end=distance; mesh.visibility_range_end_margin=4.0
		if extent<1.2: mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		count+=1
	for light in map.find_children("*","OmniLight3D",true,false):
		light.distance_fade_enabled=true; light.distance_fade_begin=35; light.distance_fade_length=12
	var sun=map.get_node_or_null("Sun")
	if sun:
		sun.directional_shadow_max_distance=55
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	preserve_tunnel_ends(map)
	return count

static func ground_occlusion(map: Node3D):
	if map.has_node("CurrentGroundOcclusion"): return
	var holder=Node3D.new(); holder.name="CurrentGroundOcclusion"; map.add_child(holder)
	# Use only current opaque ground surfaces, retaining every authored hole
	# for ladders and station entrances. This replaces none of the old bake.
	for node in map.get_node("Ground").find_children("*","MeshInstance3D",true,false):
		if not node.mesh or not node.is_visible_in_tree(): continue
		var path=str(map.get_path_to(node)).to_lower()
		if "lawnpatch" in path or "grass" in path or "pond" in path: continue
		var pose=map.global_transform.affine_inverse()*node.global_transform
		var bounds: AABB=pose*node.mesh.get_aabb()
		if bounds.size.x*bounds.size.z<6 or bounds.size.y>1: continue
		var vertices=PackedVector3Array(); var indices=PackedInt32Array(); var faces=node.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var a=pose*faces[i]; var b=pose*faces[i+1]; var c=pose*faces[i+2]
			if absf((b-a).cross(c-a).normalized().y)<.98: continue
			var offset=vertices.size(); vertices.append_array(PackedVector3Array([a,b,c])); indices.append_array(PackedInt32Array([offset,offset+1,offset+2]))
		if indices.is_empty(): continue
		var occluder=ArrayOccluder3D.new(); occluder.set_arrays(vertices,indices)
		var instance=OccluderInstance3D.new(); instance.occluder=occluder; holder.add_child(instance)
