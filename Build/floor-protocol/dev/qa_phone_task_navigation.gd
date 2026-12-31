extends SceneTree
## A disposable host and actual handset. Reading the conversation is an action.
class IsolatedGame extends "res://scripts/game.gd":
	func _load_settings(_path: String="user://preferences.cfg"): super._load_settings("user://qa-phone-task-navigation.cfg")
	func save_settings(_path: String="user://preferences.cfg"): super.save_settings("user://qa-phone-task-navigation.cfg")
class ReviewPointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func gameplay(): return true
	func _desktop_capture_allowed(): return false
var game
var c
var checks=[]
var failures=[]
var output="E:/GameDevelop/Tools/game/diagnostics/phone-task-navigation-20261011"
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func stage(event: String,done: Dictionary={}):
	c.public=c.model.public_view().duplicate(true)
	c.public.five_day.event=event; c.public.five_day.done=done.duplicate()
	c.public.five_day.branches={}; c.public.five_day.failed=false
	c.handbook.tracked_place=""; c.handbook.tracked_event=""; c.handbook.map_route_mode="task"
func frames_for_layout():
	for frame in 6: await process_frame

func verify_sms_slot(incoming: Array,opened: bool):
	var path="user://qa-sms-%s.json"%("read" if opened else "unread")
	var restored=c.State.new()
	var valid=c.model.save_game(path) and restored.load_game(path) and not restored.loaded_backup
	check(valid and restored.data.five_day.get("messages",[])==incoming and restored.data.five_day.done.has("sms")==opened,"primary save preserves both threads and read progress: "+path)

func notice_stamp(target: String) -> String:
	for button in c.panel_body.find_children("Notice*","Button",true,false):
		if button.get_meta("target","")!=target: continue
		var label=button.find_child("NoticeStamp",true,false)
		if is_instance_valid(label): return label.text
	return ""

func capture(tag: String):
	await frames_for_layout()
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(tag+".png"))

