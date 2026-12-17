extends "./profile_v6_offscreen.gd"
func validate(node: MeshInstance3D):
	var mesh=node.mesh
	var packed=load("res://huaiyin_v6/map/prefabs/tree.tscn").instantiate()
	var original=node.get_meta("lod_source_mesh")
	var source: ArrayMesh
	var wood=PackedVector3Array()
	for branch in packed.get_children():
		if not branch is MeshInstance3D: continue
		if branch.mesh.surface_get_array_len(0)==220050: source=branch.mesh
		else: wood.append_array(branch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	check(original.surface_get_arrays(0)==source.surface_get_arrays(0) and original.get_aabb()==source.get_aabb() and original.get("_surfaces")[0].get("lods",[]).is_empty(),"packaged original remains intact, including normals, colours and uv")
	var points=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var current=mesh.surface_get_arrays(0)
	var vertices=current[Mesh.ARRAY_VERTEX]
	var joints=mesh.get_meta("sockets")
	var starts=mesh.get_meta("shoots")
	var fixed=true
	var covered=true
	for i in joints.size():
		var group=points.slice(i*1630,(i+1)*1630)
		var bounds=AABB(group[0],Vector3.ZERO)
		for v in group: bounds=bounds.expand(v)
		covered=covered and bounds.get_center().distance_to(joints[i])<.0001
		var k=starts[i]
		var stem=(vertices[k]+vertices[k+2]+vertices[k+4])/3.
		var connected=false
		for point in wood:
			if stem.distance_to(point)<.0005:
				connected=true; break
		fixed=fixed and connected and current[Mesh.ARRAY_COLOR][k].b==0.
	packed.free()
	check(joints.size()==135 and covered and fixed,"all 135 source clusters sprout from actual fixed branch sockets")
	check(mesh.get_meta("leaf_count")>=5000 and mesh.get_meta("rachis_count")>=500,"actual individual folded leaflets and supporting rachises")
	check(mesh.get_aabb().position.y>2.35 and source.get_aabb().grow(1.2).encloses(mesh.get_aabb()),"expanded foliage leaves walking clearance below the crown")
	var counts=[mesh.surface_get_array_index_len(0)]
	var lods=mesh.get("_surfaces")[0].lods
	var previous=0.
	var decreasing=true
	for level in range(0,lods.size(),2):
		var next=lods[level+1].size()/(2 if vertices.size()<=65535 else 4)
		decreasing=decreasing and lods[level]>previous and next%3==0 and next<counts.back()
		previous=lods[level]
		counts.append(next)
	check(counts.size()==4 and decreasing and counts[0]<155520 and counts.back()<27000,"three decreasing per-lens tiers, near tree below one eighth the original faces")
	print("ROAD_CROWN ",counts," bounds=",mesh.get_aabb()," leaves=",mesh.get_meta("leaf_count"))

func force_loading():
	RenderingServer.force_draw(false)

func photograph(at: Vector3,toward: Vector3,label: String):
	var cam=game.local_player.camera
	cam.global_position=c.ORIGIN+at
	cam.look_at(c.ORIGIN+toward)
	for j in 7: await draw()
	var source=view.get_texture().get_image()
	source.save_webp(output.path_join(label+".webp"),false,.93)
	print("ALLEY ",label," ",view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))

