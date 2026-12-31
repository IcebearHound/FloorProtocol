extends "res://dev/qa_registry_interface.gd"
## Real disk failure: obstruct only a private test volume's backup staging
## path. Do not replace a failed write with a simulated signal.
const Ledger=preload("res://scripts/shift_archive.gd")
const Closing=preload("res://scripts/game_shutdown.gd")
var c
var book="user://qa-deposit-case03.json"

func action(title: String) -> Button:
	for button in c.panel_body.find_children("*","Button",true,false):
		if button.text==title: return button
	return null

func press_pause():
	for down in [true,false]:
		var e=InputEventKey.new()
		e.physical_keycode=KEY_ESCAPE; e.keycode=KEY_ESCAPE
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frames(10)

func typed(code: Key):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.physical_keycode=code; e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frames(6)

func review_slip():
	var sheet=c.panel_body.find_child("WatchBreak",true,false)
	if not sheet:
		check(false,"personal field ticket present"); return
	var incoming=c.public.total_time
	var charge=c.phone_power.shown_percent()
	var held=game.local_player.inventory.equipped
	check(sheet.is_visible_in_tree() and sheet.header.heading=="已暂停" and sheet.goal==c.instrument.field_line and sheet.goal!="","same next task as the watch")
	check(sheet.meters.size()==4 and sheet.meters[-1]==charge and sheet.meters[0]==roundi(game.local_player.health),"readings belong to this player")
	check(not sheet.vote and sheet.resume_key and sheet.resume_key.is_visible_in_tree(),"no ballot in solo")
	var starting=root.size
	for extent in [Vector2i(1280,720),Vector2i(1024,768),Vector2i(1920,810)]:
		root.size=extent
		await frames(9)
		var clip=c.panel_body.find_child("DutyPage",true,false)
		check(root.get_visible_rect().grow(1.).encloses(sheet.get_global_rect()) and not clip.get_v_scroll_bar().visible and not clip.get_h_scroll_bar().visible,"no clip at "+str(extent))
	await shot("wide")
	root.size=starting; await frames(10)
	await typed(KEY_E)
	var detail=c.panel_body.find_child("DetailPage",true,false)
	check(detail.is_visible_in_tree() and not sheet.remark.is_visible_in_tree() and sheet.header.heading=="设 置","E selects graphics instead of operating a door")
	for code in [KEY_B,KEY_J,KEY_TAB]:
		await typed(code)
		check(c.modal_key=="pause" and c.paused and detail.is_visible_in_tree(),"settings cannot be replaced by field key "+OS.get_keycode_string(code))
		if not is_instance_valid(sheet): return
	await typed(KEY_Q)
	check(sheet.is_visible_in_tree() and sheet.remark.is_visible_in_tree(),"Q returns to the ticket")
	await typed(KEY_PAGEUP)
	check(c.panel_body.find_child("SubtitlesPage",true,false).is_visible_in_tree(),"previous tab wraps")
	await typed(KEY_PAGEDOWN)
	check(sheet.is_visible_in_tree(),"next tab wraps")
	check(c.paused and c.public.total_time==incoming and held==game.local_player.inventory.equipped and charge==c.phone_power.shown_percent(),"flipping through settings changes no world resources")

func exercise():
	await review_slip()
	if failures: return
	var reader=c.State.new()
	var receipt=c.panel_body.find_child("SaveStamp",true,false)
	var alarm=c.ui.find_child("SaveAlarm",true,false)
	var hit=action("保存进度")
	var leave=action("保存并返回主菜单")
	check(receipt and alarm and hit and leave,"save, exit and volume slip are all installed")
	if failures: return
	check(receipt.book==3 and receipt.is_visible_in_tree() and not alarm.visible,"volume 03 has no stray HUD reminder")
	await click(hit); await frames(17)
	check(receipt.last_clock!="" and not receipt.failed and receipt.last_clock==c.model.deposit.clock,"receipt connected to successful save")
	check(reader.load_game(book) and not reader.loaded_backup and not reader.data.has("deposit"),"primary is playable and carries no disk or wall-clock metadata")
	check(c.panel.get_global_rect().encloses(receipt.get_global_rect()) and c.panel_body.get_parent().get_global_rect().encloses(leave.get_global_rect()),"slip and exit fit at the same time")
	await shot("stamped")
	var previous=FileAccess.get_file_as_bytes(book)
	var reserve=FileAccess.get_file_as_bytes(book+".bak")
	var lock=ProjectSettings.globalize_path(book+".bak.tmp")
	if DirAccess.make_dir_absolute(lock)!=OK:
		check(false,"new private block path available"); return
	await click(leave); await frames(22)
	check(c.active and c.modal_key=="pause" and game.phase=="playing","failed save-and-close stays in pause")
	check(receipt.failed and receipt.last_clock=="" and "备份" in receipt.tooltip_text,"no green stamp on a backup failure")
	check(FileAccess.get_file_as_bytes(book)==previous and not previous.is_empty() and not reserve.is_empty() and reserve==FileAccess.get_file_as_bytes(book+".bak"),"neither playable file is damaged")
	await shot("red")
	await press_pause()
	check(not c.panel.visible and alarm.is_visible_in_tree(),"the failure remains discoverable in the field")
	check(not c.panel_body.find_child("WatchBreak",true,false) and not is_instance_valid(receipt),"no hidden ticket or duplicate save listener")
	await shot("unsaved")
	var before=c.model.deposit
	c.autosave_clock=60.
	await frames(15)
	check(not is_same(c.model.deposit,before) and not c.model.deposit.ok and alarm.visible,"a periodic save failure also keeps the alarm")
	# Remove just the empty fixture we created above.
	if DirAccess.remove_absolute(lock)!=OK:
		check(false,"release test obstruction"); return
	await press_pause()
	receipt=c.panel_body.find_child("SaveStamp",true,false)
	check(receipt and receipt.failed and not alarm.visible,"reopening pause retains the warning on the ticket only")
	if not receipt: return
	await click(action("保存进度")); await frames(22)
	check(not receipt.failed and not receipt.last_clock.is_empty() and not alarm.visible and reader.load_game(book) and not reader.loaded_backup,"retry replaces the primary and clears the failed state")
	var list=Ledger.scan(game)
	check(not list[0].used and not list[1].used and list[2].ready,"same one playable file in the registry")
	await shot("retry")
	await click(action("保存并返回主菜单")); await frames(28)
	check(game.phase=="menu","successful save and exit returns to the desk")
	var exit_ui=Closing.new()
	root.add_child(exit_ui)
	var doors=exit_ui.show_curtain(game.hud.theme)
	await shot("closing")
	await frames(36)
	check(doors.caption.text=="正在离开" and doors.clock>.0,"the exit indicator runs independently of the campaign")
	await shot("closed")
	exit_ui.queue_free()
	await frames(2)

