extends "res://dev/qa_kit_relay.gd"
## Two real peers. With a rendering host, enter D4-02 once. Both residents
## then use the same phones through sleep, the actual break-in and handoff.
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Story=preload("res://scripts/campaign/developer_story.gd")
var seat=""
var who=""
var last_status=""
var last_time=0
var night_bank=0
var night_feed=0

func wait_for(condition: Callable,label: String,seconds: float=120.) -> bool:
	# The hosts may finish building the district several minutes apart on
	# a shared graphics machine. Only initial world loading gets extra time.
	var budget=900. if seconds>=180. else 180. if label=="together: phones" else maxf(seconds,40.)
	var until=Time.get_ticks_msec()+int(budget*1000)
	while not condition.call() and Time.get_ticks_msec()<until:
		if FileAccess.file_exists(dir.path_join("abort")): return check(false,"peer stopped: "+label)
		if is_instance_valid(p) and Time.get_ticks_msec()>last_time+5000:
			last_time=Time.get_ticks_msec()
			var b=Shift.board(c.public)
			var f=c.public.five_day
			var s=f.world.get("intrusion",{})
			var status=str([label,f.event,c.handbook.page,c.panel.visible,c.channel,b.get("phase",""),b.get("live",[]),b.get("answers",{}),c.phone_power.mode,c.phone_power.household_link(),c.paused,c.failure,s.get("phase",""),s.get("captured",[]),f.done.keys(),p.inventory.equipped,c.social.local_pose,c.social.views.get(p.peer_id,{}).get("pose","")])
			if status!=last_status:
				last_status=status; print("WATCH ",side," ",status," ",c.notice.text)
		await process_frame
	if not condition.call():
		print("TIMEOUT ",game.phase," loading=",game.campaign_loading.busy," error=",game.network_error," roster=",game.roster.keys()," state=",c.active," failure=",c.failure," epoch=",c.session_clock_epoch)
		if host and c.model.data.five_day.event in ["D4-03","D4-04"]:
			var w=c.five_day; var world=c.model.data.five_day.world
			print("ENTRY ",world.intrusion.captured," shutter/inner ",w.reinforcement.opening("shutter")," / ",w.reinforcement.opening("inner")," live ",c.public.cameras.garage.online)
			for key in w.intrusion.members():
				print(key," ",world.actors[key].phase," ",w.actors[key].position)
	return check(condition.call(),label)

func setup_posts():
	var w=c.five_day
	# The fourth morning's visit releases the shared shutter interlock.
	# Without its history the broken lock cannot actually lift the slats.
	c.model.data.five_day.history.append("D4-01")
	c.State.FiveDay.enter(c.model,"D4-02")
	w.initialize_event()
	var data=c.model.data; var f=data.five_day
	f.done={"route":true,"order":true,"pickup":true,"cameras":true}
	f.local_order={"status":"received","fulfillment":"community_stock"}
	f.world.preparation.stock_received=true
	f.branches.network_repaired=true
	f.branches.backup_charged=true
	f.items.paper_map=true
	f.items.portable_power=true
	Stock.bag(data,c.member_tokens[1])["portable_power"]=1
	f.items.fixed_alarm=true
	data.flags.terminal_unlocked=true; data.power=180.
	var dock=w.preparation.robot.DOCK
	data.spiderbot.merge({"owned":true,"paired":true,"packed":false,"battery":100.,"position":[dock.x,dock.y,dock.z]},true)
	var survey=w.preparation.surveillance
	for key in survey.required():
		data.cameras[key]={"online":true,"installed_at":0.,"yaw":0.,"battery":120.}
	Story.place_party(c,"D4-03")
	c.rehouse_player(1,w.approach("pantry"))
	w.commit(); c.update_cameras()
	c.equip_owned_item(1,"portable_power")

