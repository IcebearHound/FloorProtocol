extends CanvasLayer
## Paint the launcher card before compiling scripts or requesting content.
signal completed(game: Node)
const Card=preload("res://scripts/menu_preload.gd")
const READ_END=36.
const DESK_END=48.
const SERVICES_END=76.
const LIGHTS_START=82.
const MAIN="res://scenes/main.tscn"
# Room and audio stream through one IO request while a dedicated thread
# prepares the script graph. Only the main thread builds the scene tree.
const ScriptBatch=preload("res://scripts/loading_scripts.gd")
const Shutdown=preload("res://scripts/game_shutdown.gd")
const ROOM="res://scenes/night_registry_menu.tscn"
# Only the disabled game shell and desk need to be ready for the first
# construction pass. The same script lane continues during room assembly.
const SOUND="res://scripts/sound.gd"
const SCRIPTS=[
	SOUND, "res://scripts/campaign/loading_screen.gd", "res://scripts/game.gd", MAIN,
	"res://scripts/world.gd",
	"res://scripts/menu_anomalies.gd",
	"res://scripts/menu_stage.gd", "res://scripts/settings_ui.gd"
]
const SERVICES=[
	"res://scripts/campaign/carriage_ending.gd",
	"res://scripts/campaign/neighborhood_jobs.gd", "res://scripts/campaign/civic_jobs.gd",
	"res://scripts/campaign/nutrition_rules.gd", "res://scripts/campaign/household_tasks.gd",
	"res://scripts/campaign/five_day_delivery.gd", "res://scripts/campaign/domestic.gd",
	"res://scripts/campaign/safe07_intake.gd", "res://scripts/campaign/campaign_state.gd",
	"res://scripts/hud.gd",
	"res://scripts/speech.gd",
	"res://scripts/task_guidance.gd",
	"res://scripts/campaign/survival.gd",
	"res://scripts/campaign/nutrition_view.gd", "res://scripts/campaign/campaign_inventory.gd",
	"res://scripts/campaign/item_introduction.gd", "res://scripts/campaign/scene_actions.gd",
	"res://scripts/campaign/phone_facility.gd",
	"res://scripts/campaign/dialogue_audio.gd", "res://scripts/campaign/chapter_director.gd"
]
const MenuData=preload("res://scripts/prepared_interactions_data.gd")
const INTERACTIONS="res://assets/prepared/interactions.res"
const MEDIA=[
	"res://assets/audio/menu_horror/red_fault.ogg",
	"res://assets/audio/menu_horror/blackout.ogg",
	"res://assets/audio/menu_horror/footstep.ogg",
	"res://assets/audio/menu_horror/glass_glimpse.ogg",
	"res://assets/audio/menu_horror/drone.ogg",
	"res://shaders/film.gdshader", "res://assets/fonts/NotoSansCJKsc-Regular.otf"
]
var resources={}
var card
var desktop_window: Window
var previous_title: String
var previous_always_on_top: bool
var previous_unresizable: bool
var previous_fullscreen_shortcut: bool
var caption: Label
var progress: ProgressBar
var closing=false
var first_frame: Signal
var read_job: ScriptBatch
var media_job: ScriptBatch
var media_refs={}
var service_fault=""
var service_cancelled=false
var game: Node
var previous_disable_3d=false
var next_desk_submit=0
var profiling="--profile-loading" in OS.get_cmdline_user_args()

func _ready():
	if OS.get_name()=="Windows" and DisplayServer.get_name()!="headless":
		desktop_window=get_window()
		# The player pins the engine splash at window creation. In the editor
		# only this scene pins the card, so other tools keep their own flags.
		previous_always_on_top=OS.has_feature("editor") and desktop_window.always_on_top
	# Dedicated map/bake entries intentionally bypass the game menu lifecycle.
	if "--street-map-v8" in OS.get_cmdline_user_args():
		release_preload_pin()
		preload("res://scripts/display_settings.gd").new().apply(get_window())
		get_tree().change_scene_to_file.call_deferred("res://scenes/neighborhood/huaiyin_v8_preview.tscn")
		return
	if desktop_window and not claim_instance():
		release_preload_pin()
		OS.alert("《本层须知》已在运行，不能重复启动。\n请切换到已打开的游戏，或退出游戏后再试。","本层须知")
		get_tree().quit()
		return
	previous_disable_3d=get_viewport().disable_3d
	get_viewport().disable_3d=true
	get_tree().set_auto_accept_quit(false)
	get_window().close_requested.connect(close)
	var panel=ColorRect.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if desktop_window:
		prepare_desktop(panel)
	else:
		panel.color=Card.BACK
	add_child(panel)
	card=Card.new()
	panel.add_child(card)
	caption=card.caption; progress=card.progress; caption.text="预加载值班室"
	wait_for_card.call_deferred()

