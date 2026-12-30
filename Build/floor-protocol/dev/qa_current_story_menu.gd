extends "res://dev/qa_phone_task_navigation.gd"
## Start > Read through the real menu; SAFE-07 is an explicitly staged save fixture.
func read_from_desk() -> bool:
	await game.menu_stage.choose("new",game.hud)
	if game.hud.modal!=game.hud.CAMPAIGN_OVERWRITE: return false
	var tray=game.hud.modal_controls
	if not tray.take.text.begins_with("读取") or tray.take.disabled: return false
	tray.take.pressed.emit()
	return await wait_campaign()

func wait_campaign() -> bool:
	var deadline=Time.get_ticks_msec()+180000
	while (not c.active or game.campaign_loading.busy or game.campaign_loading.preloading) and Time.get_ticks_msec()<deadline:
		await process_frame
	return c.active and not game.campaign_loading.busy and not game.campaign_loading.preloading

func finish(menu: bool,started: bool):
	var resumed=false
	var intake=false
	if started:
		game.process_mode=Node.PROCESS_MODE_INHERIT
		c.public=c.model.public_view()
		var seed_value=c.model.data.seed
		var event=c.model.data.five_day.event
		c.remember_members()
		check(c.model.save_game(),"save current opening before menu Continue")
		game.return_menu()
		for i in 4: await process_frame
		check(game.phase=="menu","return to real menu before Continue")
		resumed=await read_from_desk()
		check(resumed and c.public.five_day.event==event and c.model.data.seed==seed_value,"real menu Continue preserves current story and seed")
		if resumed:
			# Only stage this save to verify the shared second-act scene dependency.
			c.model.transition("intake")
			check(c.model.save_game(),"save explicit SAFE-07 scene-loading fixture")
			game.return_menu()
			for i in 4: await process_frame
			intake=await read_from_desk()
			check(intake and c.map_kind=="intake" and c.safe07.enabled(),"real Continue loads SAFE-07 after retired convoy removal")
			check(intake and c.targets.has("register") and c.targets.has("medical") and c.targets.has("meal"),"SAFE-07 registration, medical and meal targets remain")
	FileAccess.open(output.path_join("resume-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"openingContinue":resumed,"intakeFixture":intake,"failures":failures,"scope":"Real menu Start/Continue and production SAFE-07 scene loading from a staged current-format save; no full story or multiplayer replay."},"\t"))
	super.finish(menu,started)
