extends "res://dev/qa_registry_entry.gd"
## Run with a fresh isolated profile and Forward+. Include subsequent frames:
## the driver can stall after the setter has already returned.
const Loading=preload("res://scripts/campaign/loading_screen.gd")
var closing_at=0
var close_spans={}
var close_device={"drain_frames":0,"viewport_draw_calls":0,"draw_ms":0.,"peak_draw_ms":0.}
var draw_started_us=0
var street_reader
var held_files=0
var checkpoint_stock: WeakRef
var staged_floor: WeakRef

# Inspect the actual Forward+ target, not allocation counters (which also
# include CCTV and deferred frees). Never read pixels or touch the tree here.
class TargetProbe extends CompositorEffect:
	var guard=Mutex.new()
	var draws=0
	var color=RID()
	var extent=Vector2i.ZERO
	var sharpness=0.

	func _render_callback(_type: int,data: RenderData) -> void:
		var buffers=data.get_render_scene_buffers() as RenderSceneBuffersRD
		if not buffers: return
		guard.lock()
		draws+=1
		color=buffers.get_color_texture()
		extent=buffers.get_internal_size()
		sharpness=buffers.get_fsr_sharpness()
		guard.unlock()

	func snapshot() -> Dictionary:
		guard.lock()
		var result={"draws":draws,"color":color,"extent":extent,"sharpness":sharpness}
		guard.unlock()
		return result

func run():
	if dir.is_empty() or "--development" not in OS.get_cmdline_user_args() or FileAccess.file_exists(preferences_file()) or FileAccess.file_exists("user://campaign-five-day-v2-dev.json") or RenderingServer.get_current_rendering_method()!="forward_plus" or not RenderingServer.get_rendering_device():
		quit(2); return
	if "--apartment" in OS.get_cmdline_user_args():
		# Use the existing entry run, including its fresh adapter defaults.
		await super.run()
		return
	var saved=ConfigFile.new()
	saved.set_value("graphics","quality",1)
	saved.set_value("graphics","fsr2_mode",3)
	if saved.save(preferences_file())!=OK: quit(2); return
	root.unfocusable=true
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	game=await boot.completed
	game.pointer=MenuPointer.new(); game.pointer.game=game
	await create_timer(.7).timeout
	if "--during-read" in OS.get_cmdline_user_args():
		var loading=game.campaign_loading
		var deadline=Time.get_ticks_msec()+90000
		while Time.get_ticks_msec()<deadline and not loading.startup_complete:
			for job in loading.pending_requests.values():
				if job is Loading.StreetRead and job.count()>=8 and job.thread.is_alive():
					street_reader=job
					break
			if street_reader: break
			await process_frame
		check(street_reader!=null,"settings opened during a real street read")
	if check(press(game.menu_stage.buttons.settings),"open settings"):
		if street_reader:
			held_files=street_reader.count()
			check(game.campaign_loading.hold_background_read(),"settings click holds prefetch before the desk animation")
		await create_timer(.5).timeout
		var area=game.hud.modal_controls
		if check(press(area.find_child("SettingsTab4",true,false)),"open graphics"):
			await exercise(area)
	if street_reader:
		print("QUALITY_READ click=",held_files," after=",street_reader.count()," total=",street_reader.total," joined=",not street_reader.thread.is_started())
		if check(street_reader.thread.is_alive() and street_reader.count()<=held_files+1,"the street read yields while changing quality"):
			await resume_and_leave()
	check(saved.load(preferences_file())==OK and saved.get_value("graphics","quality")==2 and saved.get_value("graphics","fsr2_mode")==2,"both choices persisted")
	close_and_measure()

func resume_and_leave():
	var before=street_reader.count()
	game.hud.close_modal()
	var until=Time.get_ticks_msec()+5000
	while street_reader.count()==before and Time.get_ticks_msec()<until:
		await process_frame
	if not check(street_reader.count()>before and not game.campaign_loading.hold_background_read(),"closing settings resumes the same street read"): return
	if not check(press(game.menu_stage.buttons.exit),"open exit confirmation"): return
	var at=street_reader.count()
	check(game.campaign_loading.hold_background_read(),"exit click immediately holds prefetch")
	await create_timer(.5).timeout
	check(game.menu_stage.page=="exit" and street_reader.thread.is_alive() and street_reader.count()<=at+1,"confirmation holds the active reader until close")
	print("QUALITY_READ resumed=",at," on_exit=",street_reader.count())

