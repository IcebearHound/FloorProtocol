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

func exercise():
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

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): quit(2); return
	root.unfocusable=true
	if FileAccess.file_exists(book) or FileAccess.file_exists(book+".bak"): quit(2); return
	game=Session.new(); root.add_child(game); await frames(6)
	c=game.campaign; c.model.save_path=book
	game.pointer=Pointer.new(); game.pointer.setup(game)
	game.pointer.focused=true; game.pointer.engaged=true
	await game.campaign_loading.begin(false)
	await frames(18)
	await press_pause()
	check(c.modal_key=="pause","Escape opens settings")
	if failures.is_empty(): await exercise()
	print("IMPRINT ",checks.size()," failures=",failures.size())
	game.request_quit()
