extends SceneTree
## Start at the shipping scene, not Game.new(). Requires an empty isolated
## profile; never delete or overwrite an existing campaign for this check.
const ENTRY_BUDGET_MS=180000
class MenuPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus() -> bool: return true
	func _desktop_capture_allowed() -> bool: return false

var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var game
var failures=[]
var measurements={}
var last_value=-1.
var backwards=[]
var started=0
var last_draw=0
var longest_draw=0
var previous_stage=""
var previous_pipelines={}
var capture_ms=0
var entry_draw_at=0
var entry_starts=0
var profile_entry="--profile-loading" in OS.get_cmdline_user_args()
var slow_draws=[]

func entry_stage() -> String:
	var loader=game.campaign_loading
	var detail="/"+loader.facility_slice if not loader.facility_slice.is_empty() else ""
	return "%s/%s/%d%s"%[game.phase,loader.caption.text,int(loader.progress.value),detail]

func pipelines() -> Dictionary:
	return {"mesh":int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)),
		"surface":int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)),
		"draw":int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)),
		"specialization":int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))}

# Follow actual draws, including the frame on which the curtain disappears.
# Coroutine resumes can skip that interval or include extra screenshot waits.
func entry_before_draw():
	entry_draw_at=Time.get_ticks_msec()
	entry_starts+=1

func observe_draw():
	var now=Time.get_ticks_msec()
	var stage=entry_stage()
	var counts=pipelines()
	var elapsed=now-last_draw
	# Observing a menu frame must not load the lighting graph itself.
	var lighting=game.campaign._home_lighting if is_instance_valid(game.campaign) else null
	var key="entry_light" if game.phase=="playing" else "room_lights"
	var light_peak=lighting!=null and lighting.warming and elapsed>measurements.get(key+"_peak_ms",-1)
	var slow=profile_entry and elapsed>=100 and (slow_draws.size()<8 or elapsed>slow_draws.back().elapsed_ms)
	if elapsed>longest_draw or light_peak or slow:
		var change={}
		for kind in counts: change[kind]=counts[kind]-previous_pipelines[kind]
		var sample={"from":previous_stage,"to":stage,"pipeline_delta":change,"capture_ms":capture_ms,"end_ms":now-started,"elapsed_ms":elapsed}
		# These are wall intervals, not GPU timestamps. Don't pair signals
		# if multiple submissions preceded this post-draw callback.
		if entry_starts==1:
			sample.before_draw_ms=entry_draw_at-last_draw
			sample.draw_ms=now-entry_draw_at
		if light_peak:
			sample.view_index=measurements.get(key+"_frames",0)+1
			sample.full_views_before=lighting.warmup_draws
			var target=game.campaign_loading.staging_view if key=="room_lights" else root
			if is_instance_valid(target):
				sample.visible_calls=target.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
				sample.shadow_calls=target.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			measurements[key+"_peak"]=sample
			measurements[key+"_peak_ms"]=elapsed
		if slow:
			slow_draws.append(sample)
			slow_draws.sort_custom(func(a,b): return a.elapsed_ms>b.elapsed_ms)
			if slow_draws.size()>8: slow_draws.pop_back()
		if elapsed>longest_draw:
			longest_draw=elapsed
			measurements.longest_frame=sample
			measurements.longest_frame_ms=elapsed
	previous_stage=stage; previous_pipelines=counts; capture_ms=0; entry_starts=0
	if lighting!=null and lighting.warming:
		measurements[key+"_ms"]=measurements.get(key+"_ms",0)+elapsed
		measurements[key+"_frames"]=measurements.get(key+"_frames",0)+1
	last_draw=now
	if game.phase=="playing" and not root.disable_3d and not measurements.has("first_visible_draws"):
		var calls=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if calls>0:
			measurements.first_visible_draws=calls
			measurements.first_visible_primitives=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)

func _initialize(): call_deferred("run")

func check(ok: bool,what: String) -> bool:
	if ok: print("PASS ",what)
	else:
		failures.append(what)
		push_error(what)
	return ok

func measure(value: float):
	if value<last_value: backwards.append([last_value,value])
	last_value=value

func motion(point: Vector2):
	var ev=InputEventMouseMotion.new()
	ev.position=point; ev.global_position=point
	root.push_input(ev,true)

func shot(label: String):
	await RenderingServer.frame_post_draw
	var before=Time.get_ticks_msec()
	root.get_texture().get_image().save_png(dir.path_join(label+".png"))
	capture_ms+=Time.get_ticks_msec()-before

func check_only_window(stage: String):
	var ids=Array(DisplayServer.get_window_list())
	ids.erase(DisplayServer.INVALID_WINDOW_ID)
	check(ids==[root.get_window_id()] and root.visible and root.mouse_passthrough_polygon.is_empty(),
		"one visible, unclipped game window at %s: %s"%[stage,ids])

func capture_preload(boot,label: String):
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_png(dir.path_join(label+".png"))
	if OS.get_name()=="Windows":
		check_only_window(label)
		# Offscreen route probes can override the native desktop resolution.
		var area=Vector2(root.size)
		var scale=minf(area.x/boot.card.CARD.x,area.y/boot.card.CARD.y)
		var bear=(area-boot.card.CARD*scale)*.5+Vector2(48,37)*scale
		check(image.get_size()==root.size and image.get_pixel(0,0).a<.01 and image.get_pixelv(Vector2i(bear)).r>.68,"no matte or room behind the card: "+label)