func power_on() -> bool:
	if host:
		if DisplayServer.get_name()=="headless": write("short")
		setup_posts()
	if not await wait_for(func():return c.public.five_day.event=="D4-02" and c.public.five_day.done.has("cameras"),"before backup"): return false
	if not check(not c.ExitGate.locked(c.public,"garage_front"),"morning interlock already released"): return false
	if host:
		await step(36)
		await point_at(c.five_day.station_target("pantry"))
		var why=Stock.task_guard(c.five_day,"D4-02","power",1)
		if not check(why.is_empty(),"actual portable supply at pantry: "+why): return false
	else:
		c.handbook.open("terminal")
		if not await wait_for(func():return c.panel.visible and c.handbook.page=="terminal","reading another app"): return false
	if not await join_at("pantry"): return false
	if host: await action(KEY_E)
	if not await wait_for(func():return c.public.five_day.done.has("power") and not Shift.assigned(c).is_empty(),"backup activates the assigned feeds",16.): return false
	if not host:
		await step(12)
		if not check(c.handbook.page=="terminal" and c.panel.visible,"no forced change of app"): return false
		c.close_panel()
		await step(16)
		if not check(not c.panel.visible,"no forced reopen"): return false
	if not check(not c.panel.visible,"power does not force the camera app"): return false
	c.handbook.open("terminal")
	if not await wait_for(func():return is_instance_valid(button()),"optional assigned post in Family",8.): return false
	if not await opening_click(button(),"opt into daytime watch",button): return false
	return await staff("D4-02")

func dusk():
	# Prepare the unrelated supplies, boards and dog exercise. Keep the
	# actual backup charge, all optical receipts and every lens unchanged.
	var w=c.five_day; var data=c.model.data; var f=data.five_day
	var s=f.world.preparation
	f.items.medical_kit=true
	f.doors={}
	for door in w.reinforcement.DOORS: f.doors[door]={"reinforced":true,"damage":"none"}
	for key in ["food","water","windows","alarm","lure","cache"]: f.done[key]=true
	s.boarding={}
	for key in w.preparation.boarding.TASKS: s.boarding[key]=true; f.done["board_"+key]=true
	s.merge({"alarm_tested":true,"alarm_energy":100.,"alarm_seconds":3.,"alarm_on":false,"lure_tested":true,"escape_practiced":true},true)
	data.flags.radio_location="bathroom"
	var reserve=w.preparation.reserve.state()
	reserve.gear.medical_kit=true; reserve.radio_cell=true
	reserve.goods={"bread":4,"water":4,"parts":6,"battery":4}
	for leaf in w.reinforcement.DOORS.values()+w.intrusion.DOORS+["bedroom_door"]: w.set_door(leaf,false)
	Story.place_party(c,"D4-03")
	w.commit()

