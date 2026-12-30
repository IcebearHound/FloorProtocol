extends RefCounted
## Only deterministic, static render preparation is recorded. Runtime actors,
## navigation RIDs, signals and gameplay state never enter this cache.
const VERSION=2
const DIRECTORY="res://assets/prepared/"
const INPUTS=["scripts","scenes","assets","huaiyin_v6","shaders","addons"]
const LAYOUT_KEYS=["shared_home_prepare","huaiyin_device_fittings_apply","huaiyin_home_furniture_apply","huaiyin_home_props_apply","huaiyin_shop_finish_apply","huaiyin_grass_apply"]
const RENDER_KEYS=["huaiyin_passages_apply","huaiyin_windows_apply","interior_surface_stability_apply","huaiyin_streetlights_apply","huaiyin_render_budget_ground_occlusion","foliage_stability_apply","apartment_render_batches_apply","current_geometry_occlusion_apply","apartment_surface_batches_apply"]
static var recording=false
static var disabled=false
static var checked=false
static var data: Resource
static var hits=0
static var misses=0
static var validated_inputs: Dictionary={}
static func current_inputs() -> Dictionary:
	if validated_inputs.is_empty(): validated_inputs=inventory("res://",{})
	return validated_inputs

# Editor reuse only. Keep the full inventory (including timestamps) for
# publication checks; a checkout may touch every otherwise identical script.
# Neither the boot card nor HUD hold prompts author world or thermal data.
const PRESENTATION_ONLY=["res://scripts/startup.gd","res://scripts/interaction_feedback.gd"]
static func inputs_match(expected: Dictionary,current: Dictionary) -> bool:
	if expected.is_empty() or expected.size()!=current.size(): return false
	for file in expected:
		if not current.has(file): return false
		var before=expected[file]
		var after=current[file]
		if not before is Array or not after is Array or before.size()!=2 or after.size()!=2: return false
		if before==after: continue
		# Only .gd inputs already carry a content signature. Never treat
		# two missing signatures or two asset placeholders as a match.
		if not file.ends_with(".gd") or not before[1] is String or before[1].is_empty() or not after[1] is String or after[1].is_empty(): return false
		if before[1]!=after[1] and file not in PRESENTATION_ONLY: return false
	return true

static func path() -> String:
	return DIRECTORY+"world_"+RenderingServer.get_current_rendering_method()+".res"

static func required_steps() -> Array:
	# Prepared packages already contain static work. Repeating it would duplicate
	# geometry; cache completeness must follow the same flags as the loader.
	var state=load("res://scenes/neighborhood/huaiyin_v6_package.res").shell.get_state()
	var flags={}
	for i in state.get_node_property_count(0):
		flags[str(state.get_node_property_name(0,i))]=state.get_node_property_value(0,i)
	var keys=[]
	if not flags.get("metadata/prepared_runtime_layout",false): keys.append_array(LAYOUT_KEYS)
	if not flags.get("metadata/prepared_runtime_render",false): keys.append_array(RENDER_KEYS)
	return keys

static func inventory(folder: String="res://",result: Dictionary={}) -> Dictionary:
	var dir=DirAccess.open(folder)
	if not dir: return result
	for file in dir.get_files():
		var full=folder.path_join(file)
		if file.ends_with(".uid") or (folder=="res://" and file!="project.godot"): continue
		if folder=="res://scripts" and (file.begins_with("menu_") or file=="bloodlines_menu.gd"): continue
		if folder=="res://scripts/campaign" and file in ["phone_settings.gd","phone_settings_switch.gd"]: continue
		# These shaders belong exclusively to the menu scene. Their edits do
		# not change any prepared campaign geometry, materials or thermal proxy.
		if folder=="res://shaders" and file.begins_with("menu_"): continue
		# The exporter saves project.godot even when its contents are unchanged.
		# Hash this small configuration instead of treating that save as an edit.
		result[full]=[0,FileAccess.get_sha256(full)] if full=="res://project.godot" else [FileAccess.get_modified_time(full),FileAccess.get_sha256(full) if file.ends_with(".gd") else 0]
	for child in dir.get_directories():
		if child.begins_with(".") or folder.path_join(child)==DIRECTORY.trim_suffix("/"): continue
		if folder=="res://assets" and child=="menu_registry": continue
		if folder=="res://" and not child in INPUTS: continue
		inventory(folder.path_join(child),result)
	return result

static func available() -> bool:
	if disabled: return false
	if recording: return true
	if not checked:
		checked=true
		if ResourceLoader.exists(path()): data=load(path())
		if data and (data.version!=VERSION or data.renderer!=RenderingServer.get_current_rendering_method()): data=null
		# Export is gated by a fresh bake; local source edits invalidate the bake.
		if data and OS.has_feature("editor") and not inputs_match(data.inputs,current_inputs()): data=null
	return data!=null