func check_desktop_card(card):
	check(root.always_on_top and root.size==card.DESKTOP_SIZE and card.is_visible_in_tree(),"only the small preload window stays on top")
	check(card.oversampling_with_scale==CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED,"glyphs account for the card scale inside the game canvas")
	for label in [card.caption,card.amount]:
		var pixels=root.get_final_transform()*label.get_global_transform_with_canvas()
		check(pixels.get_scale().is_equal_approx(Vector2.ONE) and pixels.origin.is_equal_approx(pixels.origin.round()),"native, pixel-aligned preload text: "+label.text)

func press(button: Button) -> bool:
	var at=button.get_global_transform_with_canvas()*(button.size*.5)
	motion(at)
	var received=[false]
	button.pressed.connect(func(): received[0]=true,CONNECT_ONE_SHOT)
	click(at)
	return received[0]

func click(at: Vector2):
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT; ev.position=at; ev.global_position=at; ev.pressed=down
		root.push_input(ev,true)

# Match Game._load_settings in both editor runs and an isolated ZIP.
func preferences_file() -> String:
	return "user://preferences-five-day-v6-preview.cfg" if OS.has_feature("five-day-original-v6-preview") else "user://preferences.cfg"

func run():
	var args=OS.get_cmdline_user_args()
	if dir.is_empty() or DisplayServer.get_name()=="headless" or "--development" not in args or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	if "--fsr-switch" in args:
		if RenderingServer.get_current_rendering_method()!="forward_plus" or FileAccess.file_exists(preferences_file()):
			quit(2); return
		var native=ConfigFile.new()
		native.set_value("graphics","fsr2_mode",0)
		if native.save(preferences_file())!=OK: quit(2); return
	var desktop="--desktop-preload" in args
	if not desktop: root.unfocusable=true
	var title=root.title
	var shortcut=root.fullscreen_shortcut_enabled
	var fixed_size=root.unresizable
	started=Time.get_ticks_msec()
	var boot=load("res://scenes/startup.tscn").instantiate()
	if desktop:
		check(root.size==boot.Card.DESKTOP_SIZE and root.borderless and root.transparent,"small borderless engine window from frame zero")
	root.add_child(boot); current_scene=boot
	boot.progress.value_changed.connect(measure)
	if "--close-during-read" in args:
		while not boot.game and ResourceLoader.load_threaded_get_status(boot.ROOM)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		if not check(not boot.game,"close before Main while room worker is active"): quit(1); return
		root.close_requested.emit()
		return
	await RenderingServer.frame_post_draw
	check(not boot.game and boot.card.is_visible_in_tree() and boot.card.progress==boot.progress and boot.progress.value==0.,"launcher card draws before the first read")
	check(boot.progress.size==boot.card.TRACK.size,"preload track keeps its height above the hint")
	if OS.get_name()=="Windows":
		check_only_window("first draw")
		check(boot.card.get_window()==root and root.borderless and root.unresizable and root.transparent and root.transparent_bg and not root.fullscreen_shortcut_enabled,"frameless card in the engine window")
	if desktop: check_desktop_card(boot.card)
	if "--capture-preload" in args:
		while boot.progress.value<28.: await process_frame
		await capture_preload(boot,"preload")
		check(boot.card.amount.text=="%d%%"%floori(boot.progress.value),"preload shows actual resource progress")
	if "--close-during-office" in args:
		while not boot.game: await process_frame
		var shell=boot.game
		if not check(not shell.boot_ready and not shell.campaign and not shell.campaign_loading.script_job,"close during the desk-only assembly"): quit(1); return
		shell.tree_exiting.connect(func():
			check(shell.quitting and not shell.campaign and not shell.campaign_loading.script_job,"office close exited before the service compiler"))
		root.close_requested.emit()
		root.close_requested.emit()
		return
	if desktop and "--capture-preload" in args:
		while root.disable_3d: await process_frame
		check_desktop_card(boot.card)
		await capture_preload(boot,"preload-room")
	game=await boot.completed
	measurements.menu_ms=Time.get_ticks_msec()-started
	check(not root.disable_3d and game.boot_ready and game.menu_stage.camera.current and current_scene==game,"menu owns the rendered scene")
	check(backwards.is_empty() and last_value==100.,"boot progress completes without a jump back")
	check(not boot.card.is_visible_in_tree() and not root.transparent and not root.transparent_bg and root.title==title and root.unresizable==fixed_size and root.fullscreen_shortcut_enabled==shortcut,"card removed and game window settings restored")
	if "--fsr-switch" in args:
		await profile_fsr_switch()
		print("FSR_SWITCH ",JSON.stringify({"times":measurements,"errors":failures}))
		game.request_quit()
		return
	if desktop:
		check(not root.always_on_top,"release the preload pin before showing the desk")
		check(not root.borderless and root.mode==Window.MODE_WINDOWED and root.size.x>boot.Card.DESKTOP_SIZE.x and not game.display_settings.defer_window,"normal game window restored")
		# Wait for the authored rail fade, then inspect the actual desktop
		# handoff without replacing the player's pointer policy.
		var tween=game.menu_stage.entry_tween
		if tween.is_running(): await tween.finished
		await shot("desk")
		var rail=game.hud.menu_controls.get_node("BloodlinesMenu")
		check_only_window("desk")
		check(rail.modulate.a>.99,"desk rail fade finished: %s"%rail.modulate.a)
		check(game.menu_stage.buttons.new.is_visible_in_tree(),"start action visible")
		print("DESKTOP_PRELOAD ",root.size," failures=",failures.size())
		game.request_quit()
		return
	last_value=-1.
	var loader=game.campaign_loading
	check(loader.script_job==null and loader.desk_media==null and not loader.preloading and not game.campaign,"only the interactive office at card handoff")
	check(not game.sound.samples.has("roomtone") and game.sound.music_streams.has("register"),"desk score ready without field audio")
	for path in ["res://assets/motion/100style.tres","res://scripts/dialogue/speech_curves.gd","res://scripts/campaign/city_detail_batches.gd"]:
		check(not ResourceLoader.has_cached(path),"no field graph under the card: "+path)
	var warm_room=ResourceLoader.get_cached_ref(loader.FLOOR)
	var desk_paper=game.sound.samples.get("desk_paper")
	var register=game.sound.music_streams.get("register")
	loader.progress.value_changed.connect(measure)
	game.pointer=MenuPointer.new(); game.pointer.game=game
	await RenderingServer.frame_post_draw
	await process_frame
	check(not game.campaign and not game.world,"first menu frame does not construct the chapter, street or lighting")
	var shared=loader.script_job
	check(shared!=null and loader.desk_media!=null,"the visible desk owns both service readers")
	if shared: measurements.shared_at_menu=shared.count()
	if "--close-during-preload" in args:
		check(not game.campaign and not root.disable_3d,"closing during shared preload")
		root.close_requested.emit()
		return
	check(not game.round_services_ready and not is_instance_valid(game.hud.monitor_panel),"first desk frame does not need round services or monitors")
	check(loader.preloading and not loader.foreground_claimed,"menu owns one background job")
	var ticket=loader.generation
	var button=game.menu_stage.buttons.get("new")
	if "--exercise-exits" in args:
		if not await try_exits(loader,ticket,button):
			game.request_quit(); return
	var at=Time.get_ticks_msec()
	last_draw=at
	previous_stage=entry_stage(); previous_pipelines=pipelines(); capture_ms=0
	RenderingServer.frame_pre_draw.connect(entry_before_draw)
	RenderingServer.frame_post_draw.connect(observe_draw)
	var entered=false
	if check(is_instance_valid(button) and button.is_visible_in_tree() and press(button),"real Start button accepted a click"):
		entered=await enter(loader,ticket,at)
		check(entered==true,"complete entry inspection")
		check(shared!=null and not shared.thread.is_started() and shared.fault.is_empty() and loader.resources.has_all([loader.FLOOR,loader.PLATFORM]),"shared job joined and both rooms retained")
		check(loader.desk_media==null and not loader.service_error and game.sound.samples.has("roomtone") and game.sound.music_streams.has("plaster"),"full sound bank installed before play")
		check(desk_paper!=null and register!=null and game.sound.samples.get("desk_paper")==desk_paper and game.sound.music_streams.get("register")==register,"field audio preserves desk clip identities")
		if warm_room: check(loader.resources.get(loader.FLOOR)==warm_room,"entry reuses the exact floor from preload")
	# Freeze duration and attribution at the same first playable draw. The
	# subsequent album captures and quality switches have their own timings.
	RenderingServer.frame_pre_draw.disconnect(entry_before_draw)
	RenderingServer.frame_post_draw.disconnect(observe_draw)
	loader.progress.value_changed.disconnect(measure)
	for sample in slow_draws: print("ENTRY_FRAME ",JSON.stringify(sample))
	if entered:
		await shot("apartment")
		if "--controls" in args: await control_checks(game.campaign)
		if "--camera" in args: await camera_checks(game.campaign)
		if "--profiles" in args: await graphics_checks(game.campaign)
		if "--well-grids" in args: check_well_grids(game.campaign)
	print("REGISTRY_ENTRY ",JSON.stringify({"times":measurements,"errors":failures,"regressions":backwards.slice(0,5)}))
	await close_after_entry()

