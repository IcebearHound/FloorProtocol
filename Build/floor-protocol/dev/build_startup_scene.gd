extends SceneTree
## Targeted derived data bake, using the same isolated startup as the profiler.
class TestGame extends "res://scripts/game.gd":
	func _load_settings(_path: String=""): super._load_settings("user://qa-startup-bake.cfg")
	func save_settings(_path: String=""): super.save_settings("user://qa-startup-bake.cfg")
class TestState extends "res://scripts/campaign/campaign_state.gd":
	func save_game(_path: String="") -> bool: return super.save_game("user://qa-startup-bake.json")
	func load_game(_path: String="") -> bool: return super.load_game("user://qa-startup-bake.json")
var package
var sizes={}
var foldable={}
var folded_roots=0
var bake_game
var capture_valid=false
var frozen_resources={}
var pending_static_capture: PackedScene
var invalid_storage=false
func freeze_resources(value,context: String=""):
	# Typed empty Resource slots report TYPE_OBJECT as well. They are valid
	# storage and must not be confused with a dangling non-null Object.
	if value==null: return
	if typeof(value)==TYPE_OBJECT and (not is_instance_valid(value) or value is Node):
		invalid_storage=true; push_error("Startup storage must not retain live/freed nodes: "+context); return
	if value is Resource:
		if frozen_resources.has(value): return
		frozen_resources[value]=true
		value.resource_local_to_scene=false
		if value is Script or value is Texture2D or value is Font or value is AudioStream or value is VideoStream: return
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE: freeze_resources(value.get(property.name),context+"/"+str(property.name))
	elif value is Array:
		for i in value.size(): freeze_resources(value[i],context+"/"+str(i))
	elif value is Dictionary:
		for key in value: freeze_resources(value[key],context+"/"+str(key))
func _initialize():
	print("STARTUP_BAKE_ENTRY initialized")
	call_deferred("run")
func scan(node: Node) -> int:
	var count=1
	var simple=node.get_script()==null and node.get_class() in ["Node","Node3D","MeshInstance3D","MultiMeshInstance3D","StaticBody3D","CollisionShape3D","Marker3D"]
	for property in node.get_property_list():
		if not int(property.usage)&PROPERTY_USAGE_STORAGE: continue
		var value=node.get(property.name)
		# This map has already localized authored resources. Preserve those exact
		# shared instances when partitioning it again, instead of cloning a local
		# material separately in each chunk or keeping a 27,000-node branch whole.
		freeze_resources(value,str(node.name)+":"+str(property.name))
	for child in node.get_children():
		count+=scan(child)
		simple=simple and foldable[child]
	sizes[node]=count; foldable[node]=simple
	return count
func own(node: Node,owner: Node):
	node.scene_file_path=""
	for child in node.get_children(): child.owner=owner; own(child,owner)
func pack(node: Node) -> PackedScene:
	var packed=PackedScene.new()
	own(node,node)
	var status=packed.pack(node)
	if status!=OK:
		push_error("Could not capture "+str(node.name)+": "+error_string(status))
		invalid_storage=true
	return packed
func freeze_tree(node: Node):
	for property in node.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_STORAGE: freeze_resources(node.get(property.name),str(node.name)+":"+str(property.name))
	for child in node.get_children(): freeze_tree(child)
func free_partition_sources():
	var cleanup=sizes.keys(); sizes.clear(); foldable.clear()
	for node in cleanup:
		if is_instance_valid(node) and not node.get_parent(): node.free()
func split(node: Node,parent: NodePath,frame: Transform3D=Transform3D.IDENTITY):
	# No tree, camera or player pose is needed to partition a static copy.
	if node is Node3D: frame=node.transform if node.top_level else frame*node.transform
	var center=frame.origin
	if node is MeshInstance3D and node.mesh: center=frame*node.get_aabb().get_center()
	package.piece_centers.append(center)
	var children=[]
	var limit=preload("res://scripts/campaign/incremental_scene.gd").NATIVE_LIMIT
	if sizes[node]>limit and node.get_script()==null:
		# A large parent used to be a one-node scene. Keep its leading
		# complete static subtrees in that same native instantiation, without
		# changing any path, sibling order, or splitting scripted branches.
		var left=limit-1
		for child in node.get_children():
			if children.is_empty() and foldable[child] and sizes[child]<=left:
				left-=sizes[child]
				folded_roots+=1
			else:
				children.append(child)
				node.remove_child(child)
	package.pieces.append(pack(node)); package.parents.append(parent)
	for child in children: split(child,NodePath(str(parent)+"/"+str(node.name)),frame)
