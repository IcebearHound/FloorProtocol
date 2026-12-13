extends CanvasLayer
## Paint the loading plate before compiling scripts or requesting content.
signal completed(game: Node)
const MAIN="res://scenes/main.tscn"
# The room contains meshes, textures and materials, no scripts. Its only
# shared font already belongs to the loading plate. Allow this one worker
# to run while the main thread compiles small sections of the script graph.
const ROOM="res://scenes/night_registry_menu.tscn"
const SCRIPTS=[
	"res://scripts/campaign/loading_screen.gd", "res://scripts/sound.gd", MAIN,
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
var caption: Label
var progress: ProgressBar
var closing=false
var game: Node
var previous_disable_3d=false
var profiling="--profile-loading" in OS.get_cmdline_user_args()

func _ready():
	# Dedicated map/bake entries intentionally bypass the game menu lifecycle.
	if "--street-map-v8" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://scenes/neighborhood/huaiyin_v8_preview.tscn")
		return
	if OS.has_environment("FLOOR_BAKE_MAP"):
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	previous_disable_3d=get_viewport().disable_3d
	get_viewport().disable_3d=true
	get_tree().set_auto_accept_quit(false)
	get_window().close_requested.connect(close)
	var panel=ColorRect.new(); panel.color=Color("100e10")
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(panel)
	var plate=preload("res://scripts/registry_loading_plate.gd").new(); panel.add_child(plate)
	caption=plate.caption; progress=plate.progress; caption.text="正在读取值班室"
	start.call_deferred()

func close():
	if closing: return
	closing=true
	# Let the in-flight worker finish before releasing its dependencies.
	# Godot's main Window cannot be hidden; minimize it while the read drains.
	if DisplayServer.get_name()!="headless": get_window().mode=Window.MODE_MINIMIZED

func step(text: String,value: float):
	caption.text=text; progress.value=value
	await get_tree().process_frame

func read_content() -> String:
	# One outstanding request at a time. Even on close or a failed script
	# load, collect the worker before releasing the graph. On 4.9-dev loading
	# GDScript on a worker can retain handles through shutdown.
	var scripts_done=0
	var media_done=0
	var fault=""
	var pending=""
	var requested_at=0
	var files=[ROOM]+MEDIA
	while scripts_done<SCRIPTS.size() or media_done<files.size():
		var stopping=closing or not fault.is_empty()
		if pending.is_empty():
			if stopping: break
			if media_done<files.size():
				var path=files[media_done]
				var resident=ResourceLoader.get_cached_ref(path)
				if resident:
					resources[path]=resident
					media_done+=1
					continue
				if ResourceLoader.load_threaded_request(path,"",false)!=OK: return path
				pending=path
				requested_at=Time.get_ticks_usec()
		var fraction=0.
		if not pending.is_empty():
			var amount=[]
			var status=ResourceLoader.load_threaded_get_status(pending,amount)
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not amount.is_empty(): fraction=float(amount[0])
			else:
				if status==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: return pending
				resources[pending]=ResourceLoader.load_threaded_get(pending)
				if status!=ResourceLoader.THREAD_LOAD_LOADED or resources[pending]==null: return pending
				if profiling: print("BOOT_RESOURCE ",pending," ",(Time.get_ticks_usec()-requested_at)/1000.0," ms")
				pending=""; media_done+=1
				continue
		if not stopping and scripts_done<SCRIPTS.size():
			var start_us=Time.get_ticks_usec()
			while scripts_done<SCRIPTS.size():
				var path=SCRIPTS[scripts_done]
				var at=Time.get_ticks_usec()
				resources[path]=load(path)
				if resources[path]==null:
					fault=path
					break
				scripts_done+=1
				if profiling: print("BOOT_RESOURCE ",path," ",(Time.get_ticks_usec()-at)/1000.0," ms")
				if Time.get_ticks_usec()-start_us>=6000: break
		caption.text="正在启动 · 读取值班室" if media_done==0 else "正在启动 · 准备故事内容"
		progress.value=maxf(progress.value,85.0*(scripts_done+media_done+fraction)/(SCRIPTS.size()+files.size()))
		await get_tree().process_frame
	return fault

func start():
	# Draw before starting the first script dependency graph.
	await get_tree().process_frame
	var fault=await read_content()
	if closing: get_tree().quit(); return
	if not fault.is_empty(): failed(fault); return
	await step("正在启动 · 校验物件交互数据",85)
	# Hash/mtime checks are filesystem work too. Complete them before scene
	# construction can call collision(), with no other resource job in flight.
	var interactions=load("res://scripts/prepared_interactions.gd")
	var validation=WorkerThreadPool.add_task(interactions.available,false,"Validate menu interactions")
	while not WorkerThreadPool.is_task_completed(validation): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(validation)
	if closing: get_tree().quit(); return
	await step("正在启动 · 初始化主界面",86)
	game=resources[MAIN].instantiate()
	game.set_meta("boot_loader",self)
	# _ready still runs; partial services must not process input/ticks.
	game.process_mode=Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(game)
	# If close arrives during assembly, finish binding the bounded service
	# groups before using the normal shutdown owner (partial _ready coroutines
	# otherwise retain nodes/resources through engine teardown).
	while not game.boot_ready: await get_tree().process_frame
	if closing: close_game(); return
	await step("正在启动 · 准备显示主界面",99)
	await warm_menu()
	# Keep the curtain until the final batch has actually drawn.
	await get_tree().process_frame
	await get_tree().process_frame
	if closing: close_game(); return
	game.process_mode=Node.PROCESS_MODE_INHERIT
	game.remove_meta("boot_loader")
	get_tree().current_scene=game
	get_window().close_requested.disconnect(close)
	progress.value=100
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
	for i in visuals.size():
		visuals[i].show()
		if i%4==3: await get_tree().process_frame

func close_game():
	game.remove_meta("boot_loader")
	game.request_quit()

func failed(path: String):
	if closing: get_tree().quit(); return
	caption.text="启动资源读取失败，请重新启动游戏。"
	set_process(false)
	push_error("Startup resource failed: "+path)
	# No pending worker remains, so the error screen can close immediately.
	get_window().close_requested.disconnect(close)
	get_window().close_requested.connect(func(): get_tree().quit())