func close_after_entry():
	if check(game.phase=="playing" and is_instance_valid(game.local_player),"apartment ready for quality switches"):
		# Solo entry binds only the floor registry. The actual service cast
		# is exercised on shutdown after the facility transfer in loading_route.
		if ResourceLoader.exists(Loading.FLOOR):
			var floor=game.world.staged_floor
			if check(game.has_floor_registry() and not game.facility_ready and game.world.checkpoint==null and is_instance_valid(floor) and floor.binding==floor.Binding.LOCKERS,"residential entry owns only the staged registry"):
				staged_floor=weakref(floor)
		elif check(game.world.checkpoint and is_instance_valid(game.world.checkpoint.stock),"checkpoint cast ready"):
			checkpoint_stock=weakref(game.world.checkpoint.stock)
		game.set_physics_process(false)
		game.local_player.set_physics_process(false)
		game.campaign.paused=true
		game.set_graphics_quality(1)
		game.set_fsr2_mode(3)
		var camera=root.get_camera_3d()
		if check(camera!=null,"apartment main camera available"):
			await switch_in_apartment(camera)
	close_and_measure()

func switch_in_apartment(camera: Camera3D):
	var original=camera.compositor
	var probe=TargetProbe.new()
	probe.effect_callback_type=CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	var effects: Array[CompositorEffect]=[probe]
	var compositor=Compositor.new()
	compositor.compositor_effects=effects
	camera.compositor=compositor
	await RenderingServer.frame_post_draw
	await create_timer(.4).timeout
	var before=probe.snapshot()
	check(before.draws>0 and before.color.is_valid() and before.extent.x>0,"main view draws into a live color target")
	var strength=game.fsr2.sharpness
	await sample("apartment_sharpness",func():
		game.fsr2.sharpness=.25 if strength>=.5 else .75
		game.fsr2.apply_sharpness(root))
	var sharp=probe.snapshot()
	check(sharp.draws>before.draws and sharp.color==before.color and not is_equal_approx(before.sharpness,sharp.sharpness) and is_equal_approx(sharp.sharpness,root.fsr_sharpness),"sharpness reaches the renderer without replacing the target")
	game.fsr2.sharpness=strength
	await sample("apartment_fsr",func(): game.set_fsr2_mode(2))
	var current=probe.snapshot()
	check(current.draws>sharp.draws and current.color.is_valid() and current.color!=sharp.color and current.extent.x>sharp.extent.x and is_equal_approx(current.sharpness,before.sharpness),"FSR quality really increases the internal resolution")
	for tier in [2,1,2]:
		# Let the first full pass finish. Keep both rapid reversals and the
		# immediate close, including cancellation of any work still running.
		var full_pass=not measurements.has("apartment_2")
		await sample("apartment_"+str(tier),func(): game.set_graphics_quality(tier),full_pass)
		check(game.graphics_quality==tier and root.positional_shadow_atlas_size==[1024,2048,4096][tier],"apartment preset applied")
		var next=probe.snapshot()
		var filtering=Viewport.ANISOTROPY_8X if tier==2 else Viewport.ANISOTROPY_4X
		check(next.draws>current.draws and next.extent==current.extent and next.color==current.color and root.anisotropic_filtering_level==filtering,"change filtering and shadows without replacing the main target")
		current=next
	camera.compositor=original
	check(game.fsr2.mode==2 and is_equal_approx(root.scaling_3d_scale,1./1.5),"apartment retains FSR quality")

func device_usage() -> Dictionary:
	# RD decrements these counters when the driver frees the allocations,
	# not when the game merely queues their RIDs for disposal.
	var rd=RenderingServer.get_rendering_device()
	return {"texture_bytes":rd.get_memory_usage(RenderingDevice.MEMORY_TEXTURES),
		"buffer_bytes":rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS),
		"cached_resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}

func begin_disposal_frame():
	draw_started_us=Time.get_ticks_usec()