func claim_instance() -> bool:
	# Godot's Windows named pipe allows one server and one client. Hold both
	# on the root window: the startup scene is freed when the menu takes over.
	var pipe="pipe://FloorProtocol-"+str(OS.get_user_data_dir().to_lower().hash())
	for attempt in 4:
		var server=FileAccess.open(pipe,FileAccess.READ_WRITE)
		if not server: return false
		var client=FileAccess.open(pipe,FileAccess.READ_WRITE)
		if client:
			get_tree().root.set_meta("_instance_pipe",[server,client])
			return true
		# Simultaneous launches can each get one end. Release and retry.
		server.close()
		OS.delay_msec(randi_range(5,25))
	return false

func prepare_desktop(panel: ColorRect):
	# The engine already opened the frameless card at its native size.
	# A second Window would leave the original in Windows taskbar previews.
	previous_title=desktop_window.title
	previous_unresizable=desktop_window.unresizable
	previous_fullscreen_shortcut=desktop_window.fullscreen_shortcut_enabled
	desktop_window.title="本层须知"
	desktop_window.unresizable=true
	desktop_window.fullscreen_shortcut_enabled=false
	if not desktop_window.always_on_top and not desktop_window.unfocusable and not OS.has_feature("embedded_in_editor"):
		desktop_window.always_on_top=true
	desktop_window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	desktop_window.window_input.connect(preload_input)
	# Replace the desk pixels with transparent black before painting the
	# card. Ordinary alpha blending would show the room through its corners.
	var clear=Shader.new()
	clear.code="""shader_type canvas_item;
render_mode unshaded, blend_disabled;
void fragment() { COLOR = vec4(0.0); }"""
	var ink=ShaderMaterial.new()
	ink.shader=clear
	panel.material=ink

func release_preload_pin():
	if desktop_window and not previous_always_on_top and desktop_window.always_on_top:
		desktop_window.always_on_top=false

func preload_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		desktop_window.start_drag()
	elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		close()

func close():
	if closing: return
	closing=true
	release_preload_pin()
	# A minimized window may never emit frame_post_draw. If the card has
	# not drawn, disarm the read instead of waiting for an invisible frame.
	if not first_frame.is_null() and first_frame.is_connected(start): first_frame.disconnect(start)
	if read_job: read_job.cancel()
	if media_job: media_job.cancel()
	if DisplayServer.get_name()!="headless":
		if not game and OS.get_name()=="Windows":
			card.set_process(false)
			Shutdown.retire_windows_view(get_window())
		else: get_window().mode=Window.MODE_MINIMIZED
	# Both early read phases drain their own jobs. Once the service barrier
	# has passed, Main owns the normal saving path.
	if not read_job and not game: get_tree().quit()

func step(text: String,value: float):
	# The existing desk builders report milestones 85..99. Leave space
	# after assembly for first-use rendering instead of camping at 99%.
	caption.text=text
	progress.value=remap(value,85.,92.,READ_END,DESK_END) if value<=92. else remap(value,92.,99.,SERVICES_END,LIGHTS_START)
	# Reuse existing assembly yields. Do not add a frame per piece or make
	# a partially built desk visible. The last batch is sent at the barrier.
	if read_job and is_instance_valid(game) and is_instance_valid(game.preview_camera) and Time.get_ticks_msec()>=next_desk_submit and can_submit_desk():
		await submit_desk()
	else:
		await get_tree().process_frame

func can_submit_desk() -> bool:
	return not closing and not previous_disable_3d and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus"

func submit_desk():
	var camera=game.preview_camera
	var layers=camera.cull_mask
	camera.cull_mask=0
	get_viewport().disable_3d=false
	await get_tree().process_frame
	get_viewport().disable_3d=true
	camera.cull_mask=layers
	next_desk_submit=Time.get_ticks_msec()+120