# Opt in after all entry and camera timings: get_faces() itself builds the
# mesh's picking tree. Never warm it while the loading pass is being measured.
func check_well_grids(c):
	check(not c.five_day.root.has_node("ServiceMaintenanceWell"),"original courtyard paving remains intact")
	check(is_instance_valid(c.five_day.underground.repair.grip),"handwheel is installed directly at the metro gate")
	var station=c.five_day.false_platform
	var bodies=[station.gate]+station.containment.fences
	var library=load("res://scripts/asset_library.gd").new()
	var fitted={}
	for body in bodies:
		var grid=body.get_node_or_null("gate2")
		var boxes=body.find_children("*","CollisionShape3D",true,false)
		if not grid or not grid.has_node("AnimationPlayer") or not grid.has_node("gate"): continue
		if boxes.size()!=1 or not boxes[0].shape is BoxShape3D or boxes[0].disabled: continue
		var box=boxes[0]
		var bounds: AABB=library.bounds(grid)
		if bounds.get_center().distance_to(box.position)<.0001 and bounds.size.distance_to(box.shape.size)<.0001:
			fitted[grid]=true
	check(bodies.size()==34 and fitted.size()==34,"inner gate and 33 separate animated fence panels fit their collision boxes")
	check(station.crowd.size()==station.CROWD,"all platform passengers present at entry")