func snapshot(node: Node,path: String,out: Dictionary):
	var fields={}
	for property in node.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_STORAGE and property.name not in ["owner","scene_file_path"]:
			fields[property.name]=node.get(property.name)
	var groups=node.get_groups()
	# Ask Godot which memberships are persistent. WorldEnvironment's private
	# world group and actors' _ready groups are recreated on tree entry.
	if not groups.is_empty():
		var grouped=PackedScene.new()
		if grouped.pack(node)!=OK:
			invalid_storage=true
			push_error("Could not snapshot groups at "+path)
			return
		groups=Array(grouped.get_state().get_node_groups(0))
	groups.sort()
	out[path]=[node.get_class(),fields,groups]
	for child in node.get_children(): snapshot(child,path+"/"+str(child.name),out)
func capture(map: Node3D):
	print("STARTUP_BAKE capture_static")
	for node in map.find_children("*","",true,false):
		if node.get_script()==preload("res://scripts/cabinet_rig.gd"): node.bake_animation()
	# Bake only immutable receiver geometry, never fixture state or callbacks.
	var lighting=preload("res://scripts/campaign/home_lighting.gd").new()
	var previous=bake_game.campaign.map
	bake_game.campaign.map=map; lighting.c=bake_game.campaign
	var materials={}; var meshes={}
	lighting.prepare_surfaces(map.get_node("Buildings/HouseA"),materials,meshes)
	lighting.prepare_surfaces(map.get_node("Buildings/A02"),materials,meshes,true)
	for rig in map.get_node("Cabinets").get_children():
		var key=str(rig.get_meta("cabinet_key",""))
		if key.begins_with("cabinet_housea_") or key in ["wardrobe","bath_storage"]:
			lighting.prepare_surfaces(rig,materials,meshes)
	# Install the fixed ceramics, signs, letterboxes and stair trim before
	# sharing and capturing shadow geometry. Live door rigs stay out.
	preload("res://scripts/campaign/residential_finish.gd").bake_apartment(map)
	var shared=preload("res://dev/startup_page_writer.gd").share_geometry(map)
	print("STARTUP_SHARED_GEOMETRY ",JSON.stringify(shared))
	var shadows=preload("res://scripts/campaign/static_shadow_batches.gd").record_inputs(map,true)
	print("STARTUP_SHADOW_INPUTS ",JSON.stringify(shadows))
	var centers={}; var home=map.get_node("Buildings/HouseA")
	for mesh in map.get_node("Buildings/A02").find_children("*","MeshInstance3D",true,false):
		if mesh.mesh and str(mesh.get_meta("source_node",mesh.name)).begins_with("Focus_"):
			lighting.bulb_center(mesh,home,centers,true)
	print("STARTUP_BULB_INPUTS ",centers.size())
	bake_game.campaign.map=previous
	for node in map.get_node("Buildings/A02").get_children():
		if node is MeshInstance3D and str(node.name).begins_with("TV_"):
			node.set_meta("startup_tv_surfaces",{"mesh":node.mesh,"surfaces":preload("res://scripts/campaign/five_day_tv.gd").screen_surfaces(node)})
	# Serialize the final, edited tree on both renderers. A default
	# Node.duplicate() can instantiate imported scenes again and restore
	# removed children (e.g. the two superseded meshes at the nurse's desk).
	# Keeping only the packed snapshot here also avoids two resident worlds.
	freeze_tree(map)
	if invalid_storage: bake_game.request_quit(); return
	pending_static_capture=pack(map)
	preload("res://scripts/campaign/vent_geometry_cut.gd").record_startup=true
	print("STARTUP_BAKE deferred_static_data=true")
