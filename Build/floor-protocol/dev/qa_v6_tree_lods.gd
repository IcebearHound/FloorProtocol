extends "./profile_v6_offscreen.gd"
func run():
	if DisplayServer.get_name()=="headless": quit(2); return
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED; RenderingServer.render_loop_enabled=false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	view=SubViewport.new(); view.size=Vector2i(1920,1080); view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view); copy_render_settings()
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game); await process_frame; await process_frame
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-v6-tree-lods.json"; await game.campaign_loading.begin(false)
	var desktop=RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]
	var canopies=[]; var meshes={}; var parity=true; var source_untouched=true
	for feature in c.map.get_node("Decoration").get_children():
		if not str(feature.name).begins_with("FEATURE-"): continue
		for node in feature.get_children():
			if not node is MeshInstance3D or not node.mesh is ArrayMesh: continue
			if node.mesh.surface_get_array_index_len(0)!=1244160: continue
			canopies.append(node)
			if not meshes.has(node.mesh):
				meshes[node.mesh]=node.mesh.get_instance_id()
				if desktop:
					var original=node.get_meta("lod_source_mesh",null)
					if original==null: parity=false; continue
					parity=parity and original.surface_get_arrays(0)==node.mesh.surface_get_arrays(0)
					parity=parity and original.get_aabb()==node.mesh.get_aabb() and original.surface_get_material(0)==node.mesh.surface_get_material(0)
					source_untouched=source_untouched and original.get("_surfaces")[0].get("lods",[]).is_empty()
	check(canopies.size()==43,"all 43 authored tree canopies remain present")
	check(meshes.size()==1,"all tree canopies still share one render mesh")
	if desktop:
		check(parity and source_untouched,"full-detail geometry, all vertex attributes, bounds and material match untouched package mesh")
		check(canopies.all(func(n):return n.lod_bias==8 and n.has_meta("lod_source_mesh")),"all canopies use the conservative LOD bias")
		check(canopies[0].mesh.get("_surfaces")[0].get("lods",[]).size()==6,"exactly three additional LOD index levels are available")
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
	c.model.data.stage="breach"; c.public=c.model.public_view(); c.update_stage(true)
	for frame in 20: await draw()
	check(mesh_ids==canopies.map(func(n):return n.mesh.get_instance_id()),"day/night transition preserves the same tree resources")
	check(not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and root.mode==Window.MODE_MINIMIZED,"runtime test never captures the native cursor")
	FileAccess.open(output.path_join("v6-tree-lods.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"walking":stats(walking),"distance_m":travelled,"frame_time_note":"Offscreen diagnostic including background scheduling; not foreground FPS."},"\t"))
	game.return_menu(); game.free(); view.queue_free(); await process_frame; quit(0 if failures.is_empty() else 1)
