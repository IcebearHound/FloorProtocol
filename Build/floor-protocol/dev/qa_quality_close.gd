extends "res://dev/qa_registry_entry.gd"
## Run with a fresh isolated profile and Forward+. Include subsequent frames:
## the driver can stall after the setter has already returned.
const Loading=preload("res://scripts/campaign/loading_screen.gd")
var closing_at=0
var close_spans={}
var street_reader
var held_files=0

func run():
	if dir.is_empty() or "--development" not in OS.get_cmdline_user_args() or FileAccess.file_exists("user://preferences.cfg") or FileAccess.file_exists("user://campaign-five-day-v2-dev.json") or RenderingServer.get_current_rendering_method()!="forward_plus" or not RenderingServer.get_rendering_device():
		quit(2); return
	if "--apartment" in OS.get_cmdline_user_args():
		# Use the existing entry run, including its fresh adapter defaults.
		await super.run()
		return
	var saved=ConfigFile.new()
	saved.set_value("graphics","quality",1)
	saved.set_value("graphics","fsr2_mode",3)
	if saved.save("user://preferences.cfg")!=OK: quit(2); return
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
		await create_timer(.5).timeout
		if street_reader: held_files=street_reader.count()
		var area=game.hud.modal_controls
		if check(press(area.find_child("SettingsTab4",true,false)),"open graphics"):
			await exercise(area)
	if street_reader:
		check(street_reader.thread.is_alive() and street_reader.count()<=held_files+1,"the street read yields while changing quality")
	check(saved.load("user://preferences.cfg")==OK and saved.get_value("graphics","quality")==2 and saved.get_value("graphics","fsr2_mode")==2,"both choices persisted")
	close_and_measure()

func close_after_entry():
	if check(game.phase=="playing" and is_instance_valid(game.local_player),"apartment ready for quality switches"):
		game.set_physics_process(false)
		game.local_player.set_physics_process(false)
		game.campaign.paused=true
		game.set_graphics_quality(1)
		game.set_fsr2_mode(3)
		await create_timer(.4).timeout
		await sample("apartment_fsr",func(): game.set_fsr2_mode(2))
		for tier in [2,1,2]:
			await sample("apartment_"+str(tier),func(): game.set_graphics_quality(tier))
			check(game.graphics_quality==tier and root.positional_shadow_atlas_size==[1024,2048,4096][tier],"apartment preset applied")
		check(game.fsr2.mode==2 and is_equal_approx(root.scaling_3d_scale,1./1.5),"apartment retains FSR quality")
	close_and_measure()

func close_and_measure():
	print("QUALITY_CLOSE ",JSON.stringify({"times":measurements,"errors":failures}))
	var generation=game.campaign_loading.generation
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

func sample(label: String,action: Callable):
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
	measurements.get_or_add(label,[]).append({"callback_ms":callback/1000.,"peak_ms":peak/1000.,"draw_compiles":stalls})
	check(stalls==0 and peak<1000000,"no pipeline rebuild or multi-second stall: "+label)

func _finalize():
	if closing_at:
		check(not street_reader or not street_reader.thread.is_started(),"all street work joined before finalization")
		check(close_spans.has("final_sync") and not is_instance_valid(game),"normal teardown released the game and synchronized the renderer")
		print("CLOSE_TREE_MS ",Time.get_ticks_msec()-closing_at," failures=",failures.size()," spans_ms=",JSON.stringify(close_spans))
