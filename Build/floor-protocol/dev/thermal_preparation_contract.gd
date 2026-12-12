extends RefCounted
## Offline acceptance. Do not weaken the release loader to accept stale data.
const Loading=preload("res://scripts/campaign/loading_screen.gd")
const Thermal=preload("res://scripts/campaign/thermal_preparation.gd")
const Offline=preload("res://scripts/campaign/offline_preparation.gd")
const Registry=preload("res://scripts/campaign/phone_thermal_scene.gd")
const SHAPE_PROPERTIES={"MeshInstance3D":&"mesh","MultiMeshInstance3D":&"multimesh","OccluderInstance3D":&"occluder"}

static func maps() -> Array:
	if Loading.SCENES!=Thermal.MAPS or Thermal.MAPS.is_empty(): return []
	var seen=[]
	for path in Thermal.MAPS:
		if path in seen or not ResourceLoader.exists(path,"PackedScene"): return []
		seen.append(path)
	return seen

static func property_value(scene: SceneState,node: int,key: StringName):
	for index in scene.get_node_property_count(node):
		if scene.get_node_property_name(node,index)==key: return scene.get_node_property_value(node,index)
	return null

static func inspect(product: Resource,renderer: String,inputs: Dictionary) -> String:
	var destinations=maps()
	if destinations.is_empty(): return "Loader and thermal baker do not name the same existing maps"
	if product==null or product.version!=Thermal.VERSION or product.renderer!=renderer or product.inputs!=inputs: return "Thermal renderer, version, or source inputs differ"
	if product.maps.size()!=destinations.size(): return "Unexpected thermal destinations"
	for path in destinations:
		var entry=product.maps.get(path,{})
		var error=inspect_entry(entry)
		if not error.is_empty(): return path+": "+error
	return ""

static func inspect_entry(entry: Dictionary) -> String:
	if not entry.get("origin") is Transform3D or not entry.get("count") is int or int(entry.count)<=0: return "No actual recorded map content"
	if not entry.get("materials") is Dictionary or not entry.materials.get(34.0) is ShaderMaterial: return "Missing warm material"
	if not entry.get("chunks") is Array or entry.chunks.is_empty(): return "No packed chunks"
	var count=0
	for i in entry.chunks.size():
		var item=entry.chunks[i]
		if not item is Dictionary or not item.get("rows") is Array or not item.get("scene") is PackedScene: return "Invalid chunk "+str(i)
		var rows=item.rows
		if rows.is_empty() or rows.size()>Thermal.CHUNK_SIZE or (i<entry.chunks.size()-1 and rows.size()!=Thermal.CHUNK_SIZE): return "Unexpected chunk row count "+str(i)
		var scene=item.scene.get_state()
		if scene.get_node_count()!=rows.size()+1 or scene.get_node_type(0)!=&"Node3D": return "Packed proxy count differs in chunk "+str(i)
		for j in rows.size():
			var row=rows[j]; var expected=SHAPE_PROPERTIES.get(str(row.get("class","")),&"") if row is Dictionary else &""
			if expected==&"" or not row.get("path") is NodePath or row.path.is_empty() or not row.get("address") is Array or row.address.is_empty() or not row.get("name") is String or row.name.is_empty(): return "Invalid source in chunk %s row %s"%[i,j]
			if str(scene.get_node_type(j+1))!=row["class"] or str(scene.get_node_name(j+1))!="Proxy"+str(j) or not property_value(scene,j+1,expected) is Resource: return "Wrong or empty proxy in chunk %s row %s"%[i,j]
		count+=rows.size()
	return "" if count==entry.count else "Recorded header does not count all proxies"

static func same_serialized_rows(original: Resource,reloaded: Resource) -> bool:
	# Compare real Variant values, not Variant binary representation/padding.
	for path in maps():
		var before=original.maps[path]; var after=reloaded.maps[path]
		if before.origin!=after.origin or before.count!=after.count or before.chunks.size()!=after.chunks.size(): return false
		var before_keys=before.materials.keys(); var after_keys=after.materials.keys(); before_keys.sort(); after_keys.sort()
		if before_keys!=after_keys: return false
		for chunk in before.chunks.size():
			if before.chunks[chunk].rows!=after.chunks[chunk].rows: return false
	return true

static func same_occluder(a: Occluder3D,b: Occluder3D) -> bool:
	if a==null or b==null: return false
	if a==b: return true
	# Native types expose their canonical vertices and indices, including the
	# renderer's own box/quad/sphere tessellation, not only their AABBs.
	return a.get_class()==b.get_class() and a.get_vertices()==b.get_vertices() and a.get_indices()==b.get_indices()

static func occluder_error(map: Node3D,entry: Dictionary) -> String:
	var registry=Registry.new()
	for item in entry.chunks:
		var scene=item.scene.get_state()
		for i in item.rows.size():
			var row=item.rows[i]
			if row["class"]!="OccluderInstance3D": continue
			# Resolve exactly as install_chunk resolves it; then catch an old
			# anonymous/same-name source with a different actual shape.
			var source=map.get_node_or_null(row.path) if not str(row.path).contains("@") else null
			if not registry.matches_source(source,row): source=Offline.node_at(map,row.address)
			if not registry.matches_source(source,row) or not same_occluder(source.occluder,property_value(scene,i+1,&"occluder")):
				return "Occluder does not match its original triangles: "+str(row.path)
			# The prepared maps and the thermal stage are children of a
			# Viewport / non-transforming Node. The proxy stores world pose.
			var pose=property_value(scene,i+1,&"transform")
			if source.global_transform!=(Transform3D.IDENTITY if pose==null else pose):
				return "Occluder does not match its original pose: "+str(row.path)
	return ""