func observe_disposal_frame():
	# A pending frame from before the close is not a disposal frame.
	if not draw_started_us: return
	var elapsed=(Time.get_ticks_usec()-draw_started_us)/1000.
	draw_started_us=0
	close_device.drain_frames+=1
	close_device.draw_ms+=elapsed
	close_device.peak_draw_ms=maxf(close_device.peak_draw_ms,elapsed)
	close_device.viewport_draw_calls+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func close_and_measure():
	print("QUALITY_CLOSE ",JSON.stringify({"times":measurements,"errors":failures,"during_read":street_reader!=null}))
	var generation=game.campaign_loading.generation
	close_device.before=device_usage()
	closing_at=Time.get_ticks_msec()
	print("CLOSE_UNIX_MS ",int(Time.get_unix_time_from_system()*1000))
	root.close_requested.emit()
	root.close_requested.emit()
	var shutdown=root.get_node_or_null("GameShutdown")
	if check(shutdown!=null and game.quitting,"close handled once"):
		close_spans=shutdown.spans_ms
	check(game.campaign_loading.generation==generation+1 and (not street_reader or street_reader.cancelled),"close retires the active loading ticket and reader once, before another frame")
	if OS.get_name()=="Windows":
		check(root.mode==Window.MODE_MINIMIZED,"desktop returned after persistence")
		check(not RenderingServer.render_loop_enabled and not root.has_node("GameShutdown/ExitCurtain"),"no presentation or hidden exit animation")
		RenderingServer.frame_pre_draw.connect(begin_disposal_frame)
		RenderingServer.frame_post_draw.connect(observe_disposal_frame)
	print("CLOSE_DESKTOP_MS ",Time.get_ticks_msec()-closing_at," failures=",failures.size())

func exercise(area: Control):
	var fsr=area.find_child("Select_fsr2",true,false)
	check(game.graphics_quality==1 and fsr.selected==3,"balanced profile loaded")
	check(game.campaign_loading.hold_background_read(),"settings take precedence over speculative map reads")
	for i in 10: await process_frame
	await sample("fsr",func():
		fsr.select(2)
		fsr.item_selected.emit(2))
	check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 and is_equal_approx(root.scaling_3d_scale,1./1.5),"FSR quality at two thirds resolution")
	for tier in [2,1,2]:
		await sample("preset_"+str(tier),func(): press(area.find_child("Quality"+str(tier),true,false)))
		check(game.graphics_quality==tier and root.positional_shadow_atlas_size==[1024,2048,4096][tier] and game.menu_stage.camera.environment.ssil_enabled==(tier==2),"preset updates atlas and indirect light")

func sample(label: String,action: Callable,follow_job: bool=false):
	await process_frame
	var before=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
	var at=Time.get_ticks_usec()
	action.call()
	var callback=Time.get_ticks_usec()-at
	var peak=0
	for i in 12:
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		peak=maxi(peak,now-at)
		at=now
	var stalls=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)-before
	var row={"callback_ms":callback/1000.,"peak_ms":peak/1000.,"draw_compiles":stalls}
	measurements.get_or_add(label,[]).append(row)
	check(stalls==0 and peak<1000000,"no pipeline rebuild or multi-second stall: "+label)
	if not follow_job: return
	var task=game.render_quality_ticket
	if not check(task!=null,"preset has a scene pass"): return
	var tail_peak=0
	for i in 600:
		if task.done: break
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		tail_peak=maxi(tail_peak,now-at)
		at=now
	if check(task.done and task.report.status=="completed","preset reaches the entire apartment"):
		row.job={"slices":task.report.slices.size(),"work_ms":task.report.work_usec/1000.,
			"callback_max_ms":task.report.callback_max_usec/1000.,"materials":task.report.materials,
			"changed":task.report.materials_changed,"tail_peak_ms":tail_peak/1000.}
		check(tail_peak<1000000 and Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)==before,"no delayed shader stall on the full pass")

func _finalize():
	if closing_at:
		var elapsed=Time.get_ticks_msec()-closing_at
		print("CLOSE_TREE_UNIX_MS ",int(Time.get_unix_time_from_system()*1000))
		close_device.at_tree=device_usage()
		if OS.get_name()=="Windows":
			RenderingServer.frame_pre_draw.disconnect(begin_disposal_frame)
			RenderingServer.frame_post_draw.disconnect(observe_disposal_frame)
			check(close_spans.has("release_targets") and close_device.viewport_draw_calls==0,"drain device resources without drawing hidden viewports")
		print("CLOSE_DEVICE ",JSON.stringify(close_device))
		check(not street_reader or not street_reader.thread.is_started(),"all street work joined before finalization")
		if staged_floor: check(staged_floor.get_ref()==null,"staged registry released with the world")
		if checkpoint_stock: check(checkpoint_stock.get_ref()==null,"checkpoint cast released with the world")
		check(close_spans.has("final_sync") and not is_instance_valid(game),"normal teardown released the game and synchronized the renderer")
		print("CLOSE_TREE_MS ",elapsed," failures=",failures.size()," spans_ms=",JSON.stringify(close_spans))
