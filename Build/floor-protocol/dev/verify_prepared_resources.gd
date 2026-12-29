extends SceneTree
const ThermalContract=preload("res://dev/thermal_preparation_contract.gd")
const MenuContract=preload("res://dev/menu_interactions_contract.gd")
func valid_ownership(scene: PackedScene,label: String,failures: Array) -> bool:
	var state=scene.get_state()
	for i in state.get_node_count():
		if state.get_node_instance(i)!=null and not str(state.get_node_type(i)).is_empty():
			failures.append("Expanded node still imports its scene: "+label+"/"+str(state.get_node_path(i)))
			return false
	return true
func _initialize(): call_deferred("run")
func valid_static_scene(scene: PackedScene,label: String,failures: Array):
	valid_ownership(scene,label,failures)
	var state=scene.get_state()
	for i in state.get_node_count():
		if str(state.get_node_type(i))!="MultiMeshInstance3D": continue
		for property in state.get_node_property_count(i):
			if str(state.get_node_property_name(i,property))=="multimesh":
				var mesh=state.get_node_property_value(i,property)
				if mesh and mesh.instance_count>0 and mesh.buffer.is_empty(): failures.append("Empty authored instance buffer: "+label)
# In GLES3, retain each group while deferred texture work is submitted
# and drawn. A flush after dropping the pages is too late. Waiting for
# two process boundaries spans a draw even when run() starts mid-frame.
func flush_uploads():
	if RenderingServer.render_loop_enabled and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility":
		await process_frame
		await process_frame
func run():
	var failures=[]
	var menu_error=MenuContract.inspect_disk(root)
	if not menu_error.is_empty(): failures.append(menu_error)
	var cache=preload("res://scripts/campaign/offline_preparation.gd")
	var inputs=cache.inventory("res://",{})
	var required=cache.required_steps()
	var package=load("res://scenes/neighborhood/huaiyin_v6_package.res")
	await flush_uploads()
	valid_static_scene(package.shell,"neighborhood shell",failures)
	for i in package.pieces.size(): valid_static_scene(package.pieces[i],"neighborhood piece "+str(i),failures)
	valid_ownership(load("res://scenes/neighborhood/courtyard_garden.scn"),"garden",failures)
	for renderer in ["forward_plus","gl_compatibility"]:
		var startup_path=cache.DIRECTORY+"startup_"+renderer+".res"
		var manifest=JSON.parse_string(FileAccess.get_file_as_string(startup_path+".json")) if FileAccess.file_exists(startup_path+".json") else null
		if not ResourceLoader.exists(startup_path) or not manifest is Dictionary or int(manifest.get("version",0))!=preload("res://scripts/campaign/startup_scene_cache.gd").VERSION or manifest.get("fingerprint","")!=JSON.stringify(inputs,"",true).sha256_text():
			failures.append("Missing or stale startup scene "+renderer)
		else:
			var startup=load(startup_path)
			await flush_uploads()
			valid_static_scene(startup.shell,"startup shell "+renderer,failures)
			for i in startup.pieces.size(): valid_static_scene(startup.pieces[i],"startup piece "+str(i),failures)
			var reader=startup.page_reader()
			for number in startup.pages.size():
				var page_path=startup.pages[number]
				if not ResourceLoader.exists(page_path): failures.append("Missing startup page "+page_path); continue
				var page=reader.ordered(load(page_path),number)
				if not page: failures.append("Invalid piece order at "+page_path); break
				await flush_uploads()
				for i in page.pieces.size(): valid_static_scene(page.pieces[i],page_path+"/"+str(i),failures)
		var path=cache.DIRECTORY+"world_"+renderer+".res"
		if not ResourceLoader.exists(path): failures.append("Missing "+path); continue
		var data=load(path)
		if data.version!=cache.VERSION or data.renderer!=renderer or data.inputs!=inputs or data.steps.keys()!=required:
			failures.append("Stale or incomplete "+renderer)
		for key in data.steps:
			for addition in data.steps[key].added:
				if not valid_ownership(addition.scene,key,failures): continue
				var branch=addition.scene.instantiate()
				for node in branch.find_children("*","MultiMeshInstance3D",true,false):
					if node.multimesh.instance_count>0 and node.multimesh.buffer.is_empty(): failures.append("Empty instance buffer: "+key)
				branch.free()
		var thermal_path=cache.DIRECTORY+"thermal_"+renderer+".res"
		if not ResourceLoader.exists(thermal_path): failures.append("Missing "+thermal_path); continue
		var thermal=load(thermal_path)
		var thermal_error=ThermalContract.inspect(thermal,renderer,inputs)
		if not thermal_error.is_empty(): failures.append("Thermal "+renderer+": "+thermal_error); continue
		for scene_path in ThermalContract.maps():
			var entry=thermal.maps[scene_path]; var count=0
			if entry.chunks.is_empty() or not entry.materials.has(34.0): failures.append("Incomplete thermal scene "+scene_path)
			for item in entry.chunks:
				if not valid_ownership(item.scene,"thermal "+scene_path,failures): continue
				var branch=item.scene.instantiate()
				if branch.get_child_count()!=item.rows.size(): failures.append("Thermal binding count differs "+scene_path)
				for node in branch.get_children():
					if node.get_script()!=null: failures.append("Gameplay script in thermal cache")
					if node is GeometryInstance3D and not node.material_override is ShaderMaterial: failures.append("Missing thermal material")
					# The two GPU binding passes verify nonempty live buffers.
					# There must be no second buffer in the template itself.
					if node is MultiMeshInstance3D and node.multimesh!=null: failures.append("Duplicated thermal instance buffer")
					if node is MeshInstance3D and (node.mesh!=null or node.skin!=null): failures.append("Duplicated thermal mesh or skin")
				count+=item.rows.size(); branch.free()
			if count!=entry.count or count==0: failures.append("Incomplete thermal geometry "+scene_path)
		await flush_uploads()
	var portrait=preload("res://scripts/campaign/person_portrait.gd")
	if not ResourceLoader.exists(portrait.PORTRAITS) or load(portrait.PORTRAITS).steps.size()!=10: failures.append("Missing portraits")
	if not ResourceLoader.exists(preload("res://scripts/campaign/phone_device.gd").HANDSET): failures.append("Missing handset")
	for failure in failures: push_error(failure)
	print("PREPARED_RESOURCES_VERIFIED failures=",failures.size())
	# Drop run()'s local resources before the rendering device shuts down.
	call_deferred("finish",0 if failures.is_empty() else 1)
func finish(code: int):
	for frame in 10: await process_frame
	quit(code)
