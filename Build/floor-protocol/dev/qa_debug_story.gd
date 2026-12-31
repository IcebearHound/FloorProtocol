extends "res://dev/qa_debug_tools_relay.gd"
## Same isolated development profiles as qa_debug_tools_relay. --debug-solo
## tests phone taps and both entry points; add --debug-all for every mission.
const Jump=preload("res://scripts/campaign/developer_story.gd")
const Plot=preload("res://scripts/campaign/five_day_rules.gd")

func tap_version():
	var row=control("Settings_系统版本号")
	var at=row.get_global_transform_with_canvas()*(row.size*.5)
	var motion=InputEventMouseMotion.new()
	motion.position=at; motion.global_position=at; root.push_input(motion,true)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.position=at; ev.global_position=at; ev.pressed=down; ev.button_index=MOUSE_BUTTON_LEFT
		root.push_input(ev,true)

func pick(item: OptionButton,key):
	for index in item.item_count:
		var option=item.get_item_id(index) if key is int else item.get_item_metadata(index)
		if option==key:
			item.select(index)
			item.item_selected.emit(index)
			return true
	return check(false,"missing option "+str(key))

func owner_route():
	if "--debug-solo" not in OS.get_cmdline_user_args():
		await super.owner_route()
		return
	await game.campaign_loading.begin(false)
	if not await wait_for(ready,"solo game",180.): return
	p=game.local_player
	var phone=c.handbook.phone
	var money=c.social.cents()
	phone.open("home")
	await step(36)
	check(not game.debug_on_home and control("DebugApp")==null,"hidden on a new profile")
	phone.settings.navigate("about")
	await step(12)
	for i in 4: tap_version()
	if not check(not game.debug_on_home and phone.settings.version_taps.interaction_count==4,"four real taps"): return
	phone.settings.version_taps.last_interaction-=1600
	tap_version()
	check(phone.settings.version_taps.interaction_count==1,"slow tap reset")
	phone.open("home")
	check(phone.settings.version_taps.interaction_count==0,"page reset")
	for cycle in 2:
		phone.settings.navigate("about")
		await step(12)
		for i in 5: tap_version()
		await step(12)
		if not check(c.handbook.page=="home" and c.panel_body.find_children("DebugApp","Button",true,false).size()==1,"fifth tap returns to one pinned tile"): return
	await shot("pinned")
	game.debug_on_home=false
	game._load_settings()
	check(game.debug_on_home,"persisted locally")
	if not await press("DebugApp") or not await press("DebugTab传送"): return
	if not check(control("TeleportGo") and not c.panel_body.find_children("*","Button",true,false).any(func(b):return "当前任务" in b.text),"location picker has no duplicate task shortcut"): return
	if not await press("DebugTab任务"): return
	if not check(c.panel_body.find_children("DebugTaskPoint","Button",true,false).size()==1,"one task travel control"): return
	await shot("missions")
	if not await press("DebugSkip") or not await press("DebugCancel"): return
	check(current_endpoint()=="D1-01","cancel does not advance")
	if not await press("DebugSkip") or not await press("DebugConfirm"): return
	if not check(current_endpoint()=="D1-02" and not c.panel.visible and control("DebugConfirm")==null,"skip one mission and retire the outgoing confirmation"): return
	var copy=c.State.new()
	check(copy.load_game(c.model.save_path+".before-jump") and copy.data.five_day.event=="D1-01","recoverable backup")
	if not rejected_projection(): return
	await f10()
	var epoch=c.session_clock_epoch
	c.model.data.flags.fridge_open=true
	if not await press("DebugJump") or not await press("DebugConfirm"): return
	if not check(current_endpoint()=="D1-02" and c.session_clock_epoch>epoch and c.model.flag("fridge_open"),"restart preserves unrelated household state"): return
	await f10()
	if not pick(control("DebugDay"),5) or not pick(control("DebugMission"),"D5-03"): return
	await step(6)
	await shot("selection")
	if not await press("DebugJump"): return
	await shot("confirm")
	if not await press("DebugConfirm"): return
	if not check(current_endpoint()=="D5-03" and Stock.owned(c.public,1).get("blueprint",0)==1,"jump across days with blueprint"): return
	if not check(copy.load_game(c.model.save_path) and not copy.loaded_backup and copy.data.five_day.event=="D5-03","cross-day jump reloads from primary"): return
	var saved=copy.data.five_day
	check(copy.has_fact("five_crew_return") and Plot.Forecourt.crew(saved) in copy.data.evidence.five_crew_return.text,"roll call used this campaign's extension")
	if not check(Plot.Visit.result(saved)==Plot.Visit.HOME and saved.has("visit_line") and Plot.Visit.valid(saved) and not Plot.Visit.listening(copy.data),"completed call reaches Guilan"): return
	check(copy.has_fact("five_visit_line") and copy.data.evidence.five_visit_line.text==Plot.Visit.receipt(saved),"hospital receipt matches the recording")
	check(saved.messages.any(func(note): return note.get("message_id")=="D4-02/sill"),"the following morning includes the recording")
	var broken=saved.duplicate()
	broken.erase("visit_line")
	check(not Plot.valid(broken),"a choice without its recording still fails validation")
	check(not Jump.jump(c,"D1-02","D2-01",c.session_clock_epoch).is_empty() and not Jump.jump(c,"D5-03","bogus",c.session_clock_epoch).is_empty() and current_endpoint()=="D5-03","stale and unknown targets rejected")
	if "--debug-all" in OS.get_cmdline_user_args():
		for mission in Plot.catalog():
			var reason=Jump.jump(c,current_endpoint(),mission,c.session_clock_epoch)
			if not check(reason.is_empty(),"jump "+mission+" "+reason): continue
			await step(5)
			var f=c.public.five_day
			if not check(current_endpoint()==mission and f.history==Plot.catalog().keys().slice(0,Plot.catalog().keys().find(mission)) and not Plot.tasks(c.public).is_empty() and not c.failure,"playable "+mission): return
			check(copy.load_game(c.model.save_path) and not copy.loaded_backup and copy.data.five_day.event==mission,"readback "+mission)
			if mission=="D2-03": check(not copy.has_fact("five_crew_return"),"rewinding to the forecourt clears roll call")
			if mission=="D3-02": check(not f.has("visit_line") and not copy.has_fact("five_visit_line") and Plot.Visit.result(f).is_empty(),"hospital starts before the call")
			if mission=="D4-03":
				if not check(not f.done.has("wake") and c.five_day.interaction.automatic(mission,Plot.find_task(c.public,"wake")),"the nightmare has no manual wake action"): return
				if not await wait_for(func():return c.public.five_day.done.has("wake") and not c.life_view.sleeping,"wake from the actual nightmare without pressing E",50.): return
				check(c.public.five_day.world.intrusion.wake_ready and not c.public.five_day.done.has("record"),"wake stops at the live camera assignment")
				# A save after the old fade can lack the bed receipt.
				c.model.data.five_day.done.erase("wake")
				await step(2)
				check(c.public.five_day.done.has("wake") and not c.life_view.sleeping,"an old awake save needs neither another shot nor a bed press")
			if mission=="D2-04": check(Stock.owned(c.public,1).get("alley_module",0)==1,"alley module")
			if mission=="D4-04":
				check(c.five_day.lure.bedroom(1) and c.five_day.lure.fixed_audible() and not c.five_day.intrusion.members().is_empty(),"intruders at occupied rooms")
				if not await solo_alarm(): return
				if not blackout_retry(): return
			if mission in ["D5-05","D5-06","D5-07","E-01"]: check(c.Layout.in_bathroom(c,p.position) and c.five_day.refuge_radio.powered(c.public),"inside refuge with working radio")
			if mission=="E-02":
				check(c.five_day.evacuation.route.carrying(c.public,1) and Stock.owned(c.public,1).get("medical_record",0)==1,"station custody")
				c.rehouse_player(1,c.five_day.approach("station_receiver"))
				await step(3)
				c.five_day.transact(1,"five_act","E-02/batch","station_receiver")
				check(c.public.five_day.done.has("batch"),"live station check")
		check(c.social.cents()==money,"no replayed personal receipts")
		if not check(Jump.jump(c,"E-02","intake",c.session_clock_epoch).is_empty() and c.public.stage=="intake" and c.public.flags.custody_receipt,"final skip uses reception handoff"): return
		await safe07_route()

