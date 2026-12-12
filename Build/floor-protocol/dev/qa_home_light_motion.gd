extends "./qa_home_lighting.gd"
func rendering_checks(lighting):
	check(rendering.five_day_loaded_before_warmup,"five-day story assets are present during prewarming, matching the real preview entry")
	var home=c.map.get_node("Buildings/HouseA"); var visual=c.map.get_node("Buildings/A02")
	var lights=home.get_node("HomeLighting").find_children("*","Light3D",true,false)
	var max_overlap=0; var overlap_rows=[]; var meshes=visual.find_children("*","MeshInstance3D",true,false).filter(func(mesh):return bool(mesh.layers & lighting.LAYER))
	for mesh in meshes:
		if not mesh.mesh or not mesh.is_visible_in_tree(): continue
		var box: AABB=mesh.global_transform*mesh.get_aabb(); var overlap=0
		for light in lights:
			if not light.visible or not light.light_cull_mask & mesh.layers: continue
			var radius=light.omni_range if light is OmniLight3D else light.spot_range
			if light.global_position.distance_to(light.global_position.clamp(box.position,box.end))<radius: overlap+=1
		max_overlap=maxi(max_overlap,overlap)
		if overlap>8: overlap_rows.append({"mesh":str(mesh.name),"lights":overlap})
	rendering.max_light_overlap=max_overlap; rendering.overloaded_meshes=overlap_rows
	rendering.max_lights_per_object=ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object",8)
	check(max_overlap<=rendering.max_lights_per_object,"all active indoor lamps fit the configured Compatibility light capacity")
	check(meshes.all(func(mesh):return mesh.visibility_range_begin==0 and mesh.visibility_range_end==0 and mesh.ignore_occlusion_culling),"all original indoor meshes retain visibility at moving-camera positions")
	var lods=0
	for mesh in meshes:
		if mesh.mesh is ArrayMesh:
			for surface in mesh.mesh.get("_surfaces"):
				if not surface.get("lods",{}).is_empty(): lods+=1
	check(lods==0,"indoor meshes retain full topology without imported distance LODs")
	check(lights.all(func(light):return not light.distance_fade_enabled),"home lighting never changes intensity with camera distance")
	var window_states=[]
	for light in lighting.windows: window_states.append([light,light.visible]); light.visible=true
	var day_overlap=0
	for mesh in meshes:
		if not mesh.mesh or not mesh.is_visible_in_tree(): continue
		var box: AABB=mesh.global_transform*mesh.get_aabb(); var count=0
		for light in lights:
			if not light.visible or not light.light_cull_mask & mesh.layers: continue
			var radius=light.omni_range if light is OmniLight3D else light.spot_range
			if light.global_position.distance_to(light.global_position.clamp(box.position,box.end))<radius: count+=1
		day_overlap=maxi(day_overlap,count)
	for state in window_states: state[0].visible=state[1]
	rendering.day_max_light_overlap=day_overlap
	check(day_overlap<=rendering.max_lights_per_object,"daylight plus every switched bulb fit the renderer's per-object capacity")
	var previous=[]; var shadow_changes=0; var max_pixels=0; var differences=[]; var frame_ms=[]
	var routes=[
		["living",Vector3(-.25,2.15,4.6),Vector3(4,2.15,2.5),Vector3(4,1.45,1.3)],
		["kitchen",Vector3(2,2.15,-5.3),Vector3(4,2.15,-1.5),Vector3(.5,1.4,-3)],
		["bedroom",Vector3(-4.2,5.38,3.2),Vector3(-4.2,5.38,-2),Vector3(-7.2,4.9,2.2)]
	]
	for route in routes:
		for step in 12:
			var eye=home.to_global(route[1].lerp(route[2],step/11.0))
			p.position=eye-Vector3.UP*1.5; p.target_pos=p.position
			p.camera.global_position=eye; p.camera.look_at(home.to_global(route[3])); lighting.tick()
			var shadowed=[]
			for light in lights:
				if light.shadow_enabled: shadowed.append(light.get_instance_id())
			shadowed.sort()
			if not previous.is_empty() and previous!=shadowed: shadow_changes+=1
			previous=shadowed
			view.use_occlusion_culling=true; await process_frame
			var start=Time.get_ticks_usec(); RenderingServer.force_draw(false); frame_ms.append((Time.get_ticks_usec()-start)/1000.0)
			var actual=view.get_texture().get_image()
			view.use_occlusion_culling=false; await process_frame; RenderingServer.force_draw(false)
			var reference=view.get_texture().get_image(); var different=0
			for y in range(180,820,8):
				for x in range(120,1320,8):
					var delta=actual.get_pixel(x,y)-reference.get_pixel(x,y)
					if maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))>.25: different+=1
			max_pixels=maxi(max_pixels,different)
			if different>100: differences.append({"route":route[0],"step":step,"pixels":different})
			if step in [0,6,11]: actual.save_webp(output.path_join("motion-"+route[0]+"-"+str(step)+".webp"))
		print("HOME_LIGHT_MOTION route=",route[0])
	view.use_occlusion_culling=true
	frame_ms.sort(); rendering.draw_p95_ms=frame_ms[int(frame_ms.size()*.95)]
	rendering.shadow_changes=shadow_changes; rendering.occlusion_max_pixels=max_pixels; rendering.occlusion_differences=differences
	check(shadow_changes==0,"shadow allocation stays fixed across all 36 moving-camera views")
	check(differences.is_empty(),"all moving-camera views match the no-occlusion reference")
	check(rendering.first_switch_action_ms+rendering.first_switch_draw_ms<250,"first real E toggle and its draw complete without a multi-second hitch")
	var retained=true
	p.set_physics_process(true)
	for i in 60:
		await physics_frame; lighting.tick()
		retained=retained and bool(p.camera.cull_mask & lighting.LAYER) and meshes.all(func(mesh):return bool(mesh.layers & p.camera.cull_mask))
	p.set_physics_process(false)
	check(retained,"sixty normal player physics frames retain indoor camera/model layers")
	rendering.normal_player_frames=60
	if DisplayServer.get_name()!="headless":
		var saved_flags=c.public.flags.home_lights.duplicate(true)
		var old_camera=view.get_camera_3d(); var disabled=view.disable_3d
		var saved_warmed=lighting.warmed_map_id; var saved_draws=lighting.warmup_draws
		lighting.warmed_map_id=0
		var loading={"generation":1}
		process_frame.connect(func():loading.generation=2; view.disable_3d=disabled,CONNECT_ONE_SHOT)
		var completed=await lighting.warmup(loading,1)
		check(not completed and not lighting.warming and view.get_camera_3d()==old_camera and view.disable_3d==disabled,"canceled light warmup restores the actual camera and viewport")
		check(c.public.flags.home_lights==saved_flags and lighting.fixtures.values().all(func(row):return row.on==lighting.switched(c.public,row.circuit)),"prewarming never writes switches or leaves temporary illumination behind")
		lighting.warmed_map_id=saved_warmed; lighting.warmup_draws=saved_draws
	print("HOME_LIGHT_RENDER_METRICS ",JSON.stringify(rendering))