func read_content(scripts: ScriptBatch) -> String:
	if scripts.start(SCRIPTS,profiling)!=OK: return MAIN
	preload("res://scripts/render_quality.gd").Fsr2.warm_up(self)
	var media_done=0
	var fault=""
	var pending=""
	var requested_at=0
	var files=[INTERACTIONS,ROOM]+MEDIA
	var validation=-1
	var clips: ScriptBatch
	var clips_ready=false
	var clips_at=0
	while true:
		var compiled=scripts.collect(resources)
		if compiled and not scripts.fault.is_empty(): fault=scripts.fault
		if clips and clips.collect(resources):
			if not clips.fault.is_empty(): fault=clips.fault
			if profiling: print("BOOT_STREAMS files=",clips.count()," ms=",(Time.get_ticks_usec()-clips_at)/1000.)
			clips=null
			clips_ready=true
		if closing or not fault.is_empty():
			if not closing: scripts.cancel()
			if clips: clips.cancel()
			if media_job: media_job.cancel()
			if compiled and pending.is_empty() and not clips: break
		elif pending.is_empty():
			if media_done<files.size():
				var path=files[media_done]
				if path==ROOM:
					# The menu cache also contains the ordered paths of the boot
					# graph's media. No script, scene or live node on this reader.
					var menu=resources[INTERACTIONS]
					if menu is MenuData and not menu.boot_media.is_empty():
						media_job=ScriptBatch.new()
						media_job.read_ahead=true
						if media_job.start(Array(menu.boot_media))!=OK: media_job=null
				var resident=ResourceLoader.get_cached_ref(path)
				if resident:
					resources[path]=resident
					media_done+=1
					continue
				if ResourceLoader.load_threaded_request(path,"",false)!=OK:
					fault=path
					continue
				pending=path
				requested_at=Time.get_ticks_usec()
			else:
				# The interactions file is now resident. Validate its inputs
				# while the remaining scripts compile, before any picking.
				if validation<0:
					var interactions=preload("res://scripts/prepared_interactions.gd")
					validation=WorkerThreadPool.add_task(interactions.available,false,"Validate menu interactions")
				# No per-clip frame barrier: one ordered reader, cancellable
				# between streams. Audio players are still made on the main thread.
				if not clips and not clips_ready and scripts.count()>0:
					var paths=ResourceLoader.get_cached_ref(SOUND).startup_streams()
					clips_at=Time.get_ticks_usec()
					clips=ScriptBatch.new()
					if clips.start(paths)!=OK:
						clips=null
						fault=SOUND
						continue
				if compiled and clips_ready: break
		var fraction=0.
		if not pending.is_empty():
			var amount=[]
			var status=ResourceLoader.load_threaded_get_status(pending,amount)
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not amount.is_empty(): fraction=float(amount[0])
			else:
				if status!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					resources[pending]=ResourceLoader.load_threaded_get(pending)
				if not resources.get(pending): fault=pending
				if profiling: print("BOOT_RESOURCE ",pending," ",(Time.get_ticks_usec()-requested_at)/1000.0," ms")
				pending=""; media_done+=1
				continue
		if closing:
			await get_tree().process_frame
			continue
		var done=scripts.count()
		if media_done<2: caption.text="预加载值班室"
		elif done==0: caption.text="读取声音和广播"
		elif done<SCRIPTS.size()/2: caption.text="整理值班记录"
		elif not compiled: caption.text="装订住户档案"
		else: caption.text="读取值班室音效"
		var room=clampf(media_done-1+fraction,0.,1.)
		var media=clips.progress() if clips else (1. if clips_ready else 0.)
		progress.value=maxf(progress.value,(READ_END-10.)*done/SCRIPTS.size()+5.*room+5.*media)
		await get_tree().process_frame
	if validation>=0:
		if not closing:
			caption.text="核对物件清单"; progress.value=READ_END
		while not WorkerThreadPool.is_task_completed(validation): await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(validation)
	return fault

# The ordered manifest covers both SCRIPTS and SERVICES. Keep the same
# media reader through desk assembly instead of cancelling it halfway.
# At handoff, drain only the current file, never leftover hints.
func finish_media():
	if not media_job: return
	media_job.cancel()
	while not media_job.collect(media_refs): await get_tree().process_frame
	if profiling: print("BOOT_MEDIA files=",media_job.count())
	media_job=null

func finish_services() -> bool:
	# The first gameplay consumer is the HUD. Join before creating it, not
	# before building the room, and never block the card on a running thread.
	var at=Time.get_ticks_usec()
	caption.text="装订住户档案"
	# All desk meshes are registered. An empty view lets Forward+ queue
	# their material pipelines now, while service scripts are still loading.
	if can_submit_desk(): await submit_desk()
	while not read_job.collect(resources):
		progress.value=lerpf(DESK_END,SERVICES_END,read_job.progress())
		await get_tree().process_frame
	await finish_media()
	if profiling: print("BOOT_SERVICE_WAIT_MS ",(Time.get_ticks_usec()-at)/1000.)
	service_fault=read_job.fault
	read_job=null
	service_cancelled=closing
	return not service_cancelled and service_fault.is_empty()