static func node_at(root: Node,path: Array) -> Node:
	var node=root
	for index in path:
		if index>=node.get_child_count(): return null
		node=node.get_child(index)
	return node

static func snapshot(node: Node,path: Array=[],out: Dictionary={}) -> Dictionary:
	var fields={}
	if node is Node3D: fields["transform"]=node.transform; fields["visible"]=node.visible
	if node is GeometryInstance3D:
		for key in ["material_override","material_overlay","cast_shadow","layers","ignore_occlusion_culling","visibility_range_begin","visibility_range_end","visibility_range_begin_margin","visibility_range_end_margin","visibility_range_fade_mode","lod_bias"]: fields[key]=node.get(key)
	if node is MeshInstance3D:
		fields["mesh"]=node.mesh
		if node.mesh:
			for i in node.mesh.get_surface_count(): fields["surface_material_override/"+str(i)]=node.get_surface_override_material(i)
	if node is MultiMeshInstance3D: fields["multimesh"]=node.multimesh
	if node is Light3D: fields["light_energy"]=node.light_energy
	if node is CollisionObject3D: fields["collision_layer"]=node.collision_layer; fields["collision_mask"]=node.collision_mask
	if node is CollisionShape3D: fields["shape"]=node.shape; fields["disabled"]=node.disabled
	var metadata={}
	for key in node.get_meta_list(): metadata[key]=node.get_meta(key)
	out[node.get_instance_id()]={"node":node,"path":path,"fields":fields,"metadata":metadata}
	for i in node.get_child_count(): snapshot(node.get_child(i),path+[i],out)
	return out

static func own(node: Node,owner: Node):
	assert(node.get_script()==null,"Offline static cache cannot serialize gameplay scripts")
	# Every descendant is serialized below. Keeping its imported instance as
	# well duplicates inherited children in Godot 4.5, losing them from the
	# parent's child table and leaking their renderer instances at shutdown.
	node.scene_file_path=""
	for child in node.get_children(): child.owner=owner; own(child,owner)

static func run(map: Node3D,key: String,generate: Callable):
	if not available(): misses+=1; generate.call(); return
	if recording:
		var before=snapshot(map,[],{})
		generate.call()
		var after=snapshot(map,[],{})
		var surviving_paths={}
		for id in before:
			if after.has(id): surviving_paths[before[id].path]=true
		var entry={"patches":[],"removed":[],"added":[],"origin":map.global_transform}
		for id in before:
			var row=before[id]
			if not after.has(id):
				# Only remove the highest missing ancestor.
				var parent_path=row.path.slice(0,-1)
				if surviving_paths.has(parent_path): entry.removed.append(row.path)
				continue
			var changes={}; var meta={}
			for field in row.fields:
				if row.fields[field]!=after[id].fields[field]: changes[field]=after[id].fields[field]
			for field in after[id].metadata:
				if not row.metadata.has(field) or row.metadata[field]!=after[id].metadata[field]: meta[field]=after[id].metadata[field]
			if not changes.is_empty() or not meta.is_empty(): entry.patches.append({"path":row.path,"class":row.node.get_class(),"fields":changes,"metadata":meta})
		for id in after:
			var node: Node=after[id].node
			if before.has(id) or not before.has(node.get_parent().get_instance_id()): continue
			var scene=PackedScene.new(); own(node,node); assert(scene.pack(node)==OK)
			entry.added.append({"parent":before[node.get_parent().get_instance_id()].path,"scene":scene})
		data.steps[key]=entry
		return
	if not data.steps.has(key): misses+=1; generate.call(); return
	var entry=data.steps[key]
	if entry.origin!=map.global_transform: misses+=1; generate.call(); return
	# Resolve every address before changing the tree, so removals cannot shift
	# indices underneath later patches. Validate before making any mutation.
	var targets=[]; var removed=[]; var parents=[]
	for patch in entry.patches:
		var node=node_at(map,patch.path)
		if not node or node.get_class()!=patch["class"]: misses+=1; generate.call(); return
		targets.append(node)
	for address in entry.removed:
		var node=node_at(map,address)
		if not node: misses+=1; generate.call(); return
		removed.append(node)
	for addition in entry.added:
		var node=node_at(map,addition.parent)
		if not node: misses+=1; generate.call(); return
		parents.append(node)
	for i in targets.size():
		for field in entry.patches[i].fields:
			if field=="layers" and targets[i] is VisualInstance3D:
				preload("res://scripts/render_layers.gd").set_mask(targets[i],entry.patches[i].fields[field])
			else: targets[i].set(field,entry.patches[i].fields[field])
		for field in entry.patches[i].metadata: targets[i].set_meta(field,entry.patches[i].metadata[field])
	for node in removed: node.free()
	for i in parents.size(): parents[i].add_child(entry.added[i].scene.instantiate())
	hits+=1
