extends "res://dev/qa_registry_entry.gd"
## Same isolated, windowed --development profile as qa_registry_entry.
## Run from source without a prepared street. Only DETAIL_REENTRY failures=0
## is a pass. A short common compile may leave no live batch to interrupt.
const READ_BUDGET_MS=20000
const DEV_SLOT="user://campaign-five-day-v2-dev.json"

func missed_window(reason: String):
	print("DETAIL_WINDOW_MISSED ",reason)
	game.request_quit()

func run():
	var args=OS.get_cmdline_user_args()
	if (dir.is_empty() or DisplayServer.get_name()=="headless" or "--development" not in args
			or FileAccess.file_exists(DEV_SLOT) or "--five-day-v8" in args or OS.has_feature("five-day-original-v6-preview")):
		quit(2); return
	root.unfocusable=true
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	game=await boot.completed
	var loader=game.campaign_loading
	var handoff=Time.get_ticks_msec()+90000
	while not game.campaign and Time.get_ticks_msec()<handoff: await process_frame
	if not check(game.campaign!=null and game.campaign.model.save_path==DEV_SLOT,"isolated development slot selected"):
		game.request_quit(); return
	var common=loader.script_job
	game.pointer=MenuPointer.new(); game.pointer.game=game
	await process_frame
	var pressed_at=Time.get_ticks_msec()
	if not check(press(game.menu_stage.buttons.new),"new game releases the background read delay"):
		game.request_quit(); return
	if common==null:
		missed_window("common compiler already handed off"); return
	var deadline=Time.get_ticks_msec()+READ_BUDGET_MS
	while loader.street_details==null and loader.script_job==common and Time.get_ticks_msec()<deadline:
		await process_frame
	var reader=loader.street_details
	if loader.script_job!=common and common.fault.is_empty():
		missed_window("common compiler finished before the first shared batch"); return
	if reader!=null and not reader.thread.is_alive() and reader.fault.is_empty():
		missed_window("first detail batch already finished"); return
	if not check(reader!=null and loader.script_job==common and loader.pending_requests.get(reader.first)==reader
			and loader.pending_requests.size()==1,"shared type job and the single live detail batch overlap"):
		game.request_quit(); return
	reader.set_paused(true)
	print("DETAIL_INTERRUPT count=",reader.count()," common=",common.count()," ticket=",loader.generation)
	var old=loader.generation
	var ref=weakref(reader)
	# Retire the menu action as well as the loader. Let the normal menu path
	# issue the next background ticket; the test must not do that for it.
	game.return_menu()
	check(loader.street_details==null and loader.generation>old and not loader.preloading,"retired detail pins and old ticket")
	deadline=Time.get_ticks_msec()+READ_BUDGET_MS
	while (loader.script_job==common or loader.pending_requests.get(reader.first)==reader
			or loader.generation<=old+1) and Time.get_ticks_msec()<deadline:
		await process_frame
	print("DETAIL_RETURN count=",reader.count()," ticket=",loader.generation," preloading=",loader.preloading," accepted=",loader.foreground_claimed)
	check(reader.cancelled and not reader.thread.is_started() and reader.fault.is_empty(),"cancel joins the paused detail reader")
	check(not common.thread.is_started() and common.fault.is_empty() and loader.script_job!=common,"common script job joined")
	check(loader.pending_requests.get(reader.first)!=reader and loader.generation>old+1
			and loader.preloading and not loader.foreground_claimed,"new background ticket only, no orphan foreground claim")
	reader=null
	for _i in 3: await process_frame
	check(ref.get_ref()==null,"retired detail batch released")
	check(game.phase=="menu" and not game.ui_block and not root.disable_3d and not game.campaign.active
			and not FileAccess.file_exists(game.campaign.model.save_path),"menu restored and save untouched")
	if not failures.is_empty():
		print("DETAIL_RECOVERY_FAILED failures=",failures.size())
		game.request_quit(); return
	if not check(press(game.menu_stage.buttons.new),"real Start after cancellation"):
		game.request_quit(); return
	print("DETAIL_RETRY elapsed_ms=",Time.get_ticks_msec()-pressed_at," action=",game.menu_stage.pending_action)
	if not check(game.menu_stage.pending_action=="new","the second click reached the ledger, not just the button"):
		game.request_quit(); return
	deadline=Time.get_ticks_msec()+ENTRY_BUDGET_MS
	while (game.phase!="playing" or loader.busy or loader.preloading or game.ui_block) and Time.get_ticks_msec()<deadline:
		await process_frame
	check(game.phase=="playing" and game.campaign.active and is_instance_valid(game.local_player)
			and not loader.busy and not loader.preloading and not game.ui_block and not root.disable_3d,"playable on second ticket")
	check(loader.script_job==null and loader.street_details==null and loader.pending_requests.is_empty()
			and loader.resources.has_all([loader.PACKAGE,loader.FLOOR,loader.PLATFORM]),"second ticket owns one street, both rooms and no old jobs")
	var activated=false
	if is_instance_valid(game.campaign.map):
		var residents=game.campaign.map.get_children().filter(func(n):return n.has_meta("resident_index"))
		activated=residents.size()==6 and not game.campaign.map.has_meta("prepared_residents")
	check(activated,"residents activated just once")
	print("DETAIL_REENTRY failures=",failures.size()," generation=",loader.generation)
	game.request_quit()
