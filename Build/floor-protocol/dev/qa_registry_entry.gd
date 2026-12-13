extends SceneTree
## Start at the shipping scene, not Game.new(). Requires an empty isolated
## profile; never delete or overwrite an existing campaign for this check.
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
	root.get_texture().get_image().save_png(dir.path_join(label+".png"))

func press(button: Button) -> bool:
	var at=button.get_global_transform_with_canvas()*(button.size*.5)
	motion(at)
	var received=[false]
	button.pressed.connect(func(): received[0]=true,CONNECT_ONE_SHOT)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT; ev.position=at; ev.global_position=at; ev.pressed=down
		root.push_input(ev,true)
	return received[0]

func run():
	var args=OS.get_cmdline_user_args()
	if dir.is_empty() or DisplayServer.get_name()=="headless" or "--development" not in args or FileAccess.file_exists("user://campaign-five-day-v2-dev.json"):
		quit(2); return
	root.unfocusable=true
	started=Time.get_ticks_msec()
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	boot.progress.value_changed.connect(measure)
	if "--close-during-read" in args:
		while not boot.game and ResourceLoader.load_threaded_get_status(boot.ROOM)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await process_frame
		if not check(not boot.game,"close before Main while room worker is active"): quit(1); return
		root.close_requested.emit()
		return
	game=await boot.completed
	measurements.menu_ms=Time.get_ticks_msec()-started
	check(not root.disable_3d and game.boot_ready and game.menu_stage.camera.current and current_scene==game,"menu owns the rendered scene")
	check(backwards.is_empty() and last_value==100.,"boot progress completes without a jump back")
	last_value=-1.
	var loader=game.campaign_loading
	loader.progress.value_changed.connect(measure)
	game.pointer=MenuPointer.new(); game.pointer.game=game
	await process_frame
	check(game.campaign._five_day==null and not game.campaign.active,"first menu frame does not construct the campaign")
	check(loader.preloading and not loader.foreground_claimed,"menu owns one background job")
	var ticket=loader.generation
	var button=game.menu_stage.buttons.get("new")
	var at=Time.get_ticks_msec()
	if check(is_instance_valid(button) and button.is_visible_in_tree() and press(button),"real Start button accepted a click"):
		check(await enter(loader,ticket,at)==true,"complete entry inspection")
	print("REGISTRY_ENTRY ",JSON.stringify({"times":measurements,"errors":failures,"regressions":backwards.slice(0,5)}))
	game.request_quit()

func enter(loader,ticket: int,at: int):
	var inspected=false
	var peak=0
	var prev=at
	while game.phase!="playing" or loader.busy or loader.preloading:
		await process_frame
		var now=Time.get_ticks_msec()
		peak=maxi(peak,now-prev); prev=now
		if now-at>180000:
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
			inspected=true
			await shot("loading")
	await RenderingServer.frame_post_draw
	measurements.play_ms=Time.get_ticks_msec()-started
	measurements.start_ms=measurements.play_ms-at
	measurements.longest_frame_ms=peak
	measurements.cache=loader.startup_package_path
	var c=game.campaign
	check(inspected and backwards.is_empty() and last_value==100.,"preparation progress stays monotonic across ownership change")
	check(not loader.visible and not game.ui_block and c.active and c.ui.visible and c.objective_hud.is_visible_in_tree() and c.public.five_day.event=="D1-01","first playable room, no extra barrier")
	check(loader.preparation_save_attempts==0 and loader.pending_requests.is_empty(),"no staged saves or orphan reads")
	if "--prepared" in OS.get_cmdline_user_args():
		check(not loader.startup_package_path.is_empty() and c.map.get_meta("prepared_runtime_layout",false),"paged map consumed")
		check(c.handbook.phone.camera_app.thermal_scene.prepared,"thermal map bound")
	await shot("apartment")
	return true
