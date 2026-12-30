extends "res://dev/qa_room_arrival.gd"
## Uses only fresh campaign filenames in the isolated profile. --late-new
## chooses a blank book during the temporary street bind. --read-copy
## asks Start > Read to restore the backup in book 02; --overwrite
## starts fresh in that same isolated slot through both confirmation steps.
const Files=preload("res://scripts/shift_archive.gd")
const Menu=preload("res://scripts/bloodlines_menu.gd")
var h
var cases=[]
var launch_count=0
var last_read=false

func tap(code: Key):
	for down in [true,false]:
		var ev=InputEventKey.new()
		ev.physical_keycode=code; ev.keycode=code; ev.pressed=down
		root.push_input(ev,true)
		await frames(2)

func action(read: bool=false):
	launch_count+=1
	last_read=read

func tray_shot(id: String):
	# Let the cover, keys and opening fade settle even at high frame rates.
	await create_timer(.2).timeout
	await shot(id)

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
	if "--review" in OS.get_cmdline_user_args():
		await walk_review(source,reader,base)
		return
	check(cases[0]==base and Files.paths(cases[2])==cases,"original namespace and every sidecar lead to the same three books")
	h._open_books(action,Files.Mode.CHOOSE)
	check(launch_count==1 and h.modal.is_empty(),"no picker or extra click on first entry")
	if not reader.save_game(): missing("seed book");return
	var first=Files.imprint(base)
	var old_event=reader.data.five_day.event
	if reader.data.stage=="home":
		check(Files.scan(game)[0].chapter=="第 %d 天"%int(reader.data.day),"the cover date follows the saved calendar, including after midnight")
	var disk=reader.data.seed
	var snapshots={}
	var probe=c.State.new()
	probe.save_path=base
	check(probe.load_entry(snapshots) and snapshots.has(base),"entry records a successful decode")
	probe.data.seed+=1
	check(probe.load_entry(snapshots) and probe.data.seed==disk and probe.entry_reads==null,"live edits cannot change a cached save")
	var broken=cases[2]
	if not reader.save_game(broken+".bak"): missing("seed backup");return
	damage(broken)
	var recover=game.campaign_loading.resume_reader()
	check(recover.load_game(broken) and recover.loaded_backup and recover.data.seed==disk,"truncated primary falls back to the valid copy")
	var safe=Files.imprint(broken)[1]
	recover.data.seed+=3
	check(recover.save_game(broken) and Files.imprint(broken)[1]==safe,"repair save does not overwrite the intact backup with garbage")
	check(reader.load_game(broken) and not reader.loaded_backup and reader.data.seed==disk+3,"next load reads repaired primary")
	var intact=Files.imprint(broken)[0]
	check(reader.save_game(broken) and Files.imprint(broken)[1]==intact,"ordinary rotation resumes after repair")
	damage(broken);damage(broken+".bak")
	check(not recover.load_game(broken),"damaged primary and backup cannot reuse the last valid bytes")
	Menu.sync_resume(desk)
	await create_timer(.53).timeout
	await click(desk.buttons.new); await create_timer(.65).timeout
	var tray=h.modal_controls
	if not is_instance_valid(tray) or h.modal!=h.CAMPAIGN_OVERWRITE:missing("menu opens physical files");return
	check(tray.index==0 and tray.take.has_focus() and "读取" in tray.take.text and tray.overwrite.visible,"single readable save offers both actions and defaults to Read")
	check(tray.cards[0].record.ready and not tray.cards[2].record.ready and tray.cards[2].record.used,"damaged book isn't described as blank")
	check(tray.cards[0].record.beat==reader.FiveDay.field_title(reader.data),"document face follows actual chapter")
	await shot("open")
	var ask_rect=tray.overwrite.get_rect()
	await click(tray.overwrite)
	check(tray.confirming and tray.back.has_focus() and "确认覆盖 01" in tray.take.text and Files.imprint(base)==first,"overwrite requires confirmation and defaults to Cancel")
	check(tray.back.get_rect().encloses(ask_rect) and not tray.take.get_rect().intersects(ask_rect),"a second click anywhere on the old overwrite key lands on Cancel")
	await tray_shot("replace")
	await tap(KEY_ESCAPE)
	check(not tray.confirming and tray.overwrite.visible and "读取" in tray.take.text,"Escape cancels only the pending overwrite")
	await click(tray.overwrite)
	await click(tray.cards[2])
	check(not tray.confirming and tray.take.disabled and tray.overwrite.visible,"changing books disarms confirmation; damaged book can only be replaced")
	check(tray.take.focus_mode==Control.FOCUS_NONE,"unreadable action is skipped by keyboard navigation")
	await tray_shot("unreadable")
	await click(tray.cards[1])
	check(not tray.take.disabled and tray.take.focus_mode==Control.FOCUS_ALL and "启用 02" in tray.take.text and not tray.overwrite.visible,"blank volume restores keyboard access to a new investigation")
	await tray_shot("blank")
	await tap(KEY_ESCAPE)
	check(h.modal.is_empty() and c.model.save_path==base and Files.imprint(base)==first,"cancel preserves path and every byte")
	h._open_books(action,Files.Mode.CHOOSE); await frames()
	tray=h.modal_controls
	await click(tray.cards[1])
	var other=c.State.new(); other.begin_five_day(1704)
	if not other.save_game(cases[1]+".bak"): missing("simulate a concurrent save"); return
	await click(tray.take); await frames()
	check(tray.changed and tray.take.disabled and launch_count==1,"stale blank cannot overwrite a new copy")
	await click(tray.back)
	Menu.sync_resume(desk)
	await click(desk.buttons.new); await create_timer(.63).timeout
	tray=h.modal_controls
	if not is_instance_valid(tray) or tray.mode!=Files.Mode.CHOOSE: missing("Start offers both playable volumes");return
	check(tray.cards[1].record.backup and tray.cards[tray.index].record==Files.latest(Files.scan(game),base),"most recent readable book suggested, including a backup")
	await click(tray.cards[1])
	check("备份" in tray.take.text and "02" in tray.take.text,"real action and slot number")
	await tray_shot("copy")
	if "--read-copy" in OS.get_cmdline_user_args():
		await click(tray.take)
		await wait_ready()
		check(c.active and c.model.data.get("seed")==1704 and c.model.save_path==cases[1] and c.public.five_day.event=="D1-01","live Continue uses a backup in a secondary book")
		await shot("restored")
	elif "--overwrite" in OS.get_cmdline_user_args():
		await click(tray.overwrite)
		await click(tray.take)
		await wait_ready()
		check(c.active and c.model.save_path==cases[1] and c.public.five_day.event=="D1-01","confirmed overwrite opens the first day in book 02")
		check(other.load_game(cases[1]) and not other.loaded_backup and other.data.seed!=1704 and other.data.seed==c.model.data.seed,"book 02 now holds the new campaign rather than the old backup")
		await shot("restarted")
	else:
		await tap(KEY_ESCAPE)
		var pending=Files.imprint(cases[1])
		h.request_resume_campaign(); await frames()
		tray=h.modal_controls
		check(tray.cards[2].disabled and not tray.overwrite.visible,"read-only picker cannot replace damaged books")
		await tray_shot("read-only")
		await tap(KEY_ESCAPE)
		game.campaign_loading.select_save_path(cases[1])
		h.request_new_campaign(action)
		await frames()
		tray=h.modal_controls
		check("覆盖" in tray.take.text and not tray.overwrite.visible,"new-only picker warns when all folders are occupied")
		await tap(KEY_ESCAPE)
		h._open_books(action,Files.Mode.CHOOSE); await frames()
		tray=h.modal_controls
		await click(tray.cards[2])
		await click(tray.overwrite)
		check(launch_count==1 and c.model.save_path==cases[1] and "确认覆盖 03" in tray.take.text,"requesting overwrite does not switch the active book")
		await click(tray.take)
		check(c.model.save_path==cases[2] and launch_count==2 and not last_read,"only confirmation starts fresh in the indicated book")
		game.campaign_loading.select_save_path(base)
		check(Files.imprint(cases[1])==pending and Files.imprint(base)==first,"inactive histories intact")
		h._open_books(action,Files.Mode.CHOOSE); await frames()
		tray=h.modal_controls
		await click(tray.cards[1])
		await click(tray.overwrite)
		if not other.save_game(cases[1]): missing("simulate an edit before final confirmation"); return
		await click(tray.take)
		check(tray.changed and tray.take.disabled and not tray.overwrite.visible and c.model.save_path==base and launch_count==2,"a changed volume cannot be replaced")
		await click(tray.back)
		if "--late-new" in OS.get_cmdline_user_args():
			var fresh="user://qa-open-book-%d.json"%Time.get_ticks_usec()
			var vols=Files.paths(fresh)
			c.model.save_path=fresh
			var older=c.State.new(); older.begin_five_day(711)
			if not older.save_game(fresh):missing("separate archive");return
			var receipt=Files.imprint(fresh)
			h.request_campaign()
			await frames()
			tray=h.modal_controls
			await click(tray.cards[1])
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