func close_after_entry():
	game.request_quit()

func try_exits(loader,ticket: int,button: Button) -> bool:
	var exit=loader.plate.cancel_button
	if not check(not exit.is_visible_in_tree(),"no escape button behind the desk"): return false
	for keyboard in [false,true]:
		if not check(press(button),"real Start opens sheet before cancelling"): return false
		# The desk moves the camera first; a real press does not show the
		# loading sheet until that transition has finished.
		for i in 180:
			if loader.foreground_claimed: break
			await process_frame
		await process_frame
		if not check(loader.foreground_claimed and loader.generation==ticket and exit.is_visible_in_tree() and exit.accessibility_name=="返回值班室","only the current caller owns the loading sheet"): return false
		if keyboard:
			for down in [true,false]:
				var esc=InputEventKey.new(); esc.keycode=KEY_ESCAPE; esc.pressed=down
				root.push_input(esc,true)
		else:
			motion(exit.get_global_transform_with_canvas()*(exit.size*.5))
			await shot("cancel-sheet")
			if not check(press(exit),"click the printed exit"): return false
		if not check(game.phase=="menu" and not game.ui_block and not root.disable_3d and not loader.foreground_claimed and loader.preloading and not loader.visible and not exit.is_visible_in_tree() and (not game.campaign or not game.campaign.active) and game.players.is_empty() and not FileAccess.file_exists("user://campaign-five-day-v2-dev.json"),"back at the live desk, no save, no player and no restarted map"): return false
	# Click again without waiting for the old caller to resume.
	return true