func break_in() -> bool:
	# A display-less server cannot record optical evidence. Keep that
	# useful reduced test separate from continuous, real-frame coverage.
	if marked("short"):
		if host: setup_visitors()
		return await staff("D4-03")
	if host: dusk()
	var bed=c.five_day.preparation.sleep.target(p.peer_id)
	if not await wait_for(func():return c.furniture.night_goal(c.public)=="D4-02" and c.Reach.accessible(p,bed),"back at assigned bed",30.): return false
	await step(22)
	await point_at(bed)
	var place=c.furniture.assigned(p.peer_id)
	if not check(c.furniture.furniture.get(c.aim(),{}).get("key","")==c.furniture.furniture[place].key,"own bed under crosshair"): return false
	if not await join_at("at-bed"): return false
	await take()
	if not await wait_for(func():return c.life_view.sleeping or c.public.five_day.event=="D4-03","both settled and sleep accepted",45.): return false
	if not await wait_for(func():return c.public.five_day.event=="D4-03" and c.public.five_day.world.intrusion.wake_ready,"real nightmare ends",120.): return false
	if not check("D4-02" in c.public.five_day.history and awarded("D4-02"),"night follows completed preparation"): return false
	if not await wait_for(func():return c.public.five_day.done.has("wake") and not c.life_view.sleeping,"both wake without a second bed press",30.): return false
	await action(KEY_TAB)
	if not await wait_for(func():return c.panel.visible and c.handbook.page=="monitor" and c.channel=="yard","one Tab to the yard",15.): return false
	night_bank=c.switchboard.get_instance_id(); night_feed=c.camera_feed.get_instance_id()
	await shot("entry")
	if not await wait_for(func():return c.channel=="garage" and c.public.five_day.world.intrusion.shutter_broken,"the shutter gives way",165.): return false
	if not check(not c.public.five_day.done.has("record"),"the shutter alone is not a sighting"): return false
	await shot("garage")
	if not await wait_for(func():return c.public.five_day.done.has("record"),"a live sighting confirms entry",15.): return false
	if not check(c.switchboard.markers.any(func(box): return box.channel=="garage" and box.is_visible_in_tree() and box.exposure==null and not box.disabled),"a live garage target remains clickable before the cut"): return false
	var s=c.public.five_day.world.intrusion
	if not check(same_phone() and "garage" in s.captured and not s.inner_broken and c.public.cameras.garage.online and not is_instance_valid(c.switchboard.tape) and not c.public.five_day.done.has("live"),"live crossing confirms entry before the cut, not the bedroom"): return false
	if not await staff("D4-03"): return false
	if not check(c.public.five_day.world.intrusion.viewed.is_empty(),"an empty landing is not a sighting"): return false
	if not await wait_for(func():return c.public.five_day.world.intrusion.inner_broken and not c.public.cameras.garage.online,"inner breach still cuts the line",170.): return false
	if not await wait_for(func():return not Shift.board(c.public).get("approaching",true),"visitors arrive upstairs",120.): return false
	return check(same_phone() and not is_instance_valid(c.switchboard.tape),"no forced replay after a live sighting")

func same_phone() -> bool:
	return c.panel.visible and c.handbook.page=="monitor" and c.switchboard.get_instance_id()==night_bank and c.camera_feed.get_instance_id()==night_feed

func setup_visitors():
	# The garage was severed and its clip has been watched. Don't grant
	# any real-time bedroom confirmations, relay replies or alarm effects.
	c.State.FiveDay.enter(c.model,"D4-03")
	var data=c.model.data; var f=data.five_day
	f.world.event="D4-03"; f.done={"wake":true,"record":true}
	f.doors={}
	for door in c.five_day.reinforcement.DOORS: f.doors[door]={"reinforced":true,"damage":"none"}
	data.cameras.garage.online=false
	Story.prepare_intruders(c,data)
	f.world.intrusion.nightmare_until=0.
	for key in c.five_day.intrusion.members(): f.world.actors[key].phase="waiting"
	c.five_day.commit()

func in_phase(phase: String) -> bool:
	return Shift.board(c.public).get("phase","")==phase

func button() -> Button:
	for b in c.panel_body.find_children("*","Button",true,false):
		if b.text.begins_with("查看 · ") or b.accessibility_name.begins_with("查看 · "): return b
	return null

func on_glass() -> bool:
	return c.handbook.page=="monitor" and c.panel.visible and is_instance_valid(c.switchboard) and is_instance_valid(c.switchboard.watch) and c.switchboard.watch.is_visible_in_tree()

func action(code: int):
	key(code); key(code,false)
	await process_frame

func staff(event: String) -> bool:
	if not await wait_for(func(): return c.public.five_day.event==event and not Shift.assigned(c).is_empty(),"assignment for "+event): return false
	seat=Shift.assigned(c)
	if not check(seat==("room0" if host else "post"),"different indoor / outdoor stations on "+event): return false
	if event=="D4-03" and marked("short") and not c.panel.visible:
		c.handbook.open("terminal")
		if not await wait_for(func():return is_instance_valid(button()),"family page shows seat "+seat,8.): return false
		if not await opening_click(button(),"assigned post",button): return false
	if not await wait_for(func():return on_glass() and c.channel==seat,"my own glass",10.): return false
	if event=="D4-03" and marked("short"):
		night_bank=c.switchboard.get_instance_id(); night_feed=c.camera_feed.get_instance_id()
	return true

func awarded(event: String) -> bool:
	return int(c.public.five_day.world.preparation.get("watch",{}).get(event,0))==2

