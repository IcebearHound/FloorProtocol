extends SceneTree
## Two takes from a disposable D3-03 save: the meal and the counter-to-gate shot.
## Give APPDATA & LOCALAPPDATA their own FloorProtocol-prepare-user-<nonce>
## profile as in Start-MetroPreview. Use the pinned editor and an empty output
## directory: --windowed --unfocusable --position -12000,-12000
## --resolution 1920x1080 --audio-driver Dummy --fixed-fps 60
## --write-movie <dir>/order.png --script res://dev/capture_last_order.gd
## -- --development --five-day-dev. Keep the matching WAV; the LAST_ORDER
## marks locate each take, excluding startup and the reposition between them.
## Append --booth-only to stop after the receipt instead.
const SIZE=Vector2i(1920,1080)
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Edit=preload("res://scripts/campaign/east_signal.gd")

func _init():
	# MovieWriter takes its capture size before the window or game exists.
	if not Engine.get_write_movie_path().is_empty():
		# The Windows boot splash is smaller than the campaign viewport.
		for suffix in ["",".windows"]:
			ProjectSettings.set_setting("display/window/size/window_width_override"+suffix,SIZE.x)
			ProjectSettings.set_setting("display/window/size/window_height_override"+suffix,SIZE.y)

func _initialize():
	if Engine.get_write_movie_path().is_empty():
		push_error("Supply --write-movie in an empty recording directory.")
		quit(2)
		return
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	if not profile.contains("/FloorProtocol-prepare-user-") or not OS.get_user_data_dir().replace("\\","/").simplify_path().begins_with(profile+"/"):
		push_error("Use a temporary capture profile.")
		quit(2)
		return
	call_deferred("record")

func record():
	var game=preload("res://dev/qa_isolated_game.gd").new()
	game.name="FloorProtocol"
	game.pointer=preload("res://dev/pointer_benchmark_input.gd").new()
	game.qa_settings_path="user://last-order-preferences.cfg"
	root.unfocusable=true
	root.transparent=false
	root.size=SIZE
	game.display_settings.defer_window=true
	root.add_child(game)
	await process_frame
	await process_frame
	var chapter=game.campaign
	game.campaign_loading.select_save_path("user://last-order.json")
	chapter.model.begin_five_day(26141001)
	chapter.State.FiveDay.enter(chapter.model,"D3-03")
	if not chapter.model.save_game():
		push_error(chapter.model.error)
		quit(2)
		return
	print("LAST_ORDER loading")
	await game.campaign_loading.begin(true)
	if not chapter.active or not is_instance_valid(game.local_player):
		push_error("Unable to enter the campaign: "+chapter.model.error)
		quit(2)
		return
	var w=chapter.five_day
	var f=chapter.model.data.five_day
	if f.event!="D3-03":
		push_error("Unexpected entry: "+str(f.event))
		quit(2)
		return
	var p=game.local_player
	# No flags or actors are substituted. Film the share first, so the
	# campaign sets the dusk lighting, ticket, souvenir and servings.
	chapter.rehouse_player(1,chapter.ORIGIN+Space.point(chapter,"B06",Vector3(59.97,.08,-63.14)))
	p.yaw=PI*.5
	p.rotation.y=p.yaw
	p.pitch=-.44
	for frame in 90: await process_frame
	w.finish_task("D3-03","gather",{"id":1,"token":chapter.member_tokens[1],"station":"pizza_table","online":[1],"all_here":true})
	var raised=false
	for frame in 1200:
		await RenderingServer.frame_post_draw
		var meal=chapter.model.data.five_day.world.pizza
		if frame==0: print("LAST_ORDER booth frame=",Engine.get_frames_drawn())
		if meal.eaten: break
		if not raised and meal.elapsed>=4.46 and w.pizza.can_raise(1):
			w.pizza.toast(1)
			raised=true
	if not chapter.model.data.five_day.world.pizza.eaten:
		push_error("The meal did not finish.")
		quit(2)
		return
	print("LAST_ORDER bill frame=",Engine.get_frames_drawn())
	for frame in 112: await process_frame
	if "--booth-only" in OS.get_cmdline_user_args():
		await end_take(game)
		return
	# The operator's second mark is the till. After the pickup the game
	# alone drives the lens, the sound buses and the return to first person.
	chapter.rehouse_player(1,chapter.ORIGIN+Space.point(chapter,"B06",Vector3(59.84,.08,-66.14)))
	p.yaw=-.13
	p.rotation.y=p.yaw
	p.pitch=-.22
	print("LAST_ORDER counter ",chapter.map.get_meta("layout_revision","")," viewport=",root.size)
	for frame in 72: await process_frame
	w.finish_task("D3-03","pack",{"id":1,"token":chapter.member_tokens[1],"station":"pizza_counter","online":[1]})
	if not Edit.running(chapter.model.data.five_day):
		push_error("The box was not collected.")
		quit(2)
		return
	var cinema=w.pizza.cinema
	var started=false
	var clip_end=-1
	for frame in 3600:
		await RenderingServer.frame_post_draw
		if cinema.active:
			if not started:
				print("LAST_ORDER in frame=",Engine.get_frames_drawn()," t=",cinema.time)
				started=true
		elif started:
			clip_end=Engine.get_frames_drawn()
			print("LAST_ORDER out frame=",clip_end," event=",chapter.public.five_day.event)
			break
	if clip_end<0:
		push_error("Campaign camera did not hand control back.")
		quit(2)
		return
	for frame in 58: await process_frame
	await end_take(game)

func end_take(game):
	# Keep the root render target valid for MovieWriter through its last
	# frame. Normal desktop shutdown retires the Windows viewport early.
	game.return_menu()
	await game.campaign_loading.drain_requests()
	await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	quit()