func enter(loader,ticket: int,at: int):
	var inspected=false
	var max_requests=0
	var observed_heat=false
	var early_source=false
	var shift=false
	var protected=true
	var drawn=0
	var fades=0
	var frame_at=-1
	var span=-1
	var reveal=false
	var ready_floor=false
	var before_facility=-1
	var shared_visibility=false
	var misses=0
	var cuts=preload("res://scripts/campaign/vent_geometry_cut.gd")
	var heat_path=preload("res://scripts/campaign/thermal_preparation.gd").path()
	while game.phase!="playing" or loader.busy or loader.preloading:
		await process_frame
		if not shared_visibility and is_instance_valid(loader.staging_view) and game.campaign._home_lighting!=null and game.campaign._home_lighting.warming:
			var staging=loader.staging_view
			shared_visibility=staging.find_world_3d()==root.find_world_3d() and staging.use_occlusion_culling==root.use_occlusion_culling
		var media_read=loader.desk_media!=null or loader.script_job!=null and loader.script_job.is_media_batch
		max_requests=maxi(max_requests,loader.pending_requests.size()+int(media_read))
		if not loader.runtime_ready and (loader.pending_requests.has(loader.PACKAGE) or loader.resources.has(loader.PACKAGE)):
			early_source=true
		if not observed_heat and (loader.pending_requests.has(heat_path) or loader.resources.has(heat_path)):
			observed_heat=true
			if "--prepared" in OS.get_cmdline_user_args():
				var street=loader.resources.get(loader.startup_package_path)
				check(street!=null and not street.pages.is_empty() and loader.resources.has_all(Array(street.pages)),"thermal load follows all street pages")
		if loader.progress.value>=98. and not ready_floor:
			ready_floor=true
			before_facility=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))
			misses=cuts.cache_misses
		if game.phase=="playing" and loader.busy:
			shift=true
			if not root.disable_3d and game.practice and loader.progress.value>=100.:
				drawn+=1
				if frame_at<0: frame_at=Time.get_ticks_msec()
				if loader.panel.modulate.a<1.:
					if not reveal: span=Time.get_ticks_msec()-frame_at
					reveal=true
					fades+=1
			protected=protected and game.ui_block and loader.visible and not game.pointer.engaged
		var now=Time.get_ticks_msec()
		if now-at>ENTRY_BUDGET_MS:
			check(false,"timed out entering the residence")
			return false
		if not inspected and loader.visible and loader.foreground_claimed:
			check(loader.generation==ticket and game.ui_block,"early Start claims the running job")
			var window=loader.panel.find_child("NightWindows",true,false)
			if not check(is_instance_valid(window),"window plate attached"): return false
			var room=Vector2i(9,2)
			var point=window.center(room)*window.size/window.SHEET
			motion(window.get_global_transform_with_canvas()*point)
			await process_frame
			check(window.selected and window.cell==room,"curtain inspection works over the input lock")
			click(window.get_global_transform_with_canvas()*point)
			check(window.beat==0 and window.knock_at==room and game.ui_block and loader.generation==ticket,"knock stays inside the curtain")
			inspected=true
			await shot("loading")
	await RenderingServer.frame_post_draw
	var rendered=Time.get_ticks_msec()
	measurements.engine_ms=rendered
	measurements.play_ms=rendered-started
	measurements.start_ms=rendered-at
	if before_facility>=0:
		measurements.handoff_surface_compiles=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))-before_facility
	# A blocking final draw can overshoot the deadline after the last poll.
	check(measurements.start_ms<=ENTRY_BUDGET_MS,"first playable draw within the entry budget")
	measurements.cache=loader.startup_package_path
	if OS.has_feature("editor"):
		var world_path=preload("res://scripts/campaign/offline_preparation.gd").path()
		var pages=FileAccess.file_exists(loader.Cache.path()) and FileAccess.file_exists(loader.Cache.manifest_path())
		var needs_inputs=pages or FileAccess.file_exists(world_path) or FileAccess.file_exists(heat_path)
		var scanned=not loader.Cache.result.get("inputs",{}).is_empty()
		check(scanned==needs_inputs,"scan source inputs only for existing derived resources")
	measurements.thermal_read=observed_heat
	measurements.early_source=early_source
	if "--stale-pages" in OS.get_cmdline_user_args():
		check(OS.has_feature("editor") and measurements.cache.is_empty() and ResourceLoader.exists(heat_path),"source fallback with an existing thermal bake")
		check(early_source and loader.resources.has(loader.PACKAGE),"source map shares the runtime preload queue on a miss")
		check(loader.Cache.skip_thermal and not observed_heat and not ResourceLoader.has_cached(heat_path),"stale pages reject dependent thermal data before GPU upload")
	var c=game.campaign
	measurements.prepared_bulbs=c.home_lighting.prepared_bulbs
	if is_instance_valid(c.map) and c.map.has_meta("static_shadow_batches"):
		measurements.shadow_batches=c.map.get_meta("static_shadow_batches")
	if "--prepared" in OS.get_cmdline_user_args():
		print("FIRST_SIGHT live_frames=",drawn," reveal=",fades," covered_ms=",span," lock=",protected)
		var lighting=c.home_lighting
		measurements.room_views={"drawn":lighting.warmup_draws,"reused":lighting.reused_views,"candidate":lighting.reuse_source,
			"required":lighting.required_views,"through":lighting.archive_through,
			"saved":lighting.archive_confirmed,"startup_pso":loader.room_archive.started_with_pso}
		measurements.street_solids=loader.solid_count
		var fresh=lighting.warmup_draws==8 and lighting.reused_views==0
		var disk=lighting.reuse_source=="disk" and loader.room_archive.started_with_pso and loader.background_pipelines()
		var verified=disk and lighting.warmup_draws in [2,4,6] and lighting.warmup_draws>=lighting.required_views and lighting.reused_views+lighting.warmup_draws==8
		check(lighting.warmed_map_id==lighting.map_id and not lighting.entry_pending and not lighting.warming and (fresh or verified),"all eight light views accounted for, cold entry draws every view")
		check(loader.solid_count>0 and loader.staged_solids.is_empty(),"static registration completed and authored disable modes restored before control")
		check(measurements.get("shadow_batches",{}).get("prepared_meshes",0)>0,"the live shadow pass consumed the matching street's prepared geometry")
		check(measurements.get("shadow_batches",{}).get("prepared_batches",0)>0,"the live shadow pass reused complete shadow batches from the street pages")
		check(shared_visibility and measurements.get("first_visible_primitives",0)>0,"room warmup uses the player's world and occlusion setting before the first full-size view")
		check(drawn>=3 and fades>=2 and span>=0 and protected and loader.panel.modulate.a==1.,"first full-size draw behind the desk, gradual reveal, ready for next load")
	check(inspected and backwards.is_empty() and last_value==100.,"preparation progress stays monotonic across ownership change")
	var lookout=loader.panel.find_child("NightWindows",true,false)
	check(lookout.beat==-1 and not lookout.is_processing(),"no window response in the residence")
	check(not loader.visible and not game.ui_block and c.active and c.ui.visible and c.objective_hud.is_visible_in_tree() and c.public.five_day.event=="D1-01","first playable room, no extra barrier")
	check(max_requests<=1,"no simultaneous resource requests")
	check(loader.preparation_save_attempts==0 and loader.pending_requests.is_empty(),"no staged saves or orphan reads")
	if c.map.get_meta("layout_revision","")=="huaiyin-v6":
		check(not c.map.has_meta("entry_samplers_pending"),"live map samplers bound before control")
		var weather=c.neighborhood_environment.weather
		check(not c.map.has_meta("startup_street") and is_instance_valid(weather) and c.map.get_node_or_null("Atmosphere/PassingShower")==weather,"one live weather controller from this street")
		check(c.map.has_node("Atmosphere/StreetAir") and c.map.has_node("Atmosphere/Lamplight"),"street air and lamp fittings survive handoff")
		if root.use_occlusion_culling and RenderingServer.get_current_rendering_method() in ["forward_plus","gl_compatibility"]:
			check(c.five_day.root.has_node("OriginalUndergroundOcclusion"),"station occlusion reaches the live story")
	check(loader.script_job==null and not loader.startup_media.is_empty() and loader.resources.has_all(loader.startup_media),"all startup media pinned and joined")
	if loader.startup_package_path.is_empty():
		check(loader.resources.has(loader.PACKAGE) and loader.resources.has_all(loader.source_scenery()),"source street and its scenery retained through handoff")
		check(loader.resources.has_all(loader.layout_caches(true)),"source cut and fitting caches joined before handoff")
		check(c.map.get_meta("apartment_revision",0)==4 and c.map.has_node("Buildings/NPCResidence"),"apartment interior mounted")
		var garden=c.map.get_meta("courtyard_refinement",{})
		check(c.map.get_meta("courtyard_revision",0)==2 and not garden.get("retired_plants",[]).is_empty() and c.map.has_node("Ground/GardenLandscape"),"courtyard pass and original plants retired")
		check(c.map.has_meta("outer_walk_grass_removed") and c.map.has_meta("courtyard_legacy_grass_removed"),"grass pass completed before handoff")
	if "--prepared" in OS.get_cmdline_user_args():
		check(not loader.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"paged map consumed")
		check(not early_source and not loader.resources.has(loader.PACKAGE),"prepared pages never request the source shell")
		check(observed_heat and c.handbook.phone.camera_app.thermal_scene.prepared,"thermal map bound")
		check(ready_floor and cuts.cache_misses==misses and game.has_floor_registry(),"spawn and relay registry does not recut geometry")
		check(game.round_services_ready and is_instance_valid(game.hud.monitor_panel),"round services are ready before input")
		if ResourceLoader.exists(loader.FLOOR):
			check(not game.facility_ready and game.world.dressing.lockers.is_empty(),"solo home leaves facility joinery to the covered transfer")
		check(shift and protected,"round binding and final sensor frame remain behind the curtain")
		if RenderingServer.get_current_rendering_method()=="forward_plus":
			var quality=game.render_quality_ticket
			check(quality!=null and quality.done and quality.report.status=="completed" and quality.report.materials>0,"street quality pass finished before control")
	return true

