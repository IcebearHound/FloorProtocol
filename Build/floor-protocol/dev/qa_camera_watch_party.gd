extends "res://dev/qa_kit_relay.gd"
## Two real peers. Start at prepared story beats; use each client's ordinary
## phone, key events, optical textures, RPCs and the normal gameplay clock.
const Shift=preload("res://scripts/campaign/camera_watch_shift.gd")
const Story=preload("res://scripts/campaign/developer_story.gd")
var seat=""
var who=""
var last_status=""
var last_time=0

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
			var status=str([label,c.public.five_day.event,c.handbook.page,c.panel.visible,c.channel,b.get("phase",""),b.get("live",[]),b.get("answers",{}),c.phone_power.mode,c.phone_power.household_link(),c.paused,c.failure])
			if status!=last_status:
				last_status=status; print("WATCH ",side," ",status," ",c.notice.text)
		await process_frame
	if not condition.call():
		print("TIMEOUT ",game.phase," loading=",game.campaign_loading.busy," error=",game.network_error," roster=",game.roster.keys()," state=",c.active," failure=",c.failure," epoch=",c.session_clock_epoch)
	return check(condition.call(),label)

func setup_posts():
	var w=c.five_day
	c.State.FiveDay.enter(c.model,"D4-02")
	w.initialize_event()
	var data=c.model.data; var f=data.five_day
	f.done={"route":true,"order":true,"pickup":true,"cameras":true,"power":true}
	f.local_order={"status":"received","fulfillment":"community_stock"}
	f.world.preparation.stock_received=true
	f.branches.network_repaired=true
	f.items.fixed_alarm=true
	data.flags.terminal_unlocked=true; data.power=180.
	var dock=w.preparation.robot.DOCK
	data.spiderbot.merge({"owned":true,"paired":true,"packed":false,"position":[dock.x,dock.y,dock.z]},true)
	var survey=w.preparation.surveillance
	for key in survey.required():
		data.cameras[key]={"online":true,"installed_at":0.,"yaw":0.,"battery":120.}
	survey.connect_power()
	w.commit(); c.update_cameras()
	Story.place_party(c,"D4-03")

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
		if b.text.begins_with("接岗") or b.accessibility_name.begins_with("接岗"): return b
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
	if event=="D4-03":
		await step(36)
		var player=c.five_day.intrusion
		if not check(player.own_live_channel(c.public.five_day.world.intrusion)==seat,"recording hands off to own live station"): return false
		player.connect_own_live()
	else:
		c.handbook.open("terminal")
		if not await wait_for(func():return is_instance_valid(button()),"family page shows seat "+seat,8.): return false
		if not await opening_click(button(),"assigned post",button): return false
	if not await wait_for(func():return on_glass() and c.channel==seat,"my own glass",10.): return false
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
	if host: setup_posts()
	if not await staff("D4-02"): return
	# First shader compilation on the other computer may lag behind the
	# headless owner; game deadlines still start only once both are live.
	if not await wait_for(func():return in_phase("read"),"day watch ready",120.): return
	if not host:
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
	var extra=Shift.unchecked(c)
	check(extra.size()==3 and extra[0]==("room1" if host else "garage"),"remaining checks suggest different feeds to both players")
	if host: check(not c.five_day.preparation.surveillance.guard("cache").is_empty(),"reward does not replace camera inspection")
	c.close_panel()
	await step(24)
	if not await join_at("dusk"): return
	if host: setup_visitors()
	if not await staff("D4-03"): return
	if not await answer_reading("D4-03"): return
	if not check(c.public.five_day.world.intrusion.watch_until>c.public.total_time and c.public.five_day.world.actors.intruder_0.phase=="looking","visitor stops hitting the door"): return
	if not await wait_for(func():return on_glass() and c.switchboard.watch.route=="room1","uncounted room remains required",14.): return
	if not await join_at("door"): return
	if not host: await action(KEY_R)
	if not await wait_for(func():return c.public.five_day.event=="D4-04","remaining door confirmed through live glass",18.): return
	if host:
		if not await wait_for(func():return is_instance_valid(c.five_day.lure.fixed_alarm_switch) and c.five_day.lure.fixed_alarm_switch.is_visible_in_tree(),"fixed alarm reachable",10.): return
		c.five_day.lure.fixed_alarm_switch.pressed.emit()
	if not await wait_for(func():return c.public.five_day.done.has("fixed") and on_glass() and not Shift.assigned(c).is_empty(),"fixed lure running",14.): return
	if c.channel!=seat: await action(KEY_R)
	if not await wait_for(func():return in_phase("read") and on_glass() and c.switchboard.watch.dial>.12 and c.switchboard.watch.dial<.85,"white ring in contact",18.): return
	await shot("contact")
	await action(KEY_E)
	if not await wait_for(func():return awarded("D4-04"),"all posts latched",14.): return
	if host:
		var prep=c.model.data.five_day.world.preparation
		var at=c.model.data.total_time; var before=prep.alarm_energy
		while c.model.data.total_time-at<1.5: await process_frame
		check(absf(before-prep.alarm_energy-(c.model.data.total_time-at)*c.five_day.preparation.ALARM_DRAIN*.5)<.05,"fixed alarm actually draws half power")
		check(c.model.valid(JSON.parse_string(JSON.stringify(c.model.data,"",true,true))) and not c.model.data.five_day.world.has("watch_link"),"only durable awards reach the save")
		check(not c.five_day.lure.guard("D4-04","clear",{"id":1}).is_empty(),"relay is not proof of clear bedrooms")
	if not await wait_for(func():return "room0" in c.public.five_day.world.lure.clear_views,"west doorway empty on the live feed"): return
	if not host:
		if not await wait_for(func():return on_glass() and c.switchboard.watch.route=="room1","street observer can check the last door",14.): return
		await action(KEY_R)
	if not await wait_for(func():return c.public.five_day.done.has("clear"),"the team can proceed to the robot",60.): return
	var lure=c.public.five_day.world.lure
	check(lure.heard_lower and "room1" in lure.clear_views and "room0" in lure.clear_views,"both doorways clear and footsteps heard below")
	await join_at("finish")