func run():
	if DisplayServer.get_name()=="headless": quit(2); return
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	view=SubViewport.new(); view.size=Vector2i(1920,1080); view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view); copy_render_settings()
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game); await process_frame; await process_frame
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-v6-tree-lods.json"
	process_frame.connect(force_loading)
	await game.campaign_loading.begin(false)
	process_frame.disconnect(force_loading)
	var desktop=RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]
	var canopies=[]; var meshes={}; var limbs=0
	for feature in c.map.get_node("Decoration").get_children():
		if not str(feature.name).begins_with("FEATURE-"): continue
		for node in feature.get_children():
			if not node is MeshInstance3D or not node.mesh is ArrayMesh: continue
			if node.material_override is ShaderMaterial and node.material_override.shader==preload("res://shaders/avenue_bark.gdshader"): limbs+=1
			if node.get_meta("lod_source_mesh",node.mesh).surface_get_array_index_len(0)!=1244160: continue
			canopies.append(node)
			meshes[node.mesh]=node.mesh.get_instance_id()
	check(canopies.size()==43,"all 43 authored tree canopies remain present")
	check(meshes.size()==1,"all tree canopies still share one render mesh")
	if desktop:
		check(limbs==172,"only the four existing limbs per tree use the fitted bark")
		check(canopies.all(func(n):return n.lod_bias==1.0 and n.has_meta("lod_source_mesh") and n.material_override is ShaderMaterial and n.material_override.shader==preload("res://shaders/street_sophora.gdshader")),"all canopies use the same opaque wind material and native per-lens selection")
		if not canopies.is_empty() and canopies[0].has_meta("lod_source_mesh"): validate(canopies[0])
		check(game.campaign_loading.resources.has("res://assets/huaiyin-v6-tree-canopy-lod.res"),"LOD resource is loaded through the cancellable threaded loader")
	else:
		check(canopies.all(func(n):return not n.has_meta("lod_source_mesh") and n.mesh.get("_surfaces")[0].get("lods",[]).is_empty()),"Other renderers retain every original tree mesh")
		check(not game.campaign_loading.resources.has("res://assets/huaiyin-v6-tree-canopy-lod.res"),"Other renderers do not read the unused LOD resource")
	var mesh_ids=canopies.map(func(n):return n.mesh.get_instance_id())
	load("res://scripts/campaign/huaiyin_render_budget.gd").apply_tree_lods(c.map)
	check(mesh_ids==canopies.map(func(n):return n.mesh.get_instance_id()),"reapplying render setup does not duplicate tree resources")
	var p=game.local_player; p.position=c.ORIGIN+Vector3(-40,.17,56); p.velocity=Vector3.ZERO; p.yaw=-PI/2; p.pitch=0
	p.set_process_unhandled_input(false)
	for frame in 60: await draw()
	var from=p.position; var started=Time.get_ticks_usec(); var previous=started; var walking=[]
	Input.action_press("forward")
	while Time.get_ticks_usec()-started<12000000:
		await draw(); var now=Time.get_ticks_usec(); walking.append((now-previous)/1000.0); previous=now
	Input.action_release("forward")
	var travelled=p.position.distance_to(from)
	check(travelled>30 and travelled<40 and absf(p.position.z-from.z)<.25,"actual controller walks the street route past the trees")
	view.get_texture().get_image().save_webp(output.path_join("walk.webp"))
	p.set_physics_process(false)
	game.set_process(false); game.set_physics_process(false); c.set_process(false)
	c.ui.hide(); game.hud.hide(); p.avatar.hide()
	# The pump and the trees have moved since v6. Frame the actual tree
	# on the west approach, not the water tower now at its old coordinates.
	var tree: Node3D=canopies[0]
	var reference=c.ORIGIN+Vector3(-123.,2.,-59.)
	for node in canopies:
		if node.global_position.distance_squared_to(reference)<tree.global_position.distance_squared_to(reference): tree=node
	var at=tree.global_position-c.ORIGIN
	print("TREE_LOCATION ",tree.get_parent().name," ",at)
	await photograph(at+Vector3(-7,1.82,4),at+Vector3(0,3.55,0),"street")
	await photograph(at+Vector3(-3.,3.8,1.5),at+Vector3(0,4.26,0),"close")
	await photograph(at+Vector3(-1.3,1.44,.7),at+Vector3(.22,1.14,.13),"bark")
	await photograph(at+Vector3(25.,2.,7.),at+Vector3(0,3.8,0),"lane")
	var ids=canopies.map(func(n):return n.material_override.get_instance_id() if n.material_override else 0)
	c.State.FiveDay.enter(c.model,"D1-05")
	c.public=c.model.public_view(); c.update_stage()
	await photograph(Vector3(-131.3,1.72,-53.02),Vector3(-105.3,3.72,-53.02),"rain")
	c.State.FiveDay.enter(c.model,"D3-06")
	c.public=c.model.public_view(); c.update_stage()
	await photograph(Vector3(-131.3,1.72,-53.02),Vector3(-105.3,3.72,-53.02),"night")
	check(ids==canopies.map(func(n):return n.material_override.get_instance_id() if n.material_override else 0),"wind and surface bindings survive a night transition")
	for frame in 20: await draw()
	check(mesh_ids==canopies.map(func(n):return n.mesh.get_instance_id()),"day/night transition preserves the same tree resources")
	print("WINDOW ",[root.mode,root.unfocusable,game.pointer.engaged,Input.mouse_mode])
	check(not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and root.mode==Window.MODE_MINIMIZED,"runtime test never captures the native cursor")
	FileAccess.open(output.path_join("v6-tree-lods.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"walking":stats(walking),"distance_m":travelled,"frame_time_note":"Offscreen diagnostic including background scheduling; not foreground FPS."},"\t"))
	print("TREE_VIEW ",checks.size()," failures=",failures.size()," walk=",travelled)
	game.return_menu(); await game.campaign_loading.drain_requests()
	await draw(); view.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