func control_checks(c):
	# Exercise the same click and movement handlers without allowing a
	# hidden script to capture the desktop. Feed look deltas to the camera
	# handler directly; native unhandled mouse events require OS capture.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	var p=game.local_player
	var hands=p.arm_motion.view_camera
	check(is_instance_valid(hands) and hands.current and hands.cull_mask==3,"both first-person layers restored before control")
	var position=p.global_position
	var serial=p.inventory.serial
	var center=Vector2(root.size)*.5
	check(not game.pointer.engaged and c.icon_hints.is_visible_in_tree() and c.icon_hints.get_child_count()==2 and "鼠标左键" in c.prompt.text,"mouse and pause chips await the first click")
	click(center)
	check(game.pointer.engaged and p.inventory.serial==serial,"first click takes control without using the held item")
	var yaw=p.yaw
	p.apply_mouse_look(Vector2(31,0))
	Input.action_press("forward")
	for i in 10: await physics_frame
	Input.action_release("forward")
	await process_frame
	check(absf(yaw-p.yaw)>.01 and p.global_position.distance_to(position)>.08 and "鼠标左键" not in c.prompt.text,"first look and steps move the player and retire the chips")
	await shot("walk")
	await key(KEY_F1)
	check(not game.pointer.engaged and "鼠标左键" in c.prompt.text,"F1 restores the capture affordance")
	await key(KEY_ESCAPE)
	check(c.panel.visible and not c.icon_hints.is_visible_in_tree(),"pause owns the surface")
	await key(KEY_ESCAPE)
	await process_frame
	check(not c.panel.visible and not game.pointer.engaged,"leaving pause cannot grant mouse capture")
	click(center)
	check(game.pointer.engaged,"fresh gesture resumes control")

func key(code: Key):
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.physical_keycode=code; ev.keycode=code; ev.pressed=down
		root.push_input(ev,true)
	await process_frame
	await RenderingServer.frame_post_draw