# Relative paths are resolved against each fresh instance. Keep the exact
# authored traversal order, including hinges without a campaign_target.
func index_bindings(copy: Node3D):
	var targets: Array[NodePath]=[]
	var solids: Array[NodePath]=[]
	for node in copy.find_children("*","Node3D",true,false):
		if node is Area3D or node.get_meta("hinge",false): targets.append(copy.get_path_to(node))
		if node.get_class()!=&"StaticBody3D" or node.get_script()!=null or node.collision_layer==0: continue
		if node.disable_mode!=CollisionObject3D.DISABLE_MODE_REMOVE: continue
		# Explicitly paused branches, animatable bodies, vehicles with a
		# script and monitoring areas must keep their authored lifecycle.
		var cursor=node
		while cursor!=copy and cursor.process_mode==Node.PROCESS_MODE_INHERIT: cursor=cursor.get_parent()
		if cursor==copy: solids.append(copy.get_path_to(node))
	copy.set_meta("startup_solids",solids)
	copy.set_meta("startup_targets",targets)
	copy.set_meta("startup_children",copy.get_child_count())
	var visual=copy.get_node("Buildings/A02")
	var bulbs: Array[NodePath]=[]
	var panels: Array[NodePath]=[]
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		var id=str(mesh.get_meta("source_node",mesh.name))
		if id.begins_with("Focus_"): bulbs.append(visual.get_path_to(mesh))
		if id.begins_with("Light_switch"): panels.append(visual.get_path_to(mesh))
	visual.set_meta("startup_bulbs",bulbs)
	visual.set_meta("startup_panels",panels)
	print("STARTUP_BINDINGS solids=",solids.size()," targets=",targets.size()," bulbs=",bulbs.size()," switches=",panels.size()," distance_pairs=",copy.get_meta("startup_city_paths",[]).size())

func partition_copy(copy: Node3D):
	for path in copy.get_meta("prepared_residents",[]):
		var resident=copy.get_node_or_null(path)
		if resident: resident.free()
	copy.remove_meta("prepared_residents")
	copy.process_mode=Node.PROCESS_MODE_INHERIT; copy.show()
	preload("res://scripts/campaign/huaiyin_render_budget.gd").bake_city(copy)
	var walkups=preload("res://scripts/campaign/city_detail_batches.gd").bake_walkups(copy)
	print("STARTUP_WALKUP_CELLS ",walkups)
	index_bindings(copy)
	package=preload("res://scripts/campaign/startup_scene_data.gd").new()
	package.source_nodes=scan(copy)
	if invalid_storage:
		copy.free(); bake_game.request_quit(); return
	var expected={}; snapshot(copy,".",expected)
	var children=copy.get_children()
	for child in children: copy.remove_child(child)
	package.shell=pack(copy)
	for child in children: split(child,NodePath("."))
	# The packed pieces now own the resources; parity needs only the rebuilt
	# instance, not thousands of additional detached renderer instances.
	free_partition_sources()
	RenderingServer.force_sync()
	var rebuilt=package.shell.instantiate()
	# Record the native replay that is about to be checked against the
	# original. Slot 0 is the shell; piece i becomes parent slot i+1.
	var slots={rebuilt:0}
	var plan=PackedInt32Array()
	for i in package.pieces.size():
		var parent=rebuilt.get_node(package.parents[i])
		var piece=package.pieces[i].instantiate()
		parent.add_child(piece)
		plan.append(slots[parent])
		slots[piece]=i+1
	var actual={}; snapshot(rebuilt,".",actual)
	var differences=[]
	for path in expected:
		if expected[path]==actual.get(path): continue
		if not actual.has(path): differences.append({"path":path,"field":"missing"})
		else:
			if expected[path][2]!=actual[path][2]: differences.append({"path":path,"field":"groups"})
			for field in expected[path][1]:
				if expected[path][1][field]!=actual[path][1].get(field):
					differences.append({"path":path,"field":field,"expected":str(expected[path][1][field]).left(120),"actual":str(actual[path][1].get(field)).left(120)})
		if differences.size()>15: break
	rebuilt.free(); RenderingServer.force_sync()
	if expected!=actual:
		push_error("Startup partition parity: "+JSON.stringify(differences))
		bake_game.campaign_loading.cancel(); return
	package.parent_slots=plan
	capture_valid=true
	print("STARTUP_BAKE parity_nodes=",expected.size()," parent_slots=",plan.size()," folded_roots=",folded_roots)
	# Detached roots are retained by the tables until serialization is complete.
	free_partition_sources()
	print("STARTUP_BAKE static_nodes=",package.source_nodes," pieces=",package.pieces.size())
	frozen_resources.clear()
	preload("res://scripts/campaign/vent_geometry_cut.gd").record_startup=true