func wait_for_card():
	if closing: return
	var drawing=DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled
	first_frame=RenderingServer.frame_post_draw if drawing else get_tree().process_frame
	first_frame.connect(start,CONNECT_ONE_SHOT)

func start():
	if closing: return
	read_job=ScriptBatch.new()
	var fault=await read_content(read_job)
	# Keep read_job assigned across the handoff: close() must let this
	# coroutine join the media worker even during the frame between jobs.
	if not closing and fault.is_empty(): await step("打开值班室",86)
	if closing or not fault.is_empty():
		await finish_media()
		read_job=null
		failed(fault); return
	read_job=ScriptBatch.new()
	if read_job.start(SERVICES,profiling)!=OK:
		await finish_media()
		read_job=null
		failed(SERVICES[0]); return
	game=resources[MAIN].instantiate()
	game.set_meta("boot_loader",self)
	game.display_settings.defer_window=desktop_window!=null
	# _ready still runs; partial services must not process input/ticks.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(game)
	while not game.boot_ready:
		if service_cancelled or not service_fault.is_empty():
			# _ready has returned at the barrier. There is no campaign or
			# profile to save; the loading screen hasn't been parented yet.
			game.campaign_loading.free()
			game.queue_free()
			game=null
			failed(service_fault); return
		await get_tree().process_frame
	if closing: close_game(); return
	if game.phase=="menu" and game.supports_background_loading():
		game.campaign_loading.preload_common(media_refs)
		media_refs={}
	await step("点亮值班室",99)
	if closing: close_game(); return
	await warm_menu()
	if closing: close_game(); return
	# Draw the final batch under the card before resizing the same window.
	await get_tree().process_frame
	await get_tree().process_frame
	if closing: close_game(); return
	progress.value=100
	hide()
	if desktop_window:
		release_preload_pin()
		desktop_window.window_input.disconnect(preload_input)
		desktop_window.title=previous_title
		desktop_window.unresizable=previous_unresizable
		desktop_window.fullscreen_shortcut_enabled=previous_fullscreen_shortcut
		game.display_settings.defer_window=false
		game.display_settings.apply(desktop_window)
	game.process_mode=Node.PROCESS_MODE_INHERIT
	game.remove_meta("boot_loader")
	get_tree().current_scene=game
	get_window().close_requested.disconnect(close)
	completed.emit(game)
	if game.phase=="menu" and game.startup_preparation_allowed():
		game.campaign_loading.prime(game)
		game.campaign_loading.startup.call_deferred()
	queue_free()

func warm_menu():
	# The desk has already submitted its surfaces. With a warm Forward+
	# cache, go straight to the two real presentation frames under the card.
	var can_poll=can_submit_desk() and RenderingServer.has_method("get_pending_mesh_pipelines")
	if can_poll and int(RenderingServer.call("get_pending_mesh_pipelines"))==0:
		get_viewport().disable_3d=previous_disable_3d
		if profiling: print("BOOT_DESK_SURFACES ready=true")
		return
	# Compatibility compiles material/light variants on their first draw.
	# Reveal small batches behind the curtain so a cold driver cache cannot
	# compile the whole room in one unresponsive frame. Preserve hidden props.
	var visuals=[]
	for visual in game.menu_stage.find_children("*","GeometryInstance3D",true,false):
		if visual.visible and visual.get_viewport()==game.get_viewport():
			visuals.append(visual); visual.hide()
	get_viewport().disable_3d=previous_disable_3d
	var batch=4 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 24
	for i in visuals.size():
		visuals[i].show()
		if (i+1)%batch==0:
			if can_poll and int(RenderingServer.call("get_pending_mesh_pipelines"))==0:
				for j in range(i+1,visuals.size()): visuals[j].show()
				break
			progress.value=lerpf(LIGHTS_START,99.,float(i+1)/visuals.size())
			await get_tree().process_frame
			if closing: return

func close_game():
	game.remove_meta("boot_loader")
	game.request_quit()

func failed(path: String):
	if closing: get_tree().quit(); return
	release_preload_pin()
	card.fail("启动资源读取失败，请关闭游戏后重试。")
	push_error("Startup resource failed: "+path)