func camera_checks(c):
	# Keep the opening phone call from replacing the app; the sensors,
	# rendering and album still use the real resident and startup map.
	game.set_physics_process(false)
	game.local_player.set_physics_process(false)
	c.paused=true; c.actions.finish(true); c.close_panel()
	var phone=c.handbook.phone
	phone.lock.load_profile(); phone.lock.configured=true; phone.lock.unlocked=true
	c.public.evidence_album="qa-entry-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	var sensor=phone.camera_app
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	game.pointer.engaged=true
	phone.open("gallery",false)
	for n in 4: await process_frame
	var empty=c.panel_body.get_node_or_null("ContactSheet")
	if not check(is_instance_valid(empty) and empty.rows.is_empty() and not empty.remove.visible,"empty album never offers deletion"): return
	await shot("empty")
	if not check(press(empty.find_child("ResumeCamera",true,false)),"empty album opens camera"): return
	for n in 4: await process_frame
	if not check(sensor.live,"handset opens actual viewfinder"): return
	await shot("optical")
	var baseline=sensor.photos.size()
	await key(KEY_P)
	for n in 4: await process_frame
	check(sensor.photos.size()==baseline+1 and is_instance_valid(sensor.finder.thumb),"keyboard shutter updates thumbnail")
	await key(KEY_F1)
	check(not game.pointer.engaged,"F1 releases mouse")
	check(press(sensor.finder.buttons[KEY_Z]) and sensor.zoom==2 and not game.pointer.engaged,"zoom control without capture")
	check(press(sensor.finder.buttons[KEY_C]) and sensor.front,"flip control")
	for n in 6: await process_frame
	check(sensor.camera.global_basis.z.dot(game.local_player.camera.global_basis.z)<-.7,"front lens faces the player")
	await shot("self-zoom")
	await key(KEY_Z)
	for n in 5: await process_frame
	await shot("self")
	await key(KEY_C)
	check(sensor.zoom==1 and not sensor.front,"keyboard zoom and flip")
	var thermal_started=Time.get_ticks_usec()
	check(press(sensor.finder.buttons[KEY_T]) and sensor.thermal,"thermal control")
	if not sensor.thermal: await key(KEY_T)
	var deadline=Time.get_ticks_msec()+40000
	while not sensor.thermal_scene.is_ready() and Time.get_ticks_msec()<deadline: await process_frame
	if profile_entry and sensor.thermal_scene.is_ready():
		await RenderingServer.frame_post_draw
		measurements.thermal_ready_draw_ms=(Time.get_ticks_usec()-thermal_started)/1000.
	for n in 6: await process_frame
	await shot("heat")
	check(sensor.thermal and sensor.view.own_world_3d and sensor.thermal_scene.is_ready(),"thermal is live")
	if "--prepared" in OS.get_cmdline_user_args():
		var tally=sensor.thermal_scene.counters
		check(sensor.thermal_scene.prepared and tally.map_walks==0 and tally.baked_rebuilds==0 and tally.baked>0,"no thermal rescan or rebuilt street proxies")
	print("THERMAL_LIVE ",sensor.thermal_scene.counters)
	check(press(sensor.finder.buttons[KEY_P]),"tap shutter")
	for n in 4: await process_frame
	check(not game.pointer.engaged and sensor.photos.size()==baseline+2 and sensor.photos.front().thermal,"one tap saves exactly one thermal photo")
	await shot("taken")
	check(press(sensor.finder.buttons[KEY_G]) and c.handbook.page=="gallery" and not sensor.live,"tap album; sensor closes")
	for n in 6: await process_frame
	await shot("album")
	var sheet=c.panel_body.get_node_or_null("ContactSheet")
	if not check(is_instance_valid(sheet) and sheet.items.size()==baseline+2 and sheet.picture.texture!=null and not is_instance_valid(c.five_day.phone_intro.overlay),"contact sheet opens on the latest photo without unrelated tutorial"): return
	check(sheet.rows[0].is_visible_in_tree() and sheet.selected==0 and sheet.items[0].thermal,"newest photograph selected")
	check(press(sheet.rows[1]) and sheet.selected==1 and not sheet.items[sheet.selected].thermal,"switch optical and thermal without closing")
	check(press(sheet.remove) and sheet.cancel.visible,"a deletion requires confirmation")
	await process_frame
	check(press(sheet.cancel) and not sheet.cancel.visible and sensor.photos.size()==baseline+2,"cancel deletion")
	check(press(sheet.remove) and press(sheet.rows[0]) and not sheet.cancel.visible,"selecting another photograph disarms deletion")
	var path=sensor.album.path_join(sensor.selected)
	check(press(sheet.remove) and press(sheet.remove),"confirm only the selected test photograph")
	for n in 4: await process_frame
	sensor.album=""; sensor.storage()
	check(not FileAccess.file_exists(path) and sensor.photos.size()==baseline+1 and not sensor.photos[0].thermal,"disk album contains the remaining optical photo")
	var back=c.panel_body.find_child("ResumeCamera",true,false)
	if not check(is_instance_valid(back) and press(back),"return to camera from contact sheet"): return
	await process_frame
	if not check(sensor.live,"reopen lens"): return
	check(is_instance_valid(sensor.finder.thumb),"thumbnail survives reopening")
	await key(KEY_T); check(not sensor.thermal,"keyboard optical")
	check(not game.pointer.engaged,"return from gallery respects released pointer")
	var center=sensor.finder.get_global_transform_with_canvas()*(sensor.finder.size*.5)
	click(center)
	for n in 4: await process_frame
	check(game.pointer.engaged and sensor.photos.size()==baseline+1,"clicking the image resumes aim without taking a picture")
	click(center)
	for n in 4: await process_frame
	check(sensor.photos.size()==baseline+2 and not sensor.photos[0].thermal,"next click fires one optical exposure")
	await key(KEY_TAB)
	check(not sensor.live and not root.disable_3d,"return to residence")

func profile_fsr_switch():
	# Start with a saved opt-out: a fresh default already uses FSR, which
	# would hide a regression in preparation of the first temporal frame.
	check(game.fsr2.mode==0 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR,"saved native mode at the desk")
	game.pointer=MenuPointer.new(); game.pointer.game=game
	await create_timer(.7).timeout
	if not check(press(game.menu_stage.buttons.settings),"open settings"): return
	await create_timer(.5).timeout
	var area=game.hud.modal_controls
	if not check(press(area.find_child("SettingsTab4",true,false)),"open graphics"): return
	var picker=area.find_child("Select_fsr2",true,false)
	for mode in [2,3,4,1,0]:
		for i in 8: await process_frame
		var before=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		var at=Time.get_ticks_usec()
		picker.select(mode)
		picker.item_selected.emit(mode)
		await RenderingServer.frame_post_draw
		var ms=(Time.get_ticks_usec()-at)/1000.
		measurements[str(mode)]={"draw_ms":ms,"surfaces":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)-before}
		check(ms<1000. and game.fsr2.mode==mode and is_equal_approx(root.scaling_3d_scale,game.fsr2.SCALES[mode]),"mode %s applied without a multi-second stall"%mode)