func walk_review(source: String,reader,base: String):
	# Same isolated profile as the other tray walks. Only copy the chosen
	# source and its leaves; never point the live model at a supplied path.
	if reader.data.stage!="complete" or not reader.save_game(base):
		missing("requires a real completed save")
		return
	for mark in ["night","route","desk","platform"]:
		var src=reader.Review.location(source,mark)
		var dest=reader.Review.location(base,mark)
		if not FileAccess.file_exists(src): continue
		if FileAccess.file_exists(dest) or not reader.Review.Leaf.new(dest,{},PackedByteArray()).stage(dest,FileAccess.get_file_as_bytes(src)):
			missing("cannot isolate real leaves"); return
	var pristine=Files.imprint(base)
	var desk=game.menu_stage
	Menu.sync_resume(desk)
	check(is_instance_valid(desk.desk.supplement) and desk.desk.supplement.visible,"blue companion volume on ledger")
	h._open_books(action,Files.Mode.CHOOSE)
	await frames()
	var tray=h.modal_controls
	await click(tray.ribbon)
	var folio=tray.folio
	if not is_instance_valid(folio) or folio.chosen<0 or folio.stamps.is_empty():
		missing("requires at least one real sheet and a closed-door ticket")
		return
	await create_timer(1.9).timeout
	await shot("review")
	var ticket=folio.ticket_buttons.filter(func(b):return b.visible)[0]
	await click(ticket)
	check(folio.projecting() and not launch_count,"a stub plays the original ending, not a chapter")
	if folio.projecting(): folio.film.close()
	await frames()
	check(ticket.has_focus() and Files.imprint(base)==pristine,"projection returns to the same ticket without writing the case")
	await tap(KEY_ESCAPE)
	check(h.modal==h.CAMPAIGN_OVERWRITE and tray.ribbon.has_focus(),"first Escape closes the book only")
	await tray_shot("review-key")
	await click(tray.ribbon)
	folio=tray.folio
	await click(folio.enter)
	check(launch_count==1 and last_read and game.campaign.model.save_path==base+Files.COPY,"continue binds the independent writable path")
	h._open_books(action,Files.Mode.READ_ONLY); await frames()
	tray=h.modal_controls
	await click(tray.ribbon); folio=tray.folio
	var pending=Files.imprint(base+Files.COPY)
	await click(folio.enter)
	check(folio.pending and folio.keep.has_focus(),"repeated Enter cannot overwrite the unfinished review")
	await tap(KEY_ESCAPE)
	check(not folio.pending and folio.resume_copy.visible and Files.imprint(base+Files.COPY)==pending,"Escape disarms replacement without closing the book")
	await click(folio.resume_copy)
	check(launch_count==2 and last_read and Files.imprint(base)==pristine,"resume leaves the signed volume intact")
	print("REVIEW_TRAY checks=",checks.size()," failures=",failures.size())
	game.request_quit()
