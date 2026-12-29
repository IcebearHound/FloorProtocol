extends CanvasLayer
## Paint the launcher card before compiling scripts or requesting content.
signal completed(game: Node)
const Card=preload("res://scripts/menu_preload.gd")
const READ_END=62.
const LIGHTS_START=82.
const MAIN="res://scenes/main.tscn"
# Room and audio stream through one IO request while a dedicated thread
# prepares the script graph. Only the main thread builds the scene tree.
const ScriptBatch=preload("res://scripts/loading_scripts.gd")
const ROOM="res://scenes/night_registry_menu.tscn"
# The first completed type publishes the clip list for the IO lane.
const SOUND="res://scripts/sound.gd"
const SCRIPTS=[
	SOUND, "res://scripts/campaign/loading_screen.gd", MAIN,
	"res://scripts/world.gd", "res://scripts/expedition.gd",
	"res://scripts/night_director.gd", "res://scripts/work_orders.gd",
	"res://scripts/encounters.gd", "res://scripts/locker_pressure.gd",
	"res://scripts/monitor_system.gd", "res://scripts/menu_anomalies.gd",
	"res://scripts/menu_stage.gd", "res://scripts/settings_ui.gd",
	"res://scripts/campaign/carriage_ending.gd",
	"res://scripts/campaign/neighborhood_jobs.gd", "res://scripts/campaign/civic_jobs.gd",
	"res://scripts/campaign/nutrition_rules.gd", "res://scripts/campaign/household_tasks.gd",
	"res://scripts/campaign/five_day_delivery.gd", "res://scripts/campaign/domestic.gd",
	"res://scripts/campaign/safe07_intake.gd", "res://scripts/campaign/campaign_state.gd",
	"res://scripts/hud.gd", "res://scripts/monitor_panel.gd",
	"res://scripts/surveillance.gd", "res://scripts/subway.gd", "res://scripts/field_devices.gd",
	"res://scripts/speech.gd", "res://scripts/reception_dialogue.gd",
	"res://scripts/facility_tasks.gd", "res://scripts/task_guidance.gd",
	"res://scripts/spectator.gd", "res://scripts/campaign/survival.gd",
	"res://scripts/campaign/nutrition_view.gd", "res://scripts/campaign/campaign_inventory.gd",
	"res://scripts/campaign/item_introduction.gd", "res://scripts/campaign/scene_actions.gd",
	"res://scripts/campaign/phone_facility.gd", "res://scripts/campaign/home_lighting.gd",
	"res://scripts/campaign/dialogue_audio.gd", "res://scripts/campaign/chapter_director.gd"
]
const MEDIA=[
	"res://assets/audio/menu_horror/red_fault.ogg",
	"res://assets/audio/menu_horror/blackout.ogg",
	"res://assets/audio/menu_horror/footstep.ogg",
	"res://assets/audio/menu_horror/glass_glimpse.ogg",
	"res://assets/audio/menu_horror/drone.ogg",
	"res://shaders/film.gdshader", "res://assets/fonts/NotoSansCJKsc-Regular.otf",
	"res://assets/prepared/interactions.res"
]
var resources={}
var card
var splash: Window
var caption: Label
var progress: ProgressBar
var closing=false
var game: Node
var previous_disable_3d=false
var profiling="--profile-loading" in OS.get_cmdline_user_args()

func _ready():
	# Dedicated map/bake entries intentionally bypass the game menu lifecycle.
	if "--street-map-v8" in OS.get_cmdline_user_args():
		preload("res://scripts/display_settings.gd").new().apply(get_window())
		get_tree().change_scene_to_file.call_deferred("res://scenes/neighborhood/huaiyin_v8_preview.tscn")
		return
	if OS.has_environment("FLOOR_BAKE_MAP"):
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	if OS.get_name()=="Windows" and DisplayServer.get_name()!="headless" and not claim_instance():
		OS.alert("《本层须知》已在运行，不能重复启动。\n请切换到已打开的游戏，或退出游戏后再试。","本层须知")
		get_tree().quit()
		return
	previous_disable_3d=get_viewport().disable_3d
	get_viewport().disable_3d=true
	get_tree().set_auto_accept_quit(false)
	get_window().close_requested.connect(close)
	card=Card.new()
	if OS.get_name()=="Windows" and DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		open_splash()
	else:
		var panel=ColorRect.new(); panel.color=Card.BACK
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(panel)
		panel.add_child(card)
	caption=card.caption; progress=card.progress; caption.text="预加载值班室"
	start.call_deferred()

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

func open_splash():
	var root=get_window()
	splash=Window.new()
	splash.name="BootSplash"
	splash.title="本层须知"
	splash.visible=false
	splash.force_native=true
	splash.transient=true
	splash.borderless=true
	splash.unresizable=true
	splash.unfocusable=root.unfocusable
	splash.transparent=true
	splash.transparent_bg=true
	splash.disable_3d=true
	splash.size=Card.DESKTOP_SIZE
	splash.position=root.position+(root.size-splash.size)/2
	splash.close_requested.connect(close)
	splash.window_input.connect(splash_input)
	add_child(splash)
	splash.add_child(card)
	# Leave the identical static print in place while Windows creates
	# the live surface, so a slow swapchain setup won't flash the desktop.
	splash.show()
	# Godot's main Window cannot hide. On Windows this polygon sets the
	# native region: clip all pixels and clicks outside the client area
	# while the real desk renders behind the splash.
	root.mouse_passthrough_polygon=PackedVector2Array([Vector2(-102,-102),Vector2(-100,-102),Vector2(-102,-100)])
	root.transparent=false