func graphics_checks(c):
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var integrated=RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var initial=game.graphics_quality
	var user_file="user://qa-apartment-profile.cfg"
	check(initial==(0 if forward and integrated else 1),"new resident uses the correct adapter preset")
	check(game.neighborhood_shadows==[2,1,0][initial],"first street shadow preset matches the adapter")
	if forward:
		check(game.fsr2.mode==2 and root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and is_equal_approx(root.scaling_3d_scale,1./1.5),"FSR quality survives the handoff to the apartment")
		# Inspect the separate scales and edge filters that FSR normally replaces.
		game.set_fsr2_mode(0)
	for tier in [0,1,2]:
		# Isolate a real preset change: exclude the prior screenshot, or
		# the initial change from temporal reconstruction to native output.
		if profile_entry: await RenderingServer.frame_post_draw
		var before=pipelines()
		var started_us=Time.get_ticks_usec()
		game.set_graphics_quality(tier)
		var callback=Time.get_ticks_usec()-started_us
		var task=game.render_quality_ticket
		if profile_entry:
			var last=started_us
			var intervals=[]
			var tail=0
			for i in 600:
				await RenderingServer.frame_post_draw
				var now=Time.get_ticks_usec()
				intervals.append((now-last)/1000.)
				last=now
				if not is_instance_valid(task) or task.done: tail+=1
				if intervals.size()>=12 and tail>=3: break
			var delta=pipelines()
			for kind in delta: delta[kind]-=before[kind]
			var sample={"tier":tier,"callback_ms":callback/1000.,
				"frames":intervals.size(),"first_ms":intervals[0],"peak_ms":intervals.max(),
				"peak_frame":intervals.find(intervals.max())+1,"pipeline_delta":delta}
			if is_instance_valid(task) and task.done and task.report.get("status")=="completed":
				var stats=task.report
				sample.scene={"walk_ms":stats.preparation_usec/1000.,"apply_ms":stats.apply_usec/1000.,
					"slice_peak_ms":stats.callback_max_usec/1000.,"visited":stats.visited,"edits":stats.materials_changed}
			print("PRESET_FRAMES ",JSON.stringify(sample))
			# Optional specializations can finish later. The controlled apartment
			# must already have both depth formats when changing presets.
			if forward:
				check(delta.surface==0 and delta.draw==0,"no new surface or draw pipelines for preset "+str(tier))
				check(intervals.max()<1000.,"no second-long frame during preset "+str(tier))
		else:
			while is_instance_valid(task) and not task.done: await process_frame
		for i in 3: await process_frame
		if not check(is_instance_valid(task) and task.done and task.report.status=="completed","quality pass finished for tier "+str(tier)): return
		var app=c.handbook.phone.camera_app
		if app.sensors.has(true) and is_instance_valid(task):
			check(task.report.get("thermal_branches",0)==1 and task.report.materials>0,"only the heat proxy tree is skipped "+str(tier))
			var lens=app.sensors[true].camera
			check(lens.environment.ssao_enabled==(forward and tier>0) and lens.environment.ssil_enabled==(forward and tier==2),"thermal lens still follows the preset "+str(tier))
			check(task.report.retained_nodes==0 and task.report.retained_materials==0,"quality pass releases all nodes and materials "+str(tier))
		var expected=Viewport.SCREEN_SPACE_AA_DISABLED
		if forward: expected=Viewport.SCREEN_SPACE_AA_FXAA if tier==0 else Viewport.SCREEN_SPACE_AA_SMAA
		var samples=Viewport.MSAA_DISABLED if forward else [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][tier]
		var scale_3d=[.8,1.,1.125][tier] if forward else (.8 if tier==0 else 1.)
		check(root.msaa_3d==samples and root.screen_space_aa==expected and is_equal_approx(root.scaling_3d_scale,scale_3d),"apartment sample count, edge filter and resolution "+str(tier))
		check(c.environment.ssao_enabled==(forward and tier>0) and c.environment.ssil_enabled==(forward and tier==2),"lighting follows preset "+str(tier))
		check(root.positional_shadow_atlas_size==[1024,2048,4096][tier] and game.neighborhood_shadows==[2,1,0][tier],"shadows follow preset "+str(tier))
		check(not forward or game.local_player.arm_motion.viewport.msaa_3d==root.msaa_3d and c.handbook.phone.device.viewport.msaa_3d==root.msaa_3d,"Forward+ hands and shell share the street sample count")
		await shot("tier-"+str(tier))
	game.set_neighborhood_shadows(1)
	check(game.save_settings(user_file)==OK,"write a deliberate override to the test profile")
	game.set_graphics_quality(0)
	game._load_settings(user_file)
	check(game.graphics_quality==2 and game.neighborhood_shadows==1,"adapter defaults do not replace saved quality or separate shadows")