func answer_reading(event: String) -> bool:
	if not await wait_for(func():return in_phase("read") and c.public.total_time-Shift.board(c.public).start>1.15 and on_glass(),"simultaneous "+event,18.): return false
	var b=Shift.board(c.public)
	if not check(c.camera_feed.texture==c.optical_views[seat].get_texture() and b.live.size()==2,"two different live viewports"): return false
	await shot(event+"-read")
	await action(KEY_Q if b.clues[who]==0 else KEY_E)
	if event=="D4-03":
		if not await wait_for(func():return in_phase("shut") and c.public.total_time-Shift.board(c.public).start>.85,"receiving the neighbour's report",18.): return false
		b=Shift.board(c.public)
		if not check(b.incoming[who].from!=seat,"neighbour report crosses stations"): return false
		await shot(event+"-block")
		var hit=b.incoming[who].side
		if who in b.mirror: hit=1-hit
		await action(KEY_Q if hit==0 else KEY_E)
	return await wait_for(func():return awarded(event),"team reward "+event,20.)

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"both residents present",15.): return
	p=game.local_player; game.pointer.engaged=true; who=str(p.peer_id)
	if not await join_at("phones"): return
	if host: c.send_message(0,"警报联络检查","activity")
	if not await wait_for(func():return c.notice.text=="警报联络检查" and c.notice_kind=="activity","party notices reach host and guest",8.): return
	if not await join_at("notified"): return
	if not await power_on(): return
	# First shader compilation on the other computer may lag behind the
	# headless owner; game deadlines still start only once both are live.
	if not await wait_for(func():return in_phase("read"),"day watch ready",60.): return
	if not check(on_glass() and c.social.local_pose=="reading","a late stow echo cannot close a newer live feed"): return
	if not host:
		var engaged=game.pointer.engaged
		game.pointer.lose_focus()
		if not await wait_for(func():return in_phase("waiting") and who not in Shift.board(c.public).live,"background monitor stops heartbeat",8.): return
		game.pointer.focused=true
		if not await wait_for(func():return in_phase("read") and who in Shift.board(c.public).live,"return to the same monitor without mouse capture",8.): return
		game.pointer.engaged=engaged
		c.optical_archive.selected=0
		if not await wait_for(func():return in_phase("waiting") and who not in Shift.board(c.public).live,"replay stops heartbeat",8.): return
		write("replay")
		if not await wait_for(func():return marked("resume"),"resume permitted",8.): return
		await action(KEY_R)
	else:
		if not await wait_for(func():return marked("replay"),"guest in replay",14.): return
		c.request("five_view","signal:%d:0"%Shift.board(c.public).nonce,"post")
		if not check(not awarded("D4-02") and in_phase("waiting"),"cannot submit for another resident"): return
		write("resume")
	if not await wait_for(func():return in_phase("read") and c.public.total_time-Shift.board(c.public).start>.85,"reconnected and armed",15.): return
	# Let the guest see this same round first; it may be a frame behind
	# the host when the fault is deliberately injected.
	if not await join_at("reconnected"): return
	if host:
		var clue=Shift.board(c.public).clues[who]
		await action(KEY_E if clue==0 else KEY_Q)
	if not await wait_for(func():return in_phase("fault"),"wrong water direction kicks both lines",8.): return
	if not await join_at("saw-fault"): return
	await shot("fault")
	if not await answer_reading("D4-02"): return
	check(c.public.five_day.world.preparation.backup_seconds<=1192.,"wrong answer draws real reserve")
	check(Shift.unchecked(c).is_empty(),"no daytime inspection queue")
	if host: check(c.five_day.preparation.surveillance.guard("cache").is_empty(),"live hardware passes without a garage dwell")
	if not check(c.public.five_day.done.has("watch") and c.public.five_day.world.preparation.uphill.size()==1,"the voluntary rain award is saved"): return
	c.close_panel()
	await step(24)
	if not await join_at("dusk"): return
	if not await break_in(): return
	if not await answer_reading("D4-03"): return
	if not check(c.public.five_day.world.intrusion.viewed==["room0"],"only the staffed bedroom has been identified"): return
	if not check(c.public.five_day.world.intrusion.watch_until>c.public.total_time and c.public.five_day.world.actors.intruder_0.phase=="looking","visitor stops hitting the door"): return
	if not check(c.public.five_day.done.has("watch") and not c.public.five_day.done.has("live"),"the second task cannot skip the last door"): return
	if not host and not await wait_for(func():return c.channel=="room1","street cuts to remaining room",14.): return
	if not await wait_for(func():return c.public.five_day.event=="D4-04","remaining door confirmed through live glass",18.): return
	if not check(c.public.five_day.world.intrusion.viewed==["room0","room1"],"each real sighting is shared once"): return
	if not await wait_for(func():return is_instance_valid(c.five_day.lure.fixed_alarm_switch) and c.five_day.lure.fixed_alarm_switch.is_visible_in_tree(),"fixed alarm reachable",10.): return
	if not check(same_phone(),"alarm appears on the very same surface"): return
	await shot("alarm")
	if not await join_at("siren"): return
	if host: await action(KEY_E)
	if not await wait_for(func():return c.public.five_day.done.has("fixed") and on_glass() and not Shift.assigned(c).is_empty(),"fixed lure running",14.): return
	if not await wait_for(func():return c.channel==seat,"alarm moves each reader back to their lens",12.): return
	if not await wait_for(func():return in_phase("read") and on_glass() and c.switchboard.watch.dial>.12 and c.switchboard.watch.dial<.85,"white ring in contact",18.): return
	await shot("contact")
	await action(KEY_E)
	if not await wait_for(func():return awarded("D4-04"),"all posts latched",14.): return
	if not check(same_phone() and c.public.five_day.done.has("watch"),"third beat was also on this monitor"): return
	if host:
		var prep=c.model.data.five_day.world.preparation
		var at=c.model.data.total_time; var before=prep.alarm_energy
		while c.model.data.total_time-at<1.5: await process_frame
		check(absf(before-prep.alarm_energy-(c.model.data.total_time-at)*c.five_day.preparation.ALARM_DRAIN*.5)<.05,"fixed alarm actually draws half power")
		check(c.model.valid(JSON.parse_string(JSON.stringify(c.model.data,"",true,true))) and not c.model.data.five_day.world.has("watch_link"),"only durable awards reach the save")
		check(c.model.has_fact("five_watch_rain") and c.model.has_fact("five_watch_shadow") and c.model.has_fact("five_watch_alarm"),"all three records belong to the same investigation")
		check(c.model.data.evidence.five_watch_shadow.text.contains("我一回头，红伞就停"),"the first evening's pencil note makes sense now")
		check(not c.five_day.lure.guard("D4-04","clear",{"id":1}).is_empty(),"relay is not proof of clear bedrooms")
	if not await wait_for(func():return "room0" in c.public.five_day.world.lure.clear_views,"west doorway empty on the live feed"): return
	if not host and not await wait_for(func():return c.channel=="room1","street reader watches the second doorway empty",24.): return
	if not await wait_for(func():return c.public.five_day.done.has("clear"),"the team can proceed to the robot",60.): return
	var lure=c.public.five_day.world.lure
	check(lure.heard_lower and "room1" in lure.clear_views and "room0" in lure.clear_views,"both doorways clear and footsteps heard below")
	if not await wait_for(func():return is_instance_valid(c.switchboard.takeover) and c.switchboard.takeover.is_visible_in_tree(),"live handoff to robot",16.): return
	if not check(same_phone(),"no app change from entrance to robot"): return
	await shot("handoff")
	if not await join_at("driver"): return
	if host:
		await action(KEY_E)
		if not await wait_for(func():return c.spiderbot.viewing(),"machine dog receives control",15.): return
		# A real host-side revocation must still lower the guest handset.
		for id in game.players:
			if id!=1: c.social.perform(id,"pose","")
	elif not await wait_for(func():return not c.panel.visible,"authority can still stow the handset",18.): return
	await join_at("finish")