func tap_face(button: Button):
	var spot=button.get_global_transform_with_canvas()*Vector2(42,minf(42,button.size.y*.5))
	check(c.panel.get_global_rect().has_point(spot) and button.is_visible_in_tree() and not button.disabled,"visible actionable header: "+button.name)
	var motion=InputEventMouseMotion.new(); motion.position=spot; motion.global_position=spot
	root.push_input(motion,true)
	for pressed in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT; click.position=spot; click.global_position=spot; click.pressed=pressed
		root.push_input(click,true)
	for frame in 3: await process_frame

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-output="): output=arg.trim_prefix("--qa-output=")
	DirAccess.make_dir_recursive_absolute(output)
	root.unfocusable=true; root.size=Vector2i(1440,900)
	game=IsolatedGame.new(); root.add_child(game)
	await process_frame; await process_frame
	game.pointer=ReviewPointer.new(); game.pointer.game=game; game.pointer.focused=true
	c=game.campaign; c.model.save_path="user://qa-phone-task-navigation.json"
	var deadline=Time.get_ticks_msec()+30000
	while (not is_instance_valid(game.menu_stage) or not game.menu_stage.room_interactive()) and Time.get_ticks_msec()<deadline: await process_frame
	var menu=is_instance_valid(game.menu_stage) and game.phase=="menu" and game.menu_stage.room_interactive()
	check(menu,"production menu ready")
	if menu: game.menu_stage.choose("chair",game.hud)
	deadline=Time.get_ticks_msec()+120000
	while (not c.active or game.campaign_loading.busy) and Time.get_ticks_msec()<deadline: await process_frame
	var started=menu and c.active and not game.campaign_loading.busy and is_instance_valid(game.local_player) and c.public.get("five_day",{}).get("event","")=="D1-01"
	check(started,"production menu Start reaches five-day opening")
	if not started:
		print("START_STATE phase=",game.phase," active=",c.active," loading=",game.campaign_loading.busy," player=",is_instance_valid(game.local_player)," event=",c.public.get("five_day",{}).get("event","")," ms=",Time.get_ticks_msec())
		await finish(menu,started)
		return
	# Freeze simulation, not the handset's raise animation and layout.
	game.set_physics_process(false)
	c.set_physics_process(false)
	game.local_player.set_physics_process(false)
	var phone=c.handbook.phone
	phone.lock.load_profile()
	check(not phone.lock.configured,"isolated new playthrough has no passcode")
	c.phone_power.ensure(1).level=80
	c.phone_power.ensure(1).source=""; c.phone_power.ensure(1).cellular_seconds=600
	c.phone_power.publish(); c.close_panel(); c.paused=false; c.failure=false
	check(c.targets.has("phone"),"community landline remains an available world target")
	# Opening a phone app equips it and publishes the live model. Do that
	# before projecting the SMS, or it overwrites the fixture with D1-01.
	if game.local_player.inventory.equipped!="phone": c.request("equip_item","phone")
	check(game.local_player.inventory.equipped=="phone","phone is equipped before the isolated SMS projection")
	stage("D1-02")
	var source=c.State.new()
	source.data=c.model.data.duplicate(true)
	var reply="维修单尾号 "+source.data.five_day.codes.repair
	c.State.FiveDay.publish_story_sms(source,"D1-01/repair_reply","周师傅 · 通讯录",reply)
	c.State.FiveDay.enter(source,"D1-02")
	c.public.five_day.messages=source.data.five_day.messages.duplicate(true)
	var letters=c.public.five_day.messages.duplicate(true)
	check(letters.size()==4 and letters.front().get("message_id","")=="D1-01/repair_reply" and letters.front().text==reply,"a new sender appends instead of replacing the repair order")
	check(c.State.FiveDay.tasks(c.public).size()==1 and c.State.FiveDay.tasks(c.public)[0].id=="sms","aunt opening requires only the SMS")
	check(c.handbook.destination().is_empty(),"aunt SMS has no community landline destination")
	var markers
	# Find the actual HUD marker control by its production script.
	for node in root.find_children("*","Control",true,false):
		if node.get_script()!=null and node.get_script().resource_path=="res://scripts/campaign/world_markers.gd": markers=node; break
	if is_instance_valid(markers):
		c.refresh_objective_hud()
		markers._process(0)
		check(c.instrument.mode=="phone" and markers.marker_labels.is_empty(),"aunt SMS shows the handset instead of a world marker")
		# A parked map pin used to reappear over the receipt during any
		# task with no walking route, including the train boarding signal.
		var own=str(game.multiplayer.get_unique_id())
		var feet=c.map.to_local(game.local_player.global_position)
		var before=c.map_pins
		c.map_pins={own:{"x":feet.x,"z":feet.z,"name":"自己的旧标点"},"3":{"x":feet.x,"z":feet.z+1.,"name":"提示员"}}
		markers._process(0)
		check(markers.marker_labels.size()==1 and "提示员" in markers.marker_labels[0].text,"only a teammate calls across an open handset task")
		c.handbook.map_route_mode="pin"; markers._process(0)
		check(c.map_pins.has(own) and (markers.marker_labels.any(func(row): return "我的标点" in row.text) or c.instrument.pin),"manual guidance restores the parked pin or its active leg")
		c.handbook.map_route_mode="task"; c.map_pins=before; markers._process(0)
	else: check(false,"production world markers found")
	phone.open("home",false)
	await create_timer(.65).timeout
	await capture("home")
	var inbox=c.panel_body.find_child("AuntThread",true,false)
	check(is_instance_valid(inbox) and "11:02" in inbox.text and phone.time_text()=="11:00","same latest stamp on home and thread even when the clock disagrees")
	phone.apps.contact=""
	phone.open("messages",false)
	await capture("inbox")
	var senders=phone.apps.contacts().filter(func(person): return person.key.begins_with("npc:"))
	var aunt="npc:张阿姨 · 通讯录"
	var zhou=c.five_day.phone_intro.CONTACT
	check(senders.size()==2 and senders.front().key==aunt and senders.back().key==zhou and reply in senders.back().preview,"the latest sender leads, with the old reference still in reach")
	var thread=c.panel_body.find_child(("JuxinConversation_"+aunt).validate_node_name(),true,false)
	check(is_instance_valid(thread) and thread.size.x<=c.panel.size.x and thread.size.y>=78,"the dated preview stays inside the phone")
	var badges=phone.juxin.unread_counts()
	check(badges.get(aunt,0)==3 and badges.get(zhou,0)==1,"each sender owns its unread messages")
	# The summary must leave both local badges and the host task untouched.
	var initial=c.model.data
	c.model.data=source.data.duplicate(true)
	phone.apps.contact="notice"
	phone.open("messages",false)
	await capture("summary")
	check(is_instance_valid(phone.apps.chat_body) and phone.apps.chat_body.find_children("JuxinMessageBubble","PanelContainer",true,false).size()==4,"the combined archive shows all four originals")
	check(phone.juxin.unread_counts()==badges and not c.model.data.five_day.done.has("sms"),"the combined archive never confirms a private conversation")
	verify_sms_slot(letters,false)
	c.model.data=initial
	phone.apps.contact=""
	phone.open("map",false)
	var map
	for node in c.panel.find_children("*","Control",true,false):
		if node.get_script()!=null and node.get_script().resource_path=="res://scripts/campaign/phone_map.gd": map=node; break
	check(is_instance_valid(map),"production map opens")
	if is_instance_valid(map):
		map.route_points.append(Vector3.ONE); map.route_text="社区值守电话"
		map.update_route()
		check(map.route_points.is_empty() and map.route_text.contains("手机中操作"),"map clears stale landline route and explains phone action")
	await capture("aunt-map")
	var current=c.panel_body.find_child("MapCurrentTask",true,false)
	var note=c.panel_body.find_child("MapRouteStatus",true,false)
	check(note and note.is_visible_in_tree() and "手机中操作" in note.text,"phone action is also explained on the visible route card")
	check(is_instance_valid(current) and current.text=="打开任务","live mobile action, not a misleading walking route")
	if is_instance_valid(current): await tap_face(current)
	check(c.handbook.page=="tasks","current-task navigation opens phone tasks for aunt SMS")
	check(c.public.five_day.event=="D1-02","map to task navigation keeps the current SMS step")
	await create_timer(.72).timeout
	check(phone.device.raised and c.panel.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).encloses(c.panel.get_global_rect()),"task action is on the raised screen")
	await capture("aunt-task")
	var contact=c.panel_body.find_child("Errand_sms",true,false)
	var times=c.panel_body.find_child("MessageTimes",true,false)
	check(is_instance_valid(times) and times.accessibility_name=="11:00，11:01，11:02","all three authored timestamps")
	check(is_instance_valid(contact) and contact.text=="打开会话" and "张阿姨" in contact.accessibility_name,"aunt SMS task has its direct app action")
	if is_instance_valid(contact):
		await tap_face(contact)
	check(c.handbook.page=="juxin" and phone.apps.contact==aunt,"aunt task opens the saved SMS conversation")
	# The chat's normal deferred five_sms_read republishes host truth.
	# This second entrance uses the actual D1-02 host, not a projection.
	c.model.data=source.data.duplicate(true)
	c.public=c.model.public_view()
	phone.open("map",false)
	await frames_for_layout()
	check(not c.model.data.five_day.done.has("sms"),"a visible shortcut alone never reads the SMS")
	var link=c.panel_body.find_child("MapHandset",true,false)
	check(link and link.text=="打开会话" and "张阿姨" in link.accessibility_name,"map offers the same conversation directly")
	if is_instance_valid(link): await tap_face(link)
	check(c.handbook.page=="juxin" and phone.apps.contact==aunt,"map shortcut reaches the saved thread")
	check(c.model.data.five_day.done.has("sms") and c.handbook.destination()=="parcel_desk","the real read advances to the physical parcel stop")
	check(c.model.data.five_day.messages==letters and c.public.five_day.messages==letters,"the physical-world effect leaves both conversations intact")
	verify_sms_slot(letters,true)
	badges=phone.juxin.unread_counts()
	check(not badges.has(aunt) and badges.get(zhou,0)==1,"reading the aunt's thread leaves the repair order unread")
	await capture("aunt-conversation")
	var header=c.panel.find_child("JuxinHeader",true,false)
	var workspace=c.panel.find_child("JuxinChatWorkspace",true,false)
	check(is_instance_valid(header) and is_instance_valid(workspace) and header.get_rect().end.y<=workspace.get_rect().position.y,"the chat header clears the message list")
	c.model.data=initial
	# Older notifications stored the day of receipt, not the sender's day.
	c.State.FiveDay.enter(source,"D2-03")
	var duty=source.data.five_day.messages.back()
	c.State.FiveDay.enter(source,"D3-01")
	c.public=source.public_view()
	var feed=c.services.notifications
	feed.push(feed.sms_key(duty),"新短信",duty.text,"messages",duty.from,false)
	phone.open("notifications",false)
	await frames_for_layout()
	check(notice_stamp("npc:社区值守")=="第 2 天","a late notification uses the day of the SMS preview")
	check(feed.open_notification("messages",duty.from) and phone.apps.contact=="npc:社区值守" and phone.juxin.unread_counts().get(zhou,0)==1,"a sender-only alert opens community duty without reading Zhou's order")
	c.close_panel()
	var mobile_count=0
	for event in c.State.FiveDay.catalog().values():
		for task in event.tasks:
			if task.station not in c.five_day.phone.STATIONS: continue
			var done={}
			for other in event.tasks:
				if other.id!=task.id: done[other.id]=true
			# A done question with no invitation branch is an active
			# threshold visit, not an isolated phone action.
			if event.id=="D1-02":
				done={} if task.id=="sms" else {"sms":true,"parcel":true,"excuse":true,"escape":true,"store":true}
			stage(event.id,done)
			c.public.five_day.branches=task.get("when",{}).duplicate()
			if event.id=="D1-02" and task.id=="private_call": c.public.five_day.branches.invitation="excuse"
			for need in task.needs:
				if str(need).begins_with("@"): c.public.five_day.branches[str(need).trim_prefix("@")]=true
			if task.has("group"): c.public.five_day.branches.erase(task.group)
			c.public.five_day.correction_published=true
			var available=c.State.FiveDay.tasks(c.public)
			check(available.size()==1 and available[0].id==task.id and c.handbook.destination().is_empty(),"phone-only task has no world destination: "+str(event.id)+"/"+str(task.id))
			mobile_count+=1
	stage("D1-02",{"sms":true})
	check(c.handbook.destination()=="parcel_desk","after SMS the parcel station is marked")
	phone.open("tasks",false)
	await create_timer(.65).timeout
	await capture("parcel")
	var parcel=c.panel_body.find_child("Errand_parcel",true,false)
	check(is_instance_valid(parcel) and parcel.get_meta("task_id","")=="parcel","stable map action id independent of wrapping")
	if is_instance_valid(parcel): await tap_face(parcel)
	check(c.handbook.page=="map" and c.handbook.tracked_place=="parcel_desk" and c.handbook.tracked_event=="D1-02","whole physical tile navigates to the actual station")
	check(not c.panel_body.find_child("MapHandset",true,false).is_visible_in_tree(),"the parcel route has no stale conversation shortcut")
	stage("D1-01")
	phone.open("tasks",false)
	await create_timer(.65).timeout
	await capture("wifi")
	var wifi=c.panel_body.find_child("Errand_wifi_check",true,false)
	if is_instance_valid(wifi): await tap_face(wifi)
	check(c.handbook.page=="settings" and phone.settings.section=="network","whole handset tile opens the network control")
	stage("D1-01",{"wifi_check":true})
	phone.open("tasks",false)
	await capture("data")
	var offer=c.panel_body.find_child("Errand_data_pack",true,false)
	if is_instance_valid(offer): await tap_face(offer)
	check(c.handbook.page=="shop" and phone.apps.store_section=="蜂窝时长","data plan tile opens the cellular catalogue without buying")
	stage("D1-01",{"wifi_check":true,"data_pack":true})
	phone.open("tasks",false)
	await create_timer(.65).timeout
	await capture("repair")
	var repair=c.panel_body.find_child("Errand_repair_sms",true,false)
	if is_instance_valid(repair): await tap_face(repair)
	check(c.handbook.page=="juxin" and phone.apps.contact==c.five_day.phone_intro.CONTACT and not c.public.five_day.done.has("repair_sms"),"repair portrait opens the right contact without sending")
	stage("D1-01",{"wifi_check":true,"data_pack":true,"repair_sms":true,"ask":true})
	c.inquiry.tick(c.public,"slip",0.,-1)
	var inquiry_heading=c.inquiry.heading(); var inquiry_line=c.inquiry.line()
	phone.open("tasks",false)
	await frames_for_layout()
	var slip=c.panel_body.find_child("Errand_slip",true,false)
	var headings=c.panel_body.find_children("*","Label",true,false).filter(func(label): return label.text==inquiry_heading)
	check(is_instance_valid(slip) and inquiry_line in slip.accessibility_name and headings.size()==1,"one heading and one current clue on the live route, not a second copy of the heading")
	stage("D1-02",{"sms":true,"parcel":true,"question":true,"private_call":true,"threshold":true})
	phone.open("tasks",false)
	await capture("choice")
	var pins=c.panel_body.find_children("Pin_*","Button",true,false)
	check(pins.size()==2,"two actual locations rather than one button for every possible reply")
	var threshold=c.panel_body.find_child("Decision_invitation",true,false)
	check(is_instance_valid(threshold) and threshold.get_child(0).text=="跨进去，还是往后退？" and not pins.is_empty() and pins[0].name=="Pin_door_302","at the threshold, lead with the way in or out rather than following her there again")
	if not pins.is_empty():
		var before=c.public.five_day.branches.duplicate(true)
		await tap_face(pins[0])
		check(c.handbook.page=="map" and c.public.five_day.branches==before and not c.handbook.tracked_place.is_empty(),"choice preview only starts navigation")
	stage("D4-02")
	phone.open("tasks",false)
	await frames_for_layout()
	var route=c.panel_body.get_node_or_null("NextAction")
	var daylight=c.panel_body.get_node_or_null("DaylightChecklist")
	check(route and daylight and route.get_meta("task_id","")=="route" and route.get_index()<daylight.get_index(),"the real patrol contact comes before the illustrated checklist")
	check(daylight and daylight.has_node("Check_meal") and not daylight.has_node("Check_window"),"the shopping trip doesn't ask for a house full of unopened equipment")
	stage("D4-02",{"pickup":true})
	phone.open("tasks",false)
	await create_timer(.65).timeout
	await capture("work")
	check(c.panel_body.has_node("DaylightChecklist/Check_robot") and c.panel_body.has_node("DaylightChecklist/Check_window"),"the home checklist unfolds with the actual equipment pickup")
	check(not c.panel_body.find_children("WorkPoint_*","Button",true,false).is_empty(),"window plan still owns construction")
	for point in c.panel_body.find_children("WorkPoint_*","Button",true,false):
		if point.is_visible_in_tree() and not point.disabled:
			point.pressed.emit()
			break
	check(c.handbook.page=="map" and c.handbook.tracked_place.begins_with("five_board_") and c.handbook.tracked_event=="D4-02","original plan still navigates straight to a work site")
	stage("D1-02",{"sms":true,"parcel":true})
	check(c.handbook.destination()=="five_aunt","parcel return still marks the actual aunt")
	stage("D1-01",{"wifi_check":true,"data_pack":true,"repair_sms":true})
	check(c.handbook.destination()=="visitor","repair SMS leads to the visitor at the front door")
	stage("D1-02")
	c.handbook.tracked_place="shop"
	check(c.handbook.destination()=="shop","manual convenience store tracking remains available during phone tasks")
	c.handbook.tracked_event="D1-01"
	check(c.handbook.destination().is_empty() and c.handbook.tracked_place.is_empty(),"old event tracking clears without falling back to landline")
	c.handbook.tracked_place="phone"; c.handbook.tracked_event=""
	check(c.handbook.destination()=="phone","explicit landline tracking remains available")
	stage("D1-02",{"sms":true,"parcel":true,"private_call":true,"excuse":true,"escape":true,"store":true})
	c.public.five_day.branches.invitation="excuse"
	check(c.State.FiveDay.tasks(c.public).is_empty(),"all applicable actions finished after politely declining")
	check(c.handbook.destination().is_empty(),"event with no pending tasks creates no landline marker")
	check(mobile_count>10,"catalogue covers mobile actions across all five days")
	await check_pass(phone)
	finish(menu,started)

