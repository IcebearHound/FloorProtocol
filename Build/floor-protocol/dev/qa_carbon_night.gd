extends "res://dev/qa_field_instruments.gd"
## Late-story fixture for the two optional returns. Keep the actual front
## door, host clock, focus, pause menu, beam, body, ledger and checkpoint.
const Record=preload("res://scripts/campaign/meter_record.gd")
const Story=preload("res://scripts/campaign/carbon_story.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var story
var handle

func enter(id: String):
	c.model.data.five_day.history=Rules.catalog().keys().slice(0,Rules.catalog().keys().find(id))
	Rules.enter(c.model,id)
	c.five_day.initialize_event()
	c.five_day.commit()
	await create_timer(.42).timeout

func face():
	var d=handle.global_position-p.camera.global_position
	p.yaw=atan2(-d.x,-d.z)
	p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	await create_timer(.32).timeout

func book(name: String) -> bool:
	await tap(KEY_J)
	await create_timer(.19).timeout
	print("EAR ",name," spot=",story.spot," phase=",story.phase," position=",p.global_position-c.ORIGIN," slot=",handle.global_position-c.ORIGIN," read=",story.can_read()," modal=",c.modal_key)
	if not check(c.panel.visible and c.modal_key==Story.MODAL and is_instance_valid(story.page),name): return false
	return true

func action(name: String) -> bool:
	if not check(is_instance_valid(story.page) and story.page.buttons.has(name),"available: "+name): return false
	await click(story.page.buttons[name])
	await create_timer(.21).timeout
	return true

func drill():
	await create_timer(.6).timeout
	story=c.five_day.carbon
	handle=story.slot.fitting
	if not await book("first page opens from a fresh room"): return
	await capture("notebook")
	check(story.page.pages.size()==1 and "take" not in story.page.buttons,"no later pages or early choice")
	if not await action("close"): return
	for verb in ["take","copy"]:
		var r=Record.receipt(c.model.data,verb)
		c.model.fact(r[0],r[1],r[2])
	var token=c.member_tokens[1]
	Story.Physical.bag(c.model.data,token).flashlight=1
	await enter("D2-02")
	p.global_position=c.Layout.home_point(c,"EntryInside","HouseA")
	p.velocity=Vector3.ZERO
	await create_timer(.48).timeout
	await face()
	c.campaign_inventory.equip("flashlight")
	await create_timer(.46).timeout
	if not p.flashlight: await tap(KEY_F)
	check(Story.lit(p),"actual beam lit")
	c.request(Story.ACTION,"listen")
	check(story.watch.is_empty(),"cannot bypass the light check")
	if not await book("light warning"): return
	check(not story.page.buttons.has("listen") and story.page.torch,"lighting feedback precedes the listen button")
	var initial=c.public.five_day.done.duplicate()
	if not await action("inquiry"): return
	check(c.inquiry.level==1 and story.page.current().title==c.goal_text() and "柜台" in c.goal_text(),"notebook shows the next lead in place")
	if not await action("inquiry"): return
	check(c.inquiry.level==2 and not story.page.buttons.has("inquiry") and "外套" in story.page.current().title and c.public.five_day.done==initial,"concrete help never takes the coat or changes the route")
	var target=story.page.current().route
	if not await action("track"): return
	check(not c.panel.visible and c.handbook.tracked_place==target and c.handbook.tracked_event=="D2-02","journal tracking uses the walking destination")
	if not await book("tracking"): return
	check(story.page.current().tracked,"same route highlighted on reopening")
	if not await action("track"): return
	check(c.handbook.tracked_place=="","cancel tracking does not cancel the job")
	if p.flashlight: await tap(KEY_F)
	await create_timer(.35).timeout
	await face()
	if not await book("second sheet"): return
	await capture("receipt")
	if not await action("listen"): return
	if not check(story.watch.get("actor",0)==p.peer_id and not c.panel.visible,"listen begins in world"): return
	var snap=c.network_view(c.public)
	check(snap.slot_watch.keys().size()==2 and snap.slot_watch.actor==p.peer_id and not c.model.data.has("slot_watch"),"only a temporary public clock, no save or member token")
	c.request(Story.ACTION,"heard")
	check(not c.model.has_fact(Record.KNOCK),"cannot send completion")
	p.yaw+=PI
	await create_timer(.31).timeout
	check(story.watch.is_empty() and not c.model.has_fact(Record.KNOCK),"turning interrupts; leaves sheet available")
	await face()
	var at=p.global_position
	p.global_position=c.Layout.home_point(c,"Visitor","HouseA")
	await create_timer(.3).timeout
	await face()
	c.request(Story.ACTION,"listen")
	check(story.watch.is_empty(),"porch side cannot listen through the door")
	p.global_position=at
	await create_timer(.28).timeout
	await face()
	if not await book("may try again"): return
	if not await action("listen"): return
	if not check(not story.watch.is_empty(),"resumed from zero"): return
	var began=story.watch.at
	var limit=Time.get_ticks_msec()+18000
	var images=[]
	while not story.watch.is_empty() and Time.get_ticks_msec()<limit:
		var elapsed=float(c.public.total_time)-float(began)
		for pair in [[1.33,"outside"],[4.71,"fingers"],[5.93,"behind"]]:
			if elapsed>=pair[0] and pair[1] not in images:
				check(c.prompt.text=="" and not c.crosshair.visible,"letter remains readable during knocks: "+pair[1])
				images.append(pair[1])
				await capture(pair[1])
		await process_frame
	if not check(Record.phase(c.public)=="carbon" and c.public.total_time-began>=Record.DURATION,"host counted the entire silence"): return
	check(not c.model.flag("home_door_open"),"no visitor admitted")
	await enter("D3-02")
	await face()
	if not await book("third sheet"): return
	await capture("third")
	var initial=int(c.model.data.supplies.parts)
	var held=int(Story.Physical.owned(c.public,1).get("parts",0))
	if not await action("seal"): return
	await tap(KEY_ESCAPE)
	check(c.panel.visible and story.page.pending=="" and not c.model.has_fact(Record.SEAL),"Esc undoes an unconfirmed choice")
	if not await action("strip"): return
	if not await action("confirm"): return
	check(c.model.data.supplies.parts==initial+1 and Story.Physical.owned(c.public,1).get("parts",0)==held+1,"one part goes to the actual operator")
	c.request(Story.ACTION,"strip"); c.request(Story.ACTION,"seal")
	check(c.model.data.supplies.parts==initial+1 and not c.model.has_fact(Record.SEAL),"no duplicate material and seal mutually exclusive")
	if c.panel.visible: c.close_panel()
	c.model.restore_checkpoint()
	c.sync_state()
	await create_timer(.5).timeout
	await face()
	if not check(Record.phase(c.public)=="decide" and c.model.data.supplies.parts==initial and Story.Physical.owned(c.public,1).get("parts",0)==held,"retry undoes both the grant and the receipt"): return
	if not await book("after retry"): return
	if not await action("seal"): return
	if not await action("confirm"): return
	check(Record.phase(c.public)=="sealed" and c.public.supplies.parts==initial and story.slot.installed.visible,"copper installed on the original moving leaf")
	check(not c.public.five_day.done and not c.model.flag("home_door_open"),"story, door and guest state independent")
	await capture("washer")
	print("NIGHT_ROUTE ",floor_test.checks.size()," checks; ",floor_test.failed," failures")
