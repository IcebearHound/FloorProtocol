extends "res://dev/qa_maintenance.gd"
## Load a real, completed QA save through Continue; never complete a facility
## by modifying its stage. Optional historic outcomes below are in memory only.
func run():
	root.unfocusable=true
	dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	var source=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_FILE")
	if dir.is_empty() or source.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	game=preload("res://dev/qa_isolated_game.gd").new(); game.name="FloorProtocol"
	game.qa_settings_path="user://qa-carriage.cfg"; root.add_child(game)
	await process_frame; await process_frame
	c=game.campaign; game.reconnect_token="qa-five-day-continuous-v6".sha256_text()
	if not c.model.load_game(source) or c.model.data.stage!="complete":
		push_error("Supply a QA completed save"); quit(2); return
	c.model.save_path="user://qa-carriage.json"
	if not c.model.save_game(): quit(2); return
	for probe in [rail,floor_test]:
		probe.game=game; probe.output_dir=dir; root.add_child(probe)
	var before=FileAccess.get_file_as_string(c.model.save_path)
	check(not await game.campaign_loading.startup(),"menu leaves completed save cold")
	var started=Time.get_ticks_msec()
	await game.campaign_loading.begin(true)
	print("CONTINUE_MS ",Time.get_ticks_msec()-started)
	check(not game.campaign_loading.scene_preparation_started and game.players.is_empty(),"no residential preparation or extra shift")
	game.pointer=TestPointer.new(); game.pointer.game=game; game.pointer.focused=true
	await process_frame
	await drill()
	check(before==FileAccess.get_file_as_string(c.model.save_path),"read-only return")
	if "--check-new" in OS.get_cmdline_user_args(): await start_over()
	print("CARRIAGE ",floor_test.checks.size()," checks; ",floor_test.failed," failures")
	game.request_quit()

func snap(tag: String):
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(tag+".png"))

func drill():
	var h=game.hud
	if not check(game.phase=="result" and h.carriage!=null,"Continue reaches the last carriage"): return
	await enter_carriage()
	var stage=h.carriage.set_piece
	var kind=preload("res://scripts/campaign/night_line.gd").keepsake(c.model.data)
	if kind.is_empty(): kind="bowl" if c.model.has_fact("morning_bowl") else "stub"
	if not check(stage.kind==kind and is_instance_valid(h.carriage.target),"completed receipt selects "+kind): return
	var frozen=c.model.data.facility_closeout.duplicate(true)
	await create_timer(.42).timeout
	await snap("arrival")
	await tap(KEY_E)
	check(not stage.examining,"E does not inspect a clickable object")
	await click(h.carriage.target)
	await create_timer(.94).timeout
	check(stage.examining and stage.lean==1.,"Click reveals the other side")
	if stage.echo: await create_timer(3.4).timeout
	await snap("turn")
	await tap(KEY_DOWN); await tap(KEY_DOWN)
	check(h.closeout_more.has_focus(),"keyboard goes from keepsake to details")
	await tap(KEY_ENTER)
	check(h.closeout_expanded and not h.carriage.target.visible,"metrics requested, prop inactive")
	await tap(KEY_E)
	check(stage.examining,"no click through details")
	await snap("details")
	await tap(KEY_ESCAPE)
	check(not h.closeout_expanded and h.closeout_more.has_focus(),"Esc restores details focus")
	await click(h.closeout_more)
	check(h.closeout_expanded,"mouse opens details")
	await click(h.closeout_more)
	await tap(KEY_ESCAPE)
	await create_timer(.87).timeout
	check(not stage.examining and stage.lean==0.,"Esc lowers the keepsake")
	await click(h.carriage.target)
	check(stage.examining,"click on original object picks it up")
	var restart=h.menu_controls.get_node("NewCampaignFromResult")
	await click(restart)
	check(h.modal==h.CAMPAIGN_OVERWRITE and not h.menu_controls.visible,"new campaign still needs confirmation")
	await tap(KEY_E); await tap(KEY_ESCAPE)
	check(h.modal.is_empty() and stage.examining and restart.has_focus(),"cancel returns to the object and preserves focus")
	var saved=c.State.new()
	check(saved.load_game(c.model.save_path) and saved.data.stage=="complete" and saved.data.facility_closeout==frozen,"still the same completed shift")
	if "--check-legacy" in OS.get_cmdline_user_args():
		await legacy()
	var previous=h.carriage.set_piece
	var back=h.menu_controls.get_children().filter(func(b):return b is Button and b.text=="返回主菜单")[0]
	await click(back)
	await process_frame
	check(game.phase=="menu" and not is_instance_valid(previous) and h.carriage==null,"menu releases the last carriage")