# Pack the same geometry that completed the source route. Keep anchors and
# poses, never the live lamp, signal, cabinet hinge or a map's sampler edits.
func bake_patterns(source: Dictionary) -> Dictionary:
	var builder=preload("res://scripts/campaign/residential_objects.gd").new()
	var result={"flats":{},"counters":{},"linen":{"mesh":builder.pattern_mesh(source.linen)}}
	for number in source.flats:
		var flat=source.flats[number].duplicate()
		for key in ["living","blinds","linen","fronts","kitchen","bath"]:
			flat[key]={"mesh":builder.pattern_mesh(flat[key])}
		result.flats[number]=flat
	for zone in source.counters:
		var counter=source.counters[zone].duplicate()
		counter.faces={"mesh":builder.pattern_mesh(counter.faces)}
		if counter.has("depot"):
			counter.depot=preload("res://scripts/campaign/parcel_depot.gd").bake_drawings(counter.depot)
		result.counters[zone]=counter
	return result

func run():
	if DisplayServer.get_name()=="headless": quit(2); return
	root.unfocusable=true; root.position=Vector2i(-12000,-12000); root.size=Vector2i(640,400)
	Engine.max_fps=60; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cache=preload("res://scripts/campaign/startup_scene_cache.gd")
	cache.recording=true
	# Recording bypasses the normal startup sidecar check. A previous
	# thermal bake may point at retired pages. Apply the direct-load
	# dependency guard before prefetching it, just as Thermal.available does.
	var sensors=preload("res://scripts/campaign/thermal_preparation.gd")
	cache.skip_thermal=ResourceLoader.exists(sensors.path()) and not sensors.pages_present()
	# Bind the manifest to the inputs that produced the scene, not whatever
	# happens to be on disk after several minutes of geometry preparation.
	var inventory=preload("res://scripts/campaign/offline_preparation.gd")
	var inputs=inventory.inventory("res://",{}); var origin=cache.origin_signature()
	var game=TestGame.new(); root.add_child(game)
	bake_game=game
	await process_frame; await process_frame
	# The new lightweight boot entry primes its own game. This isolated
	# explicitly constructed game must claim the loader just like the profiler.
	game.campaign_loading.prime(game)
	print("STARTUP_BAKE_ENTRY loader_primed phase=",game.phase," boot_ready=",game.boot_ready)
	game.campaign.model=TestState.new()
	game.campaign_loading.static_scene_prepared.connect(capture,CONNECT_ONE_SHOT)
	var complete=await game.campaign_loading.startup()
	if not complete or pending_static_capture==null or invalid_storage:
		push_error("Static startup bake failed"); game.request_quit(); return
	var motion=preload("res://scripts/actor_motion.gd")
	var libraries=motion.library_cache.duplicate()
	# Warm the four default roles without retaining every optional outfit's
	# animation library in the initial package.
	for definition in game.cast.employees().slice(0,4):
		var actor=preload("res://scripts/staff_avatar.gd").new()
		actor.process_mode=Node.PROCESS_MODE_DISABLED; actor.hide()
		game.campaign_loading.prepared_map.add_child(actor)
		actor.build(false,3,definition.key)
		libraries.merge(motion.library_cache,true)
		actor.queue_free(); await process_frame
	var original=game.campaign_loading.prepared_map
	game.campaign_loading.prepared_map=null
	original.free(); RenderingServer.force_sync()
	print("STARTUP_BAKE original_renderer_released=true")
	partition_copy(pending_static_capture.instantiate())
	pending_static_capture=null
	if invalid_storage or not package or not capture_valid:
		push_error("Deferred static partition parity failed"); game.request_quit(); return
	# The shared session binds the floor before spawning the first player.
	# Capture its locker cuts and two default staff poses here, never the
	# live floor nodes or the temporary input meshes built while cutting.
	var cut=preload("res://scripts/campaign/vent_geometry_cut.gd")
	package.geometry_inputs=cut.startup_geometry.values()
	var previous_cuts=cut.startup_cuts.size()
	var previous_roles=libraries.size()
	game.ensure_facility()
	cut.record_startup=false
	libraries.merge(motion.library_cache,true)
	print("STARTUP_FITTINGS cuts=",cut.startup_cuts.size()-previous_cuts," roles=",libraries.size()-previous_roles)
	package.motion_libraries=libraries
	package.cast_profiles=preload("res://scripts/cast.gd").profile_cache.duplicate()
	package.geometry_cuts=cut.startup_cuts.duplicate()
	package.fitting_patterns=bake_patterns(game.campaign_loading.fitting_patterns)
	# All three panel styles and the hardware were built on the source run.
	package.fitting_patterns.door_dies=preload("res://scripts/campaign/apartment_joinery.gd").dies.duplicate()
	# The source path has already made both bite states and the three
	# deterministic loops. Keep their exact meshes and PCM, not emitters.
	var meals=preload("res://scripts/campaign/counter_meals.gd")
	var ground=preload("res://scripts/campaign/duty_vehicle.gd")
	var air=preload("res://scripts/campaign/airlift_rig.gd")
	# Store the same immutable castings used by the hands and inventory.
	# No holder, label, battery state or active light belongs to the package.
	var gear=preload("res://scripts/campaign/issued_gear.gd")
	gear.create("badge").free()
	gear.create("terminal").free()
	var bank=preload("res://scripts/powerbank_model.gd")
	bank.create().free()
	var kit={"badge":gear.castings.badge,"terminal":gear.castings.terminal,"standby":gear.standby,
		"bank":bank.mesh,"beam":preload("res://scripts/campaign/beam_optics.gd").reflector()}
	package.entry_props={"kit":kit,"dishes":meals.dishes.duplicate(),"bites":meals.bites.duplicate(),
		"pizza":meals.Slice.Oven.portions.duplicate(),"motors":ground.motors.duplicate(),"rotor":air.engine()}
	var texture_snapshot=preload("res://dev/startup_texture_snapshot.gd").new()
	texture_snapshot.freeze(package)
	if texture_snapshot.failed: game.request_quit(); return
	print("STARTUP_BAKE static_noise=",JSON.stringify(texture_snapshot.snapshots))
	var source_unchanged=func():
		return not origin.is_empty() and origin==cache.origin_signature() and cache.static_fingerprint(inputs)==cache.static_fingerprint(inventory.inventory("res://",{}))
	var page_report=preload("res://dev/startup_page_writer.gd").new().write(package,cache.path(),source_unchanged)
	if page_report.is_empty(): game.request_quit(); return
	print("STARTUP_BAKE paged=",JSON.stringify(page_report))
	var manifest={"version":cache.VERSION,"fingerprint":JSON.stringify(inputs,"",true).sha256_text(),"inputs":inputs}
	manifest.static_origin=origin
	var thermal_data=game.campaign_loading.resources.get(sensors.path())
	manifest.thermal_modified=FileAccess.get_modified_time(sensors.path())
	manifest.thermal_valid=thermal_data!=null and thermal_data.inputs==inputs
	FileAccess.open(cache.manifest_path(),FileAccess.WRITE).store_string(JSON.stringify(manifest))
	print("STARTUP_BAKE complete renderer=",RenderingServer.get_current_rendering_method()," motions=",package.motion_libraries.size()," profiles=",package.cast_profiles.size())
	package=null
	game.request_quit()