func splash_input(event: InputEvent):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		splash.start_drag()
	elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		close()

func close():
	if closing: return
	if card.error: get_tree().quit(); return
	closing=true
	# Let the in-flight worker finish before releasing its dependencies.
	# Godot's main Window cannot be hidden; minimize it while the read drains.
	if DisplayServer.get_name()!="headless": get_window().mode=Window.MODE_MINIMIZED

func step(text: String,value: float):
	# The existing desk builders report milestones 85..99. Leave space
	# after assembly for first-use rendering instead of camping at 99%.
	caption.text=text
	progress.value=remap(value,85.,99.,READ_END,LIGHTS_START)
	await get_tree().process_frame

func read_content() -> String:
	var scripts=ScriptBatch.new()
	if scripts.start(SCRIPTS,profiling)!=OK: return MAIN
	preload("res://scripts/render_quality.gd").Fsr2.warm_up(self)
	var media_done=0
	var fault=""
	var pending=""
	var requested_at=0
	var files=[ROOM]+MEDIA
	var validation=-1
	var queued_streams=false
	while true:
		var compiled=scripts.collect(resources)
		if compiled and not scripts.fault.is_empty(): fault=scripts.fault
		if closing or not fault.is_empty():
			scripts.cancel()
			if compiled and pending.is_empty(): break
		elif pending.is_empty():
			if not queued_streams and scripts.count()>0:
				# This type is already pinned; do not load it a second time on
				# the main thread or construct an audio player on a worker.
				files.append_array(ResourceLoader.get_cached_ref(SOUND).startup_streams())
				queued_streams=true
			if media_done<files.size():
				var path=files[media_done]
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
				if compiled: break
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
		var done=scripts.count()
		if media_done==0: caption.text="预加载值班室"
		elif done==0: caption.text="读取声音和广播"
		elif done<SCRIPTS.size()/2: caption.text="整理值班记录"
		elif not compiled: caption.text="装订住户档案"
		else: caption.text="读取值班室音效"
		var room=clampf(media_done+fraction,0.,1.)
		var media=(maxf(0.,media_done-1.+fraction)/(files.size()-1)) if queued_streams else 0.
		progress.value=maxf(progress.value,(READ_END-12.)*done/SCRIPTS.size()+6.*room+6.*media)
		await get_tree().process_frame
	if validation>=0:
		caption.text="核对物件清单"; progress.value=READ_END
		while not WorkerThreadPool.is_task_completed(validation): await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(validation)
	return fault

func start():
	if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
		await RenderingServer.frame_post_draw
	else: await get_tree().process_frame
	if closing: get_tree().quit(); return
	var fault=await read_content()
	if closing: get_tree().quit(); return
	if not fault.is_empty(): failed(fault); return
	await step("打开值班室",86)
	if closing: get_tree().quit(); return
	game=resources[MAIN].instantiate()
	game.set_meta("boot_loader",self)
	game.display_settings.defer_window=splash!=null
	# _ready still runs; partial services must not process input/ticks.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(game)
	# If close arrives during assembly, finish binding the bounded service
	# groups before using the normal shutdown owner (partial _ready coroutines
	# otherwise retain nodes/resources through engine teardown).
	while not game.boot_ready: await get_tree().process_frame
	if closing: close_game(); return
	if game.phase=="menu" and game.supports_background_loading():
		game.campaign_loading.preload_common()
	await step("点亮值班室",99)
	if closing: close_game(); return
	await warm_menu()
	if closing: close_game(); return
	if splash:
		# Only now may a saved fullscreen mode take over the monitor.
		game.display_settings.defer_window=false
		game.display_settings.apply(get_window())
	# Keep the curtain until the final batch has actually drawn.
	await get_tree().process_frame
	await get_tree().process_frame
	if closing: close_game(); return
	game.process_mode=Node.PROCESS_MODE_INHERIT
	game.remove_meta("boot_loader")
	get_tree().current_scene=game
	get_window().close_requested.disconnect(close)
	progress.value=100
	if splash:
		get_window().mouse_passthrough_polygon=PackedVector2Array()
		splash.hide()
	completed.emit(game)
	if game.phase=="menu" and game.startup_preparation_allowed():
		game.campaign_loading.prime(game)
		game.campaign_loading.startup.call_deferred()
	queue_free()

func warm_menu():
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
			progress.value=lerpf(LIGHTS_START,99.,float(i+1)/visuals.size())
			await get_tree().process_frame
			if closing: return

func close_game():
	game.remove_meta("boot_loader")
	game.request_quit()

func failed(path: String):
	if closing: get_tree().quit(); return
	card.fail("启动资源读取失败，请关闭游戏后重试。")
	push_error("Startup resource failed: "+path)