func safe07_route():
	if not await wait_for(func():return not game.campaign_loading.busy,"reception ready",60.): return
	c.phone_power.ensure(1).level=0.
	c.public=c.model.public_view()
	await f10()
	if not check(control("DebugTab任务") and control("DebugSkip") and control("DebugTaskPoint") and not control("DebugTaskPoint").disabled,"F10 with a flat handset keeps travel and skip"): return
	if not await press("DebugTaskPoint"): return
	if not check(not c.panel.visible and Jump.current(c)=="intake" and c.developer_tools.teleport.can_return(c) and c.developer_tools.teleport.status.is_empty(),"travel keeps the return point, not a stale message"): return
	await f10()
	var epoch=c.session_clock_epoch
	if not await press("DebugSkip") or not await press("DebugConfirm"): return
	if not check(Jump.current(c)=="medical" and c.model.has_fact("receipt") and not c.model.flag("medical"),"one counter, not the whole intake"): return
	if not check(not Jump.jump(c,"medical","eat",epoch).is_empty(),"stale confirmation rejected"): return
	var copy=c.State.new()
	if not check(copy.load_game(c.model.save_path+".before-jump") and copy.data.stage=="intake" and not copy.flag("register"),"pre-skip wristband is recoverable"): return
	for group in Jump.Safe.SECTIONS:
		for mission in Jump.Safe.SECTIONS[group]:
			var reason=Jump.jump(c,Jump.current(c),mission,c.session_clock_epoch)
			if not check(reason.is_empty(),"SAFE-07 jump "+mission+" "+reason): return
			p=game.local_player
			if not await wait_for(func():return not game.campaign_loading.busy,"ready "+mission,60.): return
			await step(5)
			if not check(Jump.current(c)==mission and not c.failure,"playable "+mission): return
			if not check(copy.load_game(c.model.save_path) and not copy.loaded_backup and copy.data.stage==c.public.stage and copy.data.has("facility_snapshot")!=c.active,"primary readback "+mission): return
			if mission=="exit": check(game.objectives_done(),"archive can leave")
			if mission=="campaign_service": check(c.facility_story.route_ready(),"maintenance can leave")
	await f10()
	if not check(control("DebugSkip").disabled and game.phase=="playing","debug never grants an ending"): return
	if not pick(control("DebugDay"),2) or not pick(control("DebugMission"),"D2-01"): return
	if not await press("DebugJump") or not await press("DebugConfirm"): return
	p=game.local_player
	check(c.active and Jump.current(c)=="D2-01" and not is_instance_valid(c.facility_story),"return to residential play")
	check(copy.load_game(c.model.save_path+".before-jump") and copy.data.has("facility_snapshot"),"platform remains recoverable")

