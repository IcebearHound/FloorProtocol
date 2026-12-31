extends "res://dev/qa_registry_duty.gd"
## Real menu props, fourth beats, focus and the pause stack. Use an empty
## APPDATA/LOCALAPPDATA and FLOOR_PROTOCOL_QA_DIR. Never touch a player book.
func run():
	if OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")!="1" or "--development" not in OS.get_cmdline_user_args() or FileAccess.file_exists("user://night-stamps-dev.json"):
		quit(2); return
	await open_office()
	var layer=game.hud.achievements
	var ledger=layer.ledger
	await click(stage.buttons.achievements)
	await frames(20)
	var album=layer.album
	if not is_instance_valid(album): push_error("album not opened"); quit(1); return
	check(album.visible and game.hud.modal=="achievements","room covered")
	check(not album.rows[5].visible and album.selected()=="cup","only five records on the first page")
	await key(KEY_UP)
	check(album.selected()=="pizza","up wraps to the last visible stamp")
	await key(KEY_DOWN)
	check(album.selected()=="cup","down wraps to the first stamp")
	await shot("fresh")
	await key(KEY_DOWN)
	check(album.row==1 and album.label("signature")=="封存 · 值班簿","sealed before signing")
	await click(album.tabs[1])
	check(album.page==1 and rain_beats.is_empty(),"tab does not strike the glass")
	check(album.rows[5].visible and album.selected()=="line","all six records available on the second page")
	await key(KEY_LEFT)
	await key(KEY_LEFT)
	await key(KEY_UP)
	check(album.selected()=="outpace" and not album.picture,"wrap to the final sealed record without its art")
	await key(KEY_LEFT); await key(KEY_UP)
	check(album.selected()=="passage" and not album.picture,"the original sixth page still ends with a sealed passage")
	await click(album.tabs[3]); await key(KEY_UP)
	check(album.selected()=="home","original fourth page still ends with the handover")
	await click(album.tabs[1])
	await shot("hint")
	await key(KEY_ESCAPE)
	check(game.hud.modal.is_empty() and stage.navigation.panel.is_visible_in_tree(),"back to rail")
	for i in 3:
		await key(KEY_E); await settle(.18)
	await settle(2.4)
	check(ledger.replies==2 and not ledger.unlocked.has("echo"),"one rain window cannot count twice")
	await key(KEY_V); await settle(.7)
	for i in 3:
		await tap(leaf(Vector2(.45,.52))); await settle(.19)
	await settle(2.6)
	check(ledger.unlocked.has("echo") and layer.receipt.visible,"two complete phrases, one receipt")
	await shot("toast")
	await click(stage.buttons.lamp); await settle(.55)
	await click(stage.buttons.pen); await settle(.6)
	check(ledger.unlocked.has("signature"),"dark signature from the real pen")
	await key(KEY_ESCAPE); await settle(.6)
	root.size=Vector2i(1280,720); await frames(8)
	await click(stage.buttons.achievements); await frames(20)
	album=layer.album
	check(album.visible and album.row==1 and album.label("signature")=="摸黑代签","newest mark at 720p")
	await shot("signed")
	await click(album.print_key)
	check(album.enlarged and album.picture!=null,"inspect the signed illustration")
	await shot("signed-print")
	await key(KEY_ESCAPE)
	check(not album.enlarged and album.selected()=="signature" and album.visible,"Esc returns from art to the same page")
	await click(album.rows[2])
	await shot("echo")
	await click(album.back); await frames()
	check(game.hud.modal=="" and not is_instance_valid(layer.album),"native return button")
	check(layer.queue.is_empty() and not layer.receipt.visible,"no stale receipt after reading both stamps")
	game.hud.show_menu()
	await frames(5)
	ledger.desk("cup",true)
	check(ledger.cups==1,"old menu subscriptions released")
	if "--field" in OS.get_cmdline_user_args():
		await game.campaign_loading.begin(false)
		var c=game.campaign
		await create_timer(.8).timeout
		# The real task effect and the authoritative public projection. The
		# pause panel must not be required to collect the evidence.
		c.State.FiveDay.apply_effects(c.model,"D1-01","callback",{"id":1})
		c.sync_state()
		await create_timer(.45).timeout
		check(ledger.unlocked.has("callback") and layer.queue==["callback"] and layer.receipt.visible,"in-world receipt")
		await shot("field-receipt")
		await key(KEY_ESCAPE); await frames(12)
		var button=c.panel_body.find_child("PauseAchievements",true,false)
		if is_instance_valid(button):
			await shot("pause")
			await click(button); await frames(16)
			album=layer.album
			if is_instance_valid(album):
				check(album.page==2 and album.selected()=="callback" and not album.answered,"fresh callback form")
				await create_timer(7.2).timeout
				await shot("operator")
				check(album.answered and game.display_name in album.accessibility_name,"callback form answers only after waiting")
				await key(KEY_Q)
				check(not album.answered and game.display_name not in album.accessibility_name,"turning the page breaks the call")
				check(album.page==1 and c.paused and c.panel_body.find_child("WatchBreak",true,false).is_visible_in_tree(),"album keeps the same pause tab")
				await shot("field")
				await key(KEY_ESCAPE); await frames()
				check(c.paused and c.modal_key=="pause" and game.ui_block,"one Esc back to pause")
				await key(KEY_ESCAPE); await frames()
				check(not c.paused and not game.ui_block,"second Esc back to field")
			else: check(false,"achievement button opened on pause")
		else: check(false,"pause action present")
	print("ACHIEVEMENT_ALBUM ",checks.size()," checks; failures=",failures)
	game.request_quit()