func facility_exit(ending: bool):
	if not is_instance_valid(c.facility_story) or not c.facility_story.can_write_rolling_checkpoint():
		check(false,"a playable facility is required"); return
	var leave: Button
	var stamp
	if not ending:
		await press_pause()
		var sheet=game.hud.modal_controls.find_child("WatchBreak",true,false)
		if game.hud.modal!="settings" or not sheet: check(false,"facility opens the campaign pause ticket"); return
		check(sheet.header.heading=="已暂停" and not sheet.vote and sheet.resume_key.is_visible_in_tree(),"same solo landing instead of graphics settings")
		var elapsed=game.state.elapsed
		await typed(KEY_E)
		check(game.hud.modal_controls.find_child("DetailPage",true,false).is_visible_in_tree(),"E opens graphics from facility ticket")
		await typed(KEY_Q)
		check(sheet.is_visible_in_tree() and sheet.header.heading=="已暂停" and game.state.elapsed==elapsed,"Q returns without advancing the floor")
		stamp=game.hud.modal_controls.find_child("SaveStamp",true,false)
		leave=game.hud.modal_controls.find_child("PauseLeave",true,false)
		if not stamp or not leave or stamp.get_parent()!=sheet.save: check(false,"separate save receipt and exit"); return
		await click(sheet.save); await frames(5)
		var saved=c.State.new()
		check(not stamp.failed and game.hud.modal=="settings" and saved.load_game(book) and not saved.loaded_backup and saved.data.has("facility_snapshot"),"save current playable floor without leaving")
	var lock=ProjectSettings.globalize_path(book+".bak.tmp")
	var primary=FileAccess.get_file_as_bytes(book)
	var backup=FileAccess.get_file_as_bytes(book+".bak")
	if DirAccess.make_dir_absolute(lock)!=OK:
		check(false,"private backup staging path available"); return
	if ending:
		game.finish(true,"设施交接")
		check(game.unfiled_closeout(),"a rejected ending stays pending")
		game.hud.request_new_campaign(c.start)
		check(game.hud.modal.is_empty(),"cannot switch slots while the ending is unsaved")
		game.return_menu()
		check(game.phase=="result" and game.unfiled_closeout(),"failed retry leaves the actual result open")
	else:
		await click(leave); await frames(5)
		check(game.phase=="playing" and c.enabled and game.hud.modal=="settings","a failed save leaves the room intact")
		check(is_instance_valid(stamp) and stamp.failed and "备份" in stamp.tooltip_text,"failed facility receipt on the retry control")
	check(primary==FileAccess.get_file_as_bytes(book) and backup==FileAccess.get_file_as_bytes(book+".bak"),"failed exit keeps both playable copies")
	if DirAccess.remove_absolute(lock)!=OK: check(false,"unblock private storage"); return
	if not failures.is_empty(): return
	await shot("ending-unsaved" if ending else "floor-unsaved")
	if ending: game.return_menu()
	else: await click(leave)
	await frames(10)
	var reader=c.State.new()
	check(game.phase=="menu" and reader.load_game(book) and not reader.loaded_backup and reader.data.stage==("complete" if ending else "facility"),"retry persists the correct stage before leaving")

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	root.unfocusable=true
	if FileAccess.file_exists(book) or FileAccess.file_exists(book+".bak"): quit(2); return
	game=Session.new(); root.add_child(game); await frames(6)
	c=game.campaign; c.model.save_path=book
	var ending="--closeout" in OS.get_cmdline_user_args()
	var facility=ending or "--facility" in OS.get_cmdline_user_args()
	if facility:
		c.model.begin_five_day(703)
		c.model.transition("facility")
		if not c.model.save_game(): check(false,"write isolated entrance"); quit(2); return
	await game.campaign_loading.begin(facility)
	if facility:
		game.director.automatic=false; game.monsters.automatic=false
	await frames(18)
	# As in the hallway test, supply only the fixture's local focus.
	# Do not subscribe an unfocusable QA window to real desktop focus changes.
	game.pointer=Pointer.new(); game.pointer.game=game
	game.pointer.focused=true
	if facility: await facility_exit(ending)
	else:
		await press_pause()
		check(c.modal_key=="pause","Escape opens settings")
		if failures.is_empty(): await exercise()
	print("IMPRINT ",checks.size()," failures=",failures.size())
	game.request_quit()