func check_pass(phone):
	# Project a later public state onto the same handset; don't move the
	# player or fill in a breakfast choice on their campaign save.
	var view=c.State.new()
	view.begin(261016)
	view.data.day=6
	# Keep this projection's dialogue ids distinct from the opening on the same handset.
	view.data.dialogue_serial=1000
	view.fact("five_train_observed","验车记录","核对车身铭牌。")
	view.transition("intake")
	for task in ["register","medical"]: view.act("intake",task)
	view.fact("meal","晚餐票 · 12","票角夹在碗沿上，印着 S-%s。和腕带上的号码一样。配餐员说，明早还得拿这张票来。"%view.data.code)
	view.act("intake","meal"); view.act("sleep"); view.act("wake")
	var wake="dialogue:"+str(view.data.dialogue_log.back().id)
	var shelter={"live":{"1":{"register":true,"bed":2,"medical":true,"meal_taken":true,"meal":true}}}
	c.safe07.c=c
	c.public=view.public_view()
	c.public.safe07=shelter
	phone.open("tasks",false)
	await frames_for_layout()
	check(c.panel_body.find_child("morning_knock",true,false)!=null and c.panel_body.find_child("morning_list",true,false)==null and c.panel_body.find_children("Compare_*","Button",true,false).is_empty(),"before breakfast the handset only has the knock")
	view.act("morning","withdraw")
	view.act("morning","log")
	for pair in [["morning_list","meal"],["morning_log","morning_knock"]]:
		c.public=view.public_view()
		c.public.safe07=shelter
		var notices=c.services.notifications
		notices.observe()
		phone.open("tasks",false)
		await frames_for_layout()
		var note=c.panel_body.find_child(pair[0],true,false)
		var button=c.panel_body.find_child("Compare_"+pair[0],true,false)
		check(is_instance_valid(note) and is_instance_valid(button) and not button.visible,"a folded note stays quiet: "+pair[0])
		if not is_instance_valid(note) or not is_instance_valid(button): return
		c.panel_body.get_parent().ensure_control_visible(note)
		await frames_for_layout()
		await tap_face(note)
		await capture("open-"+pair[0])
		var key_read="fact:"+pair[0]
		check(notices.entries.any(func(item): return item.key==key_read and item.read) and notices.toast_sender!=key_read and not notices.pending.any(func(row): return row.size()>4 and row[4]==key_read),"withdraw only the transcript now on screen: "+pair[0])
		if pair[0]=="morning_list":
			check(notices.entries.any(func(item): return item.key=="fact:morning_log" and not item.read),"the second discovery remains unread")
		var signature=phone.signature()
		c.services.revision+=1
		check(signature==phone.signature(),"another notification cannot fold a slip the player is reading")
		check(button.is_visible_in_tree() and note.get_parent().get_child(1).text==view.data.evidence[pair[0]].text,"open the complete discovery without replacing its text")
		await tap_face(button)
		await capture("pair-"+pair[0])
		var desk=c.panel_body.find_child("RecordDesk",true,false)
		check(c.handbook.page=="records" and is_instance_valid(desk),"the slip leads to the comparison desk")
		if not is_instance_valid(desk): return
		check(desk.selected=="fact:"+pair[0] and desk.fixed=="fact:"+pair[1],"earlier source on the left, new evidence on the right: "+pair[0])
		for side in ["CurrentRecord","PinnedRecord"]:
			var sheet=desk.find_child(side,true,false)
			var source=sheet.find_child("SourceMark",true,false)
			var material=sheet.find_child("RecordMedia",true,false)
			check(source.text.contains("SAFE-07") and material.serial==str(view.data.code),"form follows the current save: "+side)
		for pinned in [false,true]:
			for down in [true,false]:
				var key=InputEventKey.new(); key.keycode=KEY_Q; key.pressed=down
				root.push_input(key,true)
			await frames_for_layout()
			check(desk.fixed==("fact:"+pair[0] if pinned else "") and desk.selected=="fact:"+(pair[1] if pinned else pair[0]),"Q releases or starts a fresh comparison: "+str(pinned))
		desk.wind(1)
		check(desk.fixed=="fact:"+pair[0] and desk.selected!="fact:"+pair[1],"manual selection still works after a suggested match")
		var back=c.panel_body.find_child("BackToPass",true,false)
		if not is_instance_valid(back):
			check(false,"the desk offers a return to the pass")
			return
		await tap_face(back)
		check(c.handbook.page=="tasks" and c.panel_body.find_child("ResidentPass",true,false)!=null,"return to the pass without going via the launcher")
	check(not c.model.has_fact("morning_list"),"reading never commits a meal choice to the running game")
	phone.open("notifications",false)
	await frames_for_layout()
	check(notice_stamp("fact:morning_list")=="SAFE-07" and notice_stamp(wake)=="SAFE-07","morning evidence and the door voice use the same SAFE-07 stamp as the record desk")
	check(notice_stamp("fact:five_train_observed")=="第 6 天","the station still shows the campaign day on that same handset")

func finish(menu: bool,started: bool):
	var report={"checks":checks.size(),"failures":failures,"details":checks,"menu":menu,"fiveDayMenuStart":started,"exportedFeature":OS.has_feature("five-day-original-v6-preview"),"scope":"Real menu Start, actual map/task/SMS UI and world marker control; isolated catalogue states for phone-only tasks and physical/manual navigation. No full campaign or multiplayer replay."}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game.set_physics_process(true); c.set_physics_process(true)
	c.public=c.model.public_view(); game.return_menu(); game.queue_free()
	for i in 12: await process_frame
	print("PHONE_TASK_NAVIGATION_RESULT ",JSON.stringify({"checks":checks.size(),"failures":failures})); quit(0 if failures.is_empty() else 1)
