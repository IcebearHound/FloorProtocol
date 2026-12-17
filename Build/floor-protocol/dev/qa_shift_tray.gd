extends "res://dev/qa_room_arrival.gd"
## Uses only fresh campaign filenames in the isolated profile. --late-new
## chooses a blank book during the temporary street bind. --read-copy
## asks the real Continue control to restore the backup in book 02.
const Files=preload("res://scripts/shift_archive.gd")
const Menu=preload("res://scripts/bloodlines_menu.gd")
var h
var cases=[]
var launch_count=0

func tap(code: Key):
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.physical_keycode=code; ev.keycode=code; ev.pressed=down
		root.push_input(ev,true)
		await frames(2)

func action():
	launch_count+=1

func missing(s: String):
	check(false,s)
	print("BOOKS_FAILED ",failures)
	game.request_quit()

func damage(path: String):
	var short=FileAccess.open(path,FileAccess.WRITE)
	short.store_string("{\"schema\":1,")
	short.close()

func run():
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if output.is_empty() or not FileAccess.file_exists(source) or DisplayServer.get_name()=="headless":
		quit(2);return
	root.unfocusable=true
	game=Session.new()
	root.add_child(game)
	current_scene=game
	await frames()
	game.pointer=Pointer.new(); game.pointer.setup(game); game.pointer.focused=true; game.pointer.engaged=true
	var c=game.campaign; var base="user://qa-tray-%d.json"%Time.get_ticks_usec()
	cases=Files.paths(base)
	c.model.save_path=base
	h=game.hud
	var desk=game.menu_stage
	var reader=game.campaign_loading.resume_reader()
	if not reader.load_game(source): missing("genuine input save"); return
	if cases.any(func(path):return FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")): quit(2); return
	check(cases[0]==base and Files.paths(cases[2])==cases,"original namespace and every sidecar lead to the same three books")
	h.request_new_campaign(action)
	check(launch_count==1 and h.modal.is_empty(),"no picker or extra click on first entry")
	if not reader.save_game(): missing("seed book");return
	var first=Files.imprint(base)
	var old_event=reader.data.five_day.event
	if reader.data.stage=="home":
		check(Files.scan(game)[0].chapter=="第 %d 天"%int(reader.data.day),"the cover date follows the saved calendar, including after midnight")
	var disk=reader.data.seed
	var broken=cases[2]
	if not reader.save_game(broken+".bak"): missing("seed backup");return
	damage(broken)
	var recover=c.State.new()
	check(recover.load_game(broken) and recover.loaded_backup and recover.data.seed==disk,"truncated primary falls back to the valid copy")
	var safe=Files.imprint(broken)[1]
	recover.data.seed+=3
	check(recover.save_game(broken) and Files.imprint(broken)[1]==safe,"repair save does not overwrite the intact backup with garbage")
	check(reader.load_game(broken) and not reader.loaded_backup and reader.data.seed==disk+3,"next load reads repaired primary")
	var intact=Files.imprint(broken)[0]
	check(reader.save_game(broken) and Files.imprint(broken)[1]==intact,"ordinary rotation resumes after repair")
	damage(broken);damage(broken+".bak")
	Menu.sync_resume(desk)
	await create_timer(.53).timeout
	await click(desk.buttons.new); await create_timer(.65).timeout
	var tray=h.modal_controls
	if not is_instance_valid(tray) or h.modal!=h.CAMPAIGN_OVERWRITE:missing("menu opens physical files");return
	check(tray.index==1 and tray.back.has_focus() and "启用" in tray.take.text,"empty second book suggested, cancel focused")
	check(tray.cards[0].record.ready and not tray.cards[2].record.ready and tray.cards[2].record.used,"damaged book isn't described as blank")
	check(tray.cards[0].record.beat==reader.FiveDay.field_title(reader.data),"document face follows actual chapter")
	await shot("open")
	await click(tray.cards[0]); await create_timer(.21).timeout
	check("覆盖" in tray.take.text and launch_count==1,"a single click cannot erase")
	await shot("replace")
	await tap(KEY_ESCAPE)
	check(h.modal.is_empty() and c.model.save_path==base and Files.imprint(base)==first,"cancel preserves path and every byte")
	h.request_new_campaign(action); await frames()
	tray=h.modal_controls
	var other=c.State.new(); other.begin_five_day(1704)
	if not other.save_game(cases[1]+".bak"): missing("simulate a concurrent save"); return
	await click(tray.take); await frames()
	check(tray.changed and tray.take.disabled and launch_count==1,"stale blank cannot overwrite a new copy")
	await click(tray.back)
	Menu.sync_resume(desk)
	await click(desk.buttons["continue"]); await create_timer(.63).timeout
	tray=h.modal_controls
	if not is_instance_valid(tray) or not tray.resume: missing("desk Continue must offer both playable volumes");return
	check(tray.cards[2].disabled and tray.cards[1].record.backup,"unreadable disabled; recovered volume marked")
	await click(tray.cards[1]); await create_timer(.2).timeout
	check("备份" in tray.take.text and "02" in tray.take.text,"real action and slot number")
	await shot("copy")
	if "--read-copy" in OS.get_cmdline_user_args():
		await click(tray.take)
		await wait_ready()
		check(c.active and c.model.data.get("seed")==1704 and c.model.save_path==cases[1] and c.public.five_day.event=="D1-01","live Continue uses a backup in a secondary book")
		await shot("restored")
	else:
		await tap(KEY_ESCAPE)
		var pending=Files.imprint(cases[1])
		game.campaign_loading.select_save_path(cases[1])
		h.request_new_campaign(action)
		await frames()
		tray=h.modal_controls
		check("覆盖" in tray.take.text,"all folders occupied warns about overwrite")
		await click(tray.cards[2])
		await click(tray.take)
		check(c.model.save_path==cases[2] and launch_count==2,"only confirmation selects the indicated book")
		game.campaign_loading.select_save_path(base)
		check(Files.imprint(cases[1])==pending and Files.imprint(base)==first,"inactive histories intact")
		if "--late-new" in OS.get_cmdline_user_args():
			var fresh="user://qa-open-book-%d.json"%Time.get_ticks_usec()
			var vols=Files.paths(fresh)
			c.model.save_path=fresh
			var older=c.State.new(); older.begin_five_day(711)
			if not older.save_game(fresh):missing("separate archive");return
			var receipt=Files.imprint(fresh)
			h.request_new_campaign(game.campaign_loading.begin)
			await frames()
			tray=h.modal_controls
			game.campaign_loading.startup(true)
			while game.campaign_loading.preloading and game.campaign_loading.activation_model==null: await process_frame
			check(game.campaign_loading.activation_model!=null and tray.index==1,"actual street has temporary chapter before confirmation")
			await click(tray.take)
			await wait_ready()
			check(c.active and c.model.save_path==vols[1] and c.public.five_day.event=="D1-01","new entry owns the empty folder after startup handoff")
			check(older.load_game(vols[1]) and Files.imprint(fresh)==receipt,"gameplay autosave writes only to book 02")
			await shot("active")
	check(Files.imprint(base)==first and reader.load_game(base) and reader.data.five_day.event==old_event,"original file still resumes on the same event")
	print("BOOKS_END checks=",checks.size()," failures=",failures.size())
	game.request_quit()

func wait_ready():
	var loader=game.campaign_loading
	var until=Time.get_ticks_msec()+195000
	while (game.phase!="playing" or loader.preloading or loader.busy or loader.foreground_claimed) and Time.get_ticks_msec()<until:
		await process_frame
	await frames(10)
