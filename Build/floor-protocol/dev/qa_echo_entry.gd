extends SceneTree

const Tape=preload("res://scripts/campaign/night_line.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var output=OS.get_environment("ECHO_RUN")
var game
func _initialize(): call_deferred("run")

func snap(key: String):
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	frame.save_jpg(output.path_join(key+".jpg"),.94)
	print("FRAME ",key," ",Time.get_ticks_msec())

func run():
	if output.is_empty() or OS.get_environment("APPDATA")!=output+"/profile" or OS.get_environment("LOCALAPPDATA")!=output+"/local" or not "--development" in OS.get_cmdline_user_args():
		push_error("Use an isolated ECHO_RUN profile.")
		quit(1); return
	root.unfocusable=true
	var startup=load("res://scenes/startup.tscn").instantiate()
	root.add_child(startup); current_scene=startup
	game=await startup.completed
	# Exercise menu navigation in an unfocusable render target. Never grab
	# the user's mouse to simulate focus during a screenshot run.
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.setup(game)
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720)
	await create_timer(1.25).timeout
	await snap("menu")
	if not game.menu_stage.room_interactive(): push_error("menu was not interactive"); game.request_quit(); return
	game.menu_stage.buttons.new.pressed.emit()
	var probe=0
	var deadline=Time.get_ticks_msec()+420000
	while (not game.campaign or not game.campaign.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline:
		await process_frame
		if Time.get_ticks_msec()>probe:
			probe=Time.get_ticks_msec()+10000
			print("STAGE ",probe," ",game.phase," preload=",game.campaign_loading.preloading," busy=",game.campaign_loading.busy," ",game.campaign_loading.caption.text," ",game.campaign_loading.progress.value," ",game.hud.modal)
	var c=game.campaign
	if not c or not c.active: push_error("new game timed out"); game.request_quit(); return
	await create_timer(1.1).timeout
	await snap("entry")
	print("OPEN ",c.public.five_day.event," ",c.handbook.page," ",game.phase)
	c.close_panel()
	await snap("home")
	c.handbook.phone.open("inventory")
	await snap("inventory")
	c.close_panel()
	var phone=c.handbook.phone
	phone.open("home")
	await snap("phone")
	for i in 4:
		await create_timer(.75).timeout
		var guide=c.five_day.phone_intro.overlay
		if not is_instance_valid(guide) or not is_instance_valid(guide.target) or not guide.target is Button: break
		print("GUIDE ",guide.target.name, " ",guide.target.text)
		guide.target.pressed.emit()
		await create_timer(.55).timeout
		await snap("guide"+str(i))
	print("FIVE_DAY ",c.public.five_day.done," CREDIT ",c.social.cents())
	if not c.public.five_day.done.get("repair_sms",false) or c.social.cents()!=900: push_error("first repair request was not paid exactly once")
	c.close_panel()
	# Inject only the already-verified SMS for this UI check. The host still
	# owns the restore transaction, profile, persistence and duplicate check.
	Rules.apply_effects(c.model,"D1-02","sms",{})
	c.public=c.model.public_view()
	var battery=c.phone_power.ensure(1)
	phone.open("records")
	phone.apps.line_page.choose(phone.apps,"parcel")
	await snap("line")
	var track=Tape.channel(c.public.five_day,"parcel")
	var choice=c.panel_body.find_child("LineTrack"+track,true,false)
	if not choice: push_error("no recorder in records"); game.request_quit(); return
	choice.pressed.emit()
	await snap("confirm")
	if is_instance_valid(c.services.notifications.toast): push_error("preview covers evidence tabs")
	var before=battery.level
	var save=c.panel_body.find_child("LineConfirm",true,false)
	if not save: push_error("missing archive confirmation"); game.request_quit(); return
	save.pressed.emit()
	if not c.model.has_fact("line_parcel"): push_error("host did not save archive")
	c.request("five_line","parcel:"+track,"phone")
	print("RECORDER ",c.public.five_day.get("night_line",{})," COST ",before-battery.level)
	if not is_equal_approx(float(before)-float(battery.level),3.0): push_error("duplicate phone debit or missing debit")
	await create_timer(.65).timeout
	await snap("recovered")
	c.close_panel()
	await fixture_views(c,phone)
	game.request_quit()

# Isolated presentation fixtures, separate from the uninterrupted route.
func fixture_views(c,phone):
	var view=c.public.duplicate(true)
	view.five_day.event="D4-02"
	view.five_day.world.preparation={"stock_received":true,"alarm_energy":74.0}
	c.public=view
	phone.open("map")
	await process_frame
	var locate=c.panel_body.find_child("MapLocate",true,false)
	if locate: locate.pressed.emit()
	await snap("map")
	c.close_panel()
	view.five_day.event="D1-04"
	view.five_day.done={"incoming":true}
	view.five_day.world.community_call={"phase":"await_callback","incident":"0417","owner":1}
	c.public=view
	phone.apps.records_tab="回拨与资料"
	phone.open("records")
	await snap("callback")
	c.close_panel()
	c.public=c.model.public_view()
	var physical=preload("res://scripts/campaign/physical_items.gd")
	physical.effect(c.five_day,"D2-03","power",1)
	c.public=c.model.public_view()
	var receipt=c.item_intro
	var items=[]
	for key in physical.GRANTS["D2-03/power"]: items.append({"key":key,"count":physical.GRANTS["D2-03/power"][key],"cargo":"","caption_id":0})
	receipt.current=items[0].duplicate()
	receipt.current.entries=items
	receipt.selected_key="portable_power"
	receipt.build()
	await snap("receipt")
	if receipt.receipt_dismiss.text!="收进背包" or receipt.equip.disabled: push_error("unusable item receipt")
	receipt.receipt_dismiss.pressed.emit()
	await process_frame
	game.local_player.inventory.equipped="alley_module"
	physical.effect(c.five_day,"D2-04","module",1)
	if game.local_player.inventory.equipped!="none": push_error("installed module remained in hand")
	c.public=c.model.public_view()
	phone.open("settings")
	phone.settings.navigate("security")
	await snap("security")
	phone.lock.enroll()
	await process_frame
	phone.lock.edit_pin("261410")
	await process_frame
	if not phone.lock.configured: push_error("opt-in setup unavailable"); return
	phone.lock.skip_face()
	c.close_panel()
	phone.open("home")
	if c.handbook.page!="lock": push_error("enrolled device did not lock"); return
	phone.lock.edit_pin("681023")
	if phone.lock.unlocked: push_error("incorrect PIN accepted")
	phone.lock.edit_pin("261410")
	if not phone.lock.unlocked: push_error("correct PIN refused")
	print("SECURITY optional setup, relock, rejection, unlock")
	c.close_panel()
	await plate_view(c)
	await reading_route(c)
	Rules.enter(c.model,"D5-05")
	c.five_day.refuge_radio.initialize()
	c.model.data.five_day.correction_published=true
	c.five_day.refuge_radio.receipt(1).correction=11
	c.public=c.model.public_view()
	c.five_day.refuge_radio.open("correction")
	await snap("receiver")
	c.close_panel()
	var sample=c.State.new()
	sample.begin(261212)
	sample.data.stage="complete"; sample.data.route="elevator"
	sample.data.outcome="末班车驶离站台。所有乘客均已完成交接。"
	sample.data.facility_closeout={"registered_aboard":2,"transfer_aboard":1,"train_checks":3,"signature_refused":1,"facility_seconds":842,"supplies_used":3,"trains_declined":1,"grade":"A / 可靠员工"}
	sample.data.five_day.branches.donation="donate"
	sample.fact("line_brake","07 回线","接通")
	sample.fact("line_receipt","SAFE-07","夏禾")
	c.apply_completed_result(sample.data)
	c.ui.hide(); game.phase="result"; game.hud.canvas.show(); game.hud.show_result()
	await snap("closeout")
	if is_instance_valid(game.hud.closeout_more):
		game.hud.closeout_more.pressed.emit()
		await snap("expanded")

# Exercise the alternative solo route with real page actions; advance only
# the host's reading clock, never the receipts or the programme state.
func reading_route(c):
	var tv=c.five_day.tv
	Rules.enter(c.model,"D5-01")
	tv.initialize("D5-01"); c.public=c.model.public_view()
	c.update_stage()
	tv.cinema.start()
	await snap("air")
	var event=InputEventKey.new(); event.keycode=KEY_R; event.pressed=true
	if not tv.cinema.input(event) or not tv.record_complete_view: push_error("R did not switch to the tuner"); return
	tv.request(1,"end_reading","")
	if tv.state().finished: push_error("unread film was skipped")
	await snap("reading")
	var deck=tv.tuner
	deck.more.pressed.emit(); await snap("tuning")
	if deck.available!=0 or not tv.record_next.disabled or tv.reading or not deck.presets[0].disabled:
		push_error("unbroadcast segment granted in aired-only view"); return
	deck.more.pressed.emit()
	if not deck.chain.visible or not deck.missed.visible: push_error("missing gap controls"); return
	deck.missed.pressed.emit()
	if deck.segment!=1 or not tv.receipt(1).seen.is_empty(): push_error("jumping presets granted a receipt"); return
	deck.presets[0].pressed.emit()
	deck.chain.pressed.emit()
	var deadline=Time.get_ticks_msec()+20000
	while deck.segment==0 and Time.get_ticks_msec()<deadline:
		await process_frame
	if not deck.continuous or deck.segment!=1 or not deck.playing or 1 not in tv.receipt(1).seen:
		push_error("did not play the missing recording through the next unconfirmed segment"); return
	await snap("listening")
	deck.chain.pressed.emit()
	if deck.playing or deck.continuous: push_error("continuous replay did not stop"); return
	print("TUNER preview, limits, next missing segment and continuous playback")
	deck.presets[0].pressed.emit()
	for idx in tv.programme_shots().size():
		var shot=tv.programme_shots()[idx]
		for t in 120:
			if int(shot.id) in tv.receipt(1).seen: break
			tv.request(1,"pulse",""); c.model.data.total_time+=.25; tv.tick(.25)
		c.public=c.model.public_view()
		tv.update_record_controls(tv.state(),tv.programme_shots())
		if idx<tv.programme_shots().size()-1:
			tv.record_next.pressed.emit(); await process_frame
	await snap("allread")
	if not is_instance_valid(tv.record_finish) or not tv.record_finish.is_visible_in_tree(): push_error("reader cannot finish"); return
	var elapsed=tv.state().elapsed; var pages_seen=tv.receipt(1).seen.size()
	tv.record_finish.pressed.emit()
	if not c.model.has_fact("five_tv_baseline") or not c.model.data.five_day.done.has("broadcast"): push_error("missing baseline receipt")
	print("BROADCAST ",pages_seen," sections, before finish ",elapsed,", received ",c.model.has_fact("five_tv_baseline"))
	c.close_panel()

func plate_view(c):
	var repair=c.five_day.underground.repair
	var at=repair.plate.global_position
	var eye=Camera3D.new()
	c.map.add_child(eye)
	eye.environment=c.environment; eye.fov=71
	eye.global_position=at+Vector3(.18,.14,-.42); eye.look_at(at); eye.current=true
	await snap("bench")
	c.game.local_player.camera.current=true; eye.queue_free()