func rejected_projection() -> bool:
	# The new day inherits shared supplies. A bad inherited count is not a
	# missing mission prerequisite and cannot displace either recovery file.
	c.model.finish_hand()
	var path=c.model.save_path
	var primary=FileAccess.get_file_as_bytes(path)
	var backup=FileAccess.get_file_as_bytes(path+".before-jump")
	var epoch=c.session_clock_epoch
	var food=c.model.data.supplies.food
	c.model.data.supplies.food=-1
	var reason=Jump.jump(c,current_endpoint(),"D5-03",epoch)
	c.model.data.supplies.food=food
	return check("当前进度" in reason and current_endpoint()=="D1-02" and epoch==c.session_clock_epoch and primary==FileAccess.get_file_as_bytes(path) and backup==FileAccess.get_file_as_bytes(path+".before-jump"),"invalid source rejected before boot or backup rotation")

func blackout_retry() -> bool:
	var epoch=c.session_clock_epoch
	var prep=c.model.data.five_day.world.preparation
	var original=c.model.data.checkpoint.five_day.world.preparation.alarm_energy
	var phone_level=c.model.data.checkpoint.phone_profiles[c.member_tokens[1]].level
	prep.alarm_energy=0.
	c.five_day.lure.reset_attempt("none")
	var handset=c.phone_power.ensure(1)
	handset.level=0.
	c.public=c.model.public_view()
	c.open_panel("pause")
	c.paused=false
	if not check(not c.retry_night_watch().is_empty() and c.session_clock_epoch==epoch,"an open menu alone cannot rewind a live world"): return false
	c.paused=true
	c.request("retry")
	if not check(c.session_clock_epoch==epoch,"the failure shortcut is not a voluntary rollback"): return false
	var slot=c.model.data.checkpoint
	var previous=slot.supplies
	slot.erase("supplies")
	if not check(not c.retry_night_watch().is_empty() and c.session_clock_epoch==epoch and c.paused and c.panel.visible,"malformed checkpoint preserves the paused scene"): return false
	slot.supplies=previous
	if not check(c.retry_night_watch().is_empty() and c.session_clock_epoch==epoch+1 and not c.paused and not c.panel.visible,"one accepted host retry uses one fresh session"): return false
	var f=c.public.five_day
	return check(c.five_day.lure.bedroom(1) and f.event=="D4-04" and not f.done.has("fixed") and f.world.preparation.alarm_energy==original and c.phone_power.level()==phone_level,"retry restores the bedroom, phone and alarm without inventing a sighting")

