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
			if str(scene.get_node_type(j+1))!=row["class"] or str(scene.get_node_name(j+1))!="Proxy"+str(j): return "Wrong proxy in chunk %s row %s"%[i,j]
			var shape=property_value(scene,j+1,expected)
			if expected==&"occluder":
				if not shape is Occluder3D: return "Missing occluder: "+str(row.path)
				continue
			if shape!=null or property_value(scene,j+1,&"skin")!=null:
				return "Thermal template duplicates source geometry: "+str(row.path)
			if not row.get("layout") is Vector2i or row.layout.x<0 or (row.layout.y!=-1 if expected==&"mesh" else row.layout.y<0):
				return "Invalid thermal mesh layout: "+str(row.path)
			if not property_value(scene,j+1,&"material_override") is ShaderMaterial:
				return "Missing thermal material: "+str(row.path)
		count+=rows.size()
	return "" if count==entry.count else "Recorded header does not count all proxies"

# Check the actual geometry after loading, not just the shape of a template.
# Buffer readback belongs to offline acceptance, never the first camera frame.
static func binding_error(registry,entry: Dictionary) -> String:
	if registry.entries.size()!=entry.count or registry.proxy_count!=entry.count:
		return "Thermal bindings do not cover the entire map"
	for id in registry.entries:
		var row=registry.entries[id]
		var source=row.source.get_ref(); var proxy=row.proxy
		if not row.offline or not is_instance_valid(source) or source.get_instance_id()!=id or not is_instance_valid(proxy):
			return "Unbound thermal source: "+str(id)
		if source is MeshInstance3D:
			if not source.mesh or proxy.mesh!=source.mesh or proxy.skin!=source.skin:
				return "Mesh or skin not shared: "+str(row.prepared_path)
			var skeleton=source.get_node_or_null(source.skeleton) if not source.skeleton.is_empty() else null
			if skeleton is Skeleton3D and proxy.get_node_or_null(proxy.skeleton)!=skeleton:
				return "Skeleton not bound: "+str(row.prepared_path)
		elif source is MultiMeshInstance3D:
			var batch=source.multimesh
			if not batch or not batch.mesh or proxy.multimesh!=batch:
				return "MultiMesh not shared: "+str(row.prepared_path)
			if batch.instance_count>0 and batch.buffer.is_empty():
				return "Empty thermal instance buffer: "+str(row.prepared_path)
		elif not source is OccluderInstance3D or not same_occluder(source.occluder,proxy.occluder):
			return "Wrong thermal occluder: "+str(row.prepared_path)
	return ""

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