func start_over():
	# Only the isolated copy may be replaced.
	if c.model.save_path!="user://qa-carriage.json": quit(2); return
	await game.campaign_loading.begin(true)
	await process_frame; await process_frame
	await enter_carriage()
	await click(game.hud.menu_controls.get_node("NewCampaignFromResult"))
	var books=game.hud.modal_controls
	if not check(books.cards[0].record.ready and books.index==1,"completed first book preserved by default"): return
	await click(books.cards[0])
	if not check(books.index==0 and books.take.text.begins_with("覆盖"),"only the selected fixture will be replaced"): return
	await click(books.get_node("ConfirmCampaignOverwrite"))
	while game.campaign_loading.busy or game.campaign_loading.foreground_claimed or game.campaign_loading.preloading: await process_frame
	await process_frame; await process_frame
	check(game.phase=="playing" and c.active and c.public.stage=="home" and game.hud.carriage==null,"confirmed restart enters the street campaign")
	await snap("new")

func legacy():
	var h=game.hud
	for kind in ["seam","window","voicemail","office","stub","bowl",""]:
		var sample=c.State.new(); sample.begin(261212)
		sample.data.stage="complete"; sample.data.route="elevator"
		sample.data.outcome="末班车驶离站台。所有乘客均已完成交接。"
		var f=sample.data.five_day
		if kind in ["stub","bowl"]: sample.fact("morning_"+kind,"SAFE-07","早餐")
		elif not kind.is_empty(): sample.fact("line_receipt","SAFE-07","夏禾")
		if kind in ["seam","window"]: sample.fact("line_brake","07 回线","接通")
		if kind=="seam": f.branches.donation="donate"
		if kind=="office":
			sample.fact("line_parcel","101","值班室")
			f.night_line={"parcel":preload("res://scripts/campaign/night_line.gd").channel(f,"parcel")}
		c.apply_completed_result(sample.data); h.show_result()
		await process_frame; await process_frame
		await enter_carriage()
		check(h.carriage.set_piece.kind==kind,"prior ending: "+kind)
		if not kind.is_empty():
			await click(h.carriage.target)
			await create_timer(.96).timeout
			var wrap=h.carriage.set_piece
			check(wrap.examining and wrap.lean>=.99,"prior prop turns: "+kind)
			if kind=="seam":
				check(wrap.other.visible and wrap.hem.rotation.x<-.65 and is_instance_valid(wrap.prop.find_child("ReturnedLinen",true,false)),"a loose seam releases the note")
			if kind in ["voicemail","office"]:
				var phone=wrap.call
				check(phone.issued and phone.replay.playing and phone.view.size.y>600 and phone.waveform.size()==33 and phone.waveform.min()<.1 and phone.waveform.max()>.9,"a real answering machine: "+kind)
				await snap("wire-"+kind)
				await click(h.closeout_more)
				check(h.closeout_expanded and phone.replay.stream_paused,"the audio waits behind the record")
				await tap(KEY_ESCAPE); await process_frame; await process_frame
				check(not h.closeout_expanded and not phone.replay.stream_paused,"the audio follows the handset")
			if kind in ["office","window"]:
				await create_timer(1.12).timeout
				await snap("glass-"+kind)
				await create_timer(2.62).timeout
				check(wrap.echo.time>=3.65 and wrap.echo.office==(kind=="office"),"correct late reflection: "+kind)
			if wrap.call:
				await create_timer(2.89).timeout
				check(not wrap.call.replay.playing and is_equal_approx(wrap.call.playhead,1.),"answer finishes once")
		else: check(not is_instance_valid(h.carriage.target),"no invented clue for old receipt")
		await snap("prior-"+kind)