func solo_alarm() -> bool:
	var book=c.handbook
	book.tracked_place="five_fixed_alarm"; book.tracked_event=""; book.map_route_mode="task"
	var route=book.navigation_destination()
	if not check(route.get("shortcut","")=="D4-04/fixed" and not route.has("goal") and book.tracked_place.is_empty(),"daytime locator yields to the remote alarm task"): return false
	var room="room"+str(int(c.Layout.assignment(c,1).room))
	key(KEY_TAB); key(KEY_TAB,false); await step(8)
	if not await ready_phone(): return false
	if not check(book.page=="monitor" and c.channel==room,"Tab opens own bedroom without a multiplayer watch award"): return false
	book.phone.open("terminal",false); await step(5)
	if not check(book.page=="terminal" and not c.public.five_day.done.has("fixed"),"opening family devices does not start the alarm by itself"): return false
	if not await press("HomeAlarmStart"): return false
	var f=c.public.five_day
	if not check(book.page=="terminal" and f.done.has("fixed") and f.world.preparation.alarm_on and f.world.lure.source=="fixed","one device tap sounds the alarm without switching pages"): return false
	var card=control("FixedAlarm")
	if not check(is_instance_valid(card) and control("HomeAlarmStart")==null and card.find_children("*","Label",true,false).any(func(label): return label.text=="响铃中"),"card reflects the host's ringing state"): return false
	var epoch=f.world.lure.epoch
	c.request("five_lure","alarm_on","handbook")
	await step(3)
	f=c.public.five_day
	c.close_panel()
	return check(f.world.preparation.alarm_on and f.world.lure.epoch==epoch and not f.done.has("handoff"),"duplicate start cannot restart or hand off the alarm")

func play_scene():
	if not await join_at("arrived"): return
	var before=c.session_clock_epoch
	if host: c.developer_tools.toggle_share()
	if not await wait_for(func():return c.developer_tools.shared,"access granted"): return
	if not host:
		await f10()
		if not await press("DebugTab任务"): return
		check(control("DebugSkip")==null and not Jump.jump(c,"D1-01","D2-01",before).is_empty(),"guest cannot move story even with permission")
	if not await join_at("permission"): return
	if host:
		for actor in game.players.values():
			actor.inventory.bag_open=true
			actor.inventory.begin(actor,"equip")
		check(Jump.jump(c,"D1-01","D2-01",before).is_empty(),"host skip")
		for actor in game.players.values():
			var hand=c.model.data.checkpoint.members[c.member_tokens[actor.peer_id]].personal_inventory
			check(not actor.inventory.busy(actor) and not actor.inventory.bag_open and hand.action.is_empty() and not hand.bag,"all old hand actions stop before the new checkpoint")
	if not await wait_for(func():return c.session_clock_epoch>before and current_endpoint()=="D2-01" and not c.receiving_boot and not game.campaign_loading.busy and (not host or c.ready_peers.size()==1),"both peers ready at new mission"): return
	check(c.developer_tools.shared and c.public.five_day.order.status=="paid","shared tools and story order")
	await join_at("done")
