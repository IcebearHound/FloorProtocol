extends RefCounted
## Build-time cabinet assembly. Runtime only instantiates exact meshes, shapes
## and animation pivots; edited geometry/transforms use the original builder.
const PATH="res://assets/apartment-cabinets.res"
const VERSION=2
const Cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
const VISUAL_FIELDS=["layers","cast_shadow","extra_cull_margin","visibility_range_begin","visibility_range_end","visibility_range_begin_margin","visibility_range_end_margin","visibility_range_fade_mode","lod_bias","gi_mode","ignore_occlusion_culling","transparency","sorting_offset","sorting_use_aabb_center"]
static var recording=false
static var checked=false
static var cache: Resource
static var hits=0
static var misses=0
static func key(group: Node3D,source: MeshInstance3D,asset: String,index: int) -> String:
	var ctx=HashingContext.new(); ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes([VERSION,asset,index,group.global_transform,source.global_transform,source.transform,source.visible,source.get_meta("cut_surface_origins",PackedInt32Array())]))
	for field in VISUAL_FIELDS: ctx.update(var_to_bytes(source.get(field)))
	for bytes in Cut.geometry(source.mesh).bytes: ctx.update(bytes)
	return ctx.finish().hex_encode()
static func fetch(id: String):
	if not checked:
		checked=true
		if ResourceLoader.exists(PATH): cache=load(PATH)
	if not recording and cache and cache.entries.has(id): hits+=1; return cache.entries[id]
	misses+=1; return null
static func own(node: Node,root: Node):
	node.scene_file_path=""
	for child in node.get_children(): child.owner=root; own(child,root)
static func detach_owners(node: Node):
	node.owner=null
	for child in node.get_children(): detach_owners(child)
static func record(id: String,source: MeshInstance3D,rig: Node3D,bounds: AABB):
	if not cache: cache=preload("res://scripts/campaign/geometry_cut_cache.gd").new()
	rig.bake_animation()
	var holder=Node3D.new()
	holder.add_child(source.duplicate()); holder.add_child(rig.duplicate())
	own(holder,holder)
	var packed=PackedScene.new(); var error=packed.pack(holder)
	holder.free()
	assert(error==OK)
	var check=packed.instantiate(); var loaded_rig=check.get_child(1)
	for leaf in rig.get_meta("baked_animation").leaves: assert(loaded_rig.animation_node(leaf.path) is Node3D)
	for drawer in rig.get_meta("baked_animation").drawers: assert(loaded_rig.animation_node(drawer.path) is MeshInstance3D)
	check.free()
	cache.entries[id]={"scene":packed,"bounds":bounds}
static func bind_materials(node: Node,materials: Array,source: MeshInstance3D):
	if node is MeshInstance3D and node.has_meta("cut_surface_origins"):
		node.mesh=node.mesh.duplicate()
		var indices=node.get_meta("cut_surface_origins")
		for s in indices.size(): node.mesh.surface_set_material(s,materials[indices[s]])
		node.material_override=source.material_override; node.material_overlay=source.material_overlay
	for child in node.get_children(): bind_materials(child,materials,source)
static func restore(entry: Dictionary,group: Node3D,source: MeshInstance3D):
	var materials=[]
	for s in source.mesh.get_surface_count(): materials.append(source.get_active_material(s))
	var holder=entry.scene.instantiate()
	bind_materials(holder,materials,source)
	var baked_source=holder.get_child(0); var rig=holder.get_child(1)
	# Keep the authored source node/path and its ordering. Other layout objects
	# may refer to it; only its generated mesh and collision children change.
	source.mesh=baked_source.mesh
	for s in source.mesh.get_surface_count(): source.set_surface_override_material(s,null)
	for child in source.get_children(): child.free()
	for child in baked_source.get_children(): detach_owners(child); baked_source.remove_child(child); source.add_child(child)
	for meta in baked_source.get_meta_list(): source.set_meta(meta,baked_source.get_meta(meta))
	detach_owners(rig); holder.remove_child(rig); group.add_child(rig)
	holder.free()
