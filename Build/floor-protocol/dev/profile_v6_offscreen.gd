extends SceneTree
var game
var c
var view: SubViewport
var output=""
var rows=[]
var checks=[]
var failures=[]
var viewport_settings={}
var forced_draws=0
var render_loop_failures=0
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func draw():
	await process_frame
	# The automatic render loop is disabled; only this explicit call draws.
	if RenderingServer.render_loop_enabled: render_loop_failures+=1
	RenderingServer.force_draw(false)
	forced_draws+=1
func copy_render_settings():
	var names=["msaa_2d","msaa_3d","screen_space_aa","use_taa","use_debanding","use_occlusion_culling","mesh_lod_threshold","scaling_3d_mode","scaling_3d_scale","fsr_sharpness","texture_mipmap_bias","positional_shadow_atlas_size","positional_shadow_atlas_16_bits","positional_shadow_atlas_quad_0","positional_shadow_atlas_quad_1","positional_shadow_atlas_quad_2","positional_shadow_atlas_quad_3","use_hdr_2d"]
	var available={}
	for property in view.get_property_list(): available[property.name]=true
	for name in names:
		if not available.has(name):
			check(false,"required viewport property exists: "+name); continue
		view.set(name,root.get(name))
		viewport_settings[name]={"root":root.get(name),"offscreen":view.get(name)}
		check(view.get(name)==root.get(name),"viewport matches game window: "+name)
func stats(values: Array) -> Dictionary:
	values.sort()
	return {"median_ms":values[values.size()/2],"p95_ms":values[int(values.size()*.95)],"p99_ms":values[int(values.size()*.99)],"frames":values.size()}
func sample(label: String):
	for frame in 45: await draw()
	var times=[]; var cpu=[]; var gpu=[]; var started=Time.get_ticks_usec()
	for frame in 180:
		await draw()
		var now=Time.get_ticks_usec(); times.append((now-started)/1000.0); started=now
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid()))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
	var row={"case":label,"frame":stats(times),"render_cpu":stats(cpu),"render_gpu":stats(gpu),"visible_draw_calls":view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"visible_primitives":view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
	rows.append(row); print("OFFSCREEN_CASE ",JSON.stringify(row))
	check(row.render_cpu.median_ms>0 and row.render_gpu.median_ms>0,"nonzero viewport timing: "+label)
func run():
	if DisplayServer.get_name()=="headless": quit(2); return
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR"); DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.mode=Window.MODE_MINIMIZED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.render_loop_enabled=false
	view=SubViewport.new(); view.size=Vector2i(1920,1080); view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	game=load("res://scenes/main.tscn").instantiate(); view.add_child(game)
	await process_frame; await process_frame
	copy_render_settings()
	check(view.use_occlusion_culling==ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling",false),"occlusion culling matches project setting")
	# Only this external QA controller bypasses movement focus. It never arms capture.
	game.pointer=load(get_script().resource_path.get_base_dir()+"/pointer_benchmark_input.gd").new(); game.pointer.setup(game)
	game.set_neighborhood_shadows(0); c=game.campaign; c.model.save_path="user://qa-v6-offscreen.json"
	await game.campaign_loading.begin(false)
	var p=game.local_player; p.position=c.ORIGIN+Vector3(-40,.17,56); p.velocity=Vector3.ZERO; p.yaw=-PI/2; p.pitch=0
	p.set_process_unhandled_input(false)
	for frame in 120: await draw()
	var walk=[]; var started=Time.get_ticks_usec(); var before=started; var from=p.position
	Input.action_press("forward")
	while Time.get_ticks_usec()-started<12000000:
		await draw()
		var now=Time.get_ticks_usec(); walk.append((now-before)/1000.0); before=now
	Input.action_release("forward")
	var walking={"frame":stats(walk),"distance_m":p.position.distance_to(from),"end":str(p.position-c.ORIGIN),"gpu_timing_enabled":false}
	check(p.position.distance_to(from)>30 and absf(p.position.z-from.z)<.25,"actual first-person controller walks the 30-metre route")
	view.get_texture().get_image().save_webp(output.path_join("walk-1080p.webp"))
	# Stable view for reversible ablations; timing instrumentation is enabled only here.
	p.set_physics_process(false); p.position=c.ORIGIN+Vector3(0,.18,48)
	p.camera.global_position=c.ORIGIN+Vector3(0,1.82,48); p.camera.look_at(c.ORIGIN+Vector3(0,1.8,-20))
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
	await sample("full-quality")
	var sun=c.map.get_node("Sun"); var sun_shadow=sun.shadow_enabled
	sun.shadow_enabled=false; await sample("diagnostic-without-sun-shadows"); sun.shadow_enabled=sun_shadow
	var local_lights=[]
	for light in game.find_children("*","Light3D",true,false):
		if not light is DirectionalLight3D: local_lights.append([light,light.shadow_enabled]); light.shadow_enabled=false
	await sample("diagnostic-without-local-shadows")
	for row in local_lights: row[0].shadow_enabled=row[1]
	var multi=[]
	for mesh in c.map.find_children("*","MultiMeshInstance3D",true,false):
		multi.append([mesh,mesh.cast_shadow]); mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await sample("diagnostic-without-multimesh-shadows")
	for row in multi: row[0].cast_shadow=row[1]
	var effects=[c.environment.ssao_enabled,c.environment.glow_enabled,c.environment.ssil_enabled]
	c.environment.ssao_enabled=false; c.environment.glow_enabled=false; c.environment.ssil_enabled=false
	await sample("diagnostic-without-screen-effects")
	c.environment.ssao_enabled=effects[0]; c.environment.glow_enabled=effects[1]; c.environment.ssil_enabled=effects[2]
	await sample("full-quality-repeat")
	view.get_texture().get_image().save_webp(output.path_join("street-1080p.webp"))
	check(root.mode==Window.MODE_MINIMIZED and not game.pointer.engaged and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"native window stays minimized and never captures the desktop cursor")
	check(game.neighborhood_shadows==0 and sun.shadow_enabled==sun_shadow,"full graphics settings restored after diagnostic ablations")
	check(render_loop_failures==0,"automatic rendering stays disabled; only explicit offscreen draws run")
	var result={"method":"Real gameplay in a 1920x1080 offscreen SubViewport; minimized native window, explicit force_draw without swap. Wall frame time is diagnostic, not foreground presentation FPS. GPU timing is enabled only for fixed-view ablations.","renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"vendor":RenderingServer.get_video_adapter_vendor(),"viewport":[view.size.x,view.size.y],"msaa":view.msaa_3d,"walking":walking,"cases":rows,"checks":checks,"failures":failures}
	result["viewport_settings"]=viewport_settings
	result["forced_draws"]=forced_draws
	result["render_loop_failures"]=render_loop_failures
	FileAccess.open(output.path_join("v6-offscreen-profile.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	game.return_menu(); game.free(); view.queue_free(); await process_frame; quit(0 if failures.is_empty() else 1)
