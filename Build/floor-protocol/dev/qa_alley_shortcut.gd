extends "res://dev/qa_alley_escape.gd"
## Same charged-pack checkpoint, switchgear and pursuit as qa_alley_escape.
## Only the choice of route and the optional call from the box differ.
const PAD="five_alley_pad"
const SLIDE="garden_door_left"
const PORCH=Vector3(-9.2,.46,-32.32)
const CUT=[Vector3(-9.2,.46,-34.15),Vector3(-9.2,.15,-43.1),Vector3(-6.,.15,-46.35),Vector3(3.,.15,-46.45)]
const ROAD=Vector3(3.,.15,-48.8)
const ADVICE="等它亮了再拆。"
var callback=false
var trips=0
var meter=false

func glance(at: Vector3):
	var d=c.ORIGIN+at-p.camera.global_position
	p.yaw=atan2(-d.x,-d.z); p.pitch=atan2(d.y,Vector2(d.x,d.z).length())
	await step(5)

func leap(out: bool) -> bool:
	var a=c.five_day.alley
	var vault=c.fence_vault
	await aim(c.targets[PAD])
	await capture_endpoint("garden" if out else "roadside")
	var hit=vault.fence_hit(p)
	var hint=c.prompt.text
	print("PAD_AIM ",c.aim()," prompt=",hint," hit=",hit," at=",p.position-c.ORIGIN," stamina=",p.stamina)
	if not check(not hit.is_empty() and hit.collider.get_child(0).shape is BoxShape3D and c.aim()==PAD and a.pad.is_visible_in_tree(),"sight ray selects the cloth; vault ray selects the solid bay"): return false
	if not check(hint==vault.hint(p) and hint.count("空格")==1 and str(int(vault.COST)) in hint and not c.interaction_indicator.visible,"one native Space hint with its real cost"): return false
	var before=p.stamina
	key(KEY_SPACE); key(KEY_SPACE,false)
	var row=vault.sessions.get(p.peer_id,{})
	if not check(p.traversing and not row.is_empty() and row.start.distance_to(p.global_position)<.01,"Space starts a fresh vault: "+c.notice.text): return false
	key(KEY_SPACE); key(KEY_SPACE,false)
	if not check(is_equal_approx(before-p.stamina,vault.COST),"one charge on take-off despite a second Space"): return false
	var error=INF
	var cleared=false
	for i in ceili(vault.DURATION/DT)+12:
		if not vault.sessions.has(p.peer_id): break
		await step()
		var t=row.elapsed/vault.DURATION
		if t>=.17 and t<.32 and p.equipment.push.active and c.prompt.text.is_empty() and not c.interaction_indicator.visible:
			error=minf(error,p.equipment.hand_error)
			if out: snap("grip")
		if t>.5 and t<.72 and p.position.y>row.rail.y: cleared=true
	print("PAD_GRIP ",row.rail-c.ORIGIN," hand_error=",error," duration=",row.elapsed," paid=",before-p.stamina)
	if not check(error<.045 and row.rail.distance_to(a.pad.global_position)<.4 and cleared,"palms grip the exposed rail, feet clear it and no key prompt remains"): return false
	if not check(not p.traversing and not vault.sessions.has(p.peer_id) and is_equal_approx(row.elapsed,vault.DURATION) and p.stamina>=before-vault.COST-.01,"whole arc completed, no landing charge"): return false
	await step(8)
	trips+=1
	print("PAD_LANDING ",p.position-c.ORIGIN," supported=",c.residential_space.clear_position(c,p.position))
	return check(p.position.distance_to(c.ORIGIN+(ROAD if out else CUT.back()))<.6 and p.collision_mask==9 and c.residential_space.clear_position(c,p.position),"land on supported "+("street" if out else "garden"))

func bench(f: Dictionary):
	super.bench(f)
	var hud=c.interaction_indicator
	if hud.current.get("id","")!="isolate" or hud.current.get("status","")!="active": return
	if hud.dial.is_visible_in_tree() and hud.key_label.text=="E" and hud.current.progress>0. and hud.current.progress<1. and "回拨" not in hud.status_label.text:
		meter=true

func advice() -> Array:
	return c.public.dialogue_log.filter(func(row):return row.text==ADVICE and row.voice_source=="phone" and row.actor==p.peer_id)

func check_handoff() -> bool:
	# Exercise speech routing separately on a copy; never swap members, finish
	# work or inject a second voice into the route under test.
	var copy=c.State.new()
	copy.data=c.model.data.duplicate(true)
	var feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
	var member=c.member_tokens[p.peer_id]
	var one=feedback.record(copy,"D2-04","isolate","",{"id":11,"token":member},"five_alley_panel")
	var next=feedback.record(copy,"D2-04","isolate","",{"id":12,"token":"other-resident"},"five_alley_panel")
	var entry=copy.data.dialogue_log.back()
	return check(one.speech.is_empty() and not one.activity.is_empty() and next.speech.size()==1 and entry.actor==12 and entry.text==ADVICE and entry.voice_source=="phone","same member after reconnect keeps the receipt; a different operator hears the instruction")

func ring() -> bool:
	var a=c.five_day.alley
	await aim(c.targets.five_alley_panel)
	await step(6)
	await capture_endpoint("offer")
	var hud=c.interaction_indicator
	var status=hud.status_label
	if not check(a.offer() and status.is_visible_in_tree() and "按住 E" in status.text and "Tab 回拨周师傅" in status.text and hud.key_label.text=="E" and hud.title_label.text=="验电","the displayed hold indicator offers the optional call alongside E"): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(6)
	if not await ready_phone(): return false
	if c.handbook.page!="home":
		var back=c.panel_body.find_child("PhoneBack",true,false)
		if not check(is_instance_valid(back) and not back.disabled,"leave previous app"): return false
		back.pressed.emit(); await step(5)
	var receiver=c.panel_body.find_child("HandsetCall",true,false)
	if not check(is_instance_valid(receiver) and receiver.key==a.ONSITE and receiver.is_visible_in_tree() and receiver.verb=="回拨" and not receiver.button.disabled,"saved contact now dials back, not a second incoming ring"): return false
	await step(22); await capture_endpoint("return-call")
	key(KEY_E); key(KEY_E,false)
	for i in 150:
		await step()
		if c.dialogue_audio.current.get("text","")==ADVICE and c.actions.textbox.is_visible_in_tree(): break
	await step(20)
	await capture_endpoint("advice")
	print("CALL_RECEIPT ",advice()," current=",c.dialogue_audio.current)
	if not check(not game.ui_block and advice().size()==1 and c.dialogue_audio.current.get("text","")==ADVICE and c.actions.textbox.is_visible_in_tree(),"one audible instruction with the cabinet still in view"): return false
	if not check(not a.offer() and status.is_visible_in_tree() and "回拨" not in status.text and hud.key_label.text=="E" and c.public.five_day.done.keys()==["call"] and c.public.five_day.world.alley.step==0,"only the E hold remains; the phone did not complete a physical repair"): return false
	if not check_handoff(): return false
	callback=true
	return true

func walk(label: String,to: Vector3) -> bool:
	if label=="house inside before alley departure":
		var a=c.five_day.alley
		if not check(not a.offer() and c.public.five_day.messages.filter(func(row):return row.get("message_id","")==a.TIP_ID and "北门" in row.text and "黄垫" in row.text).size()==1,"one shortcut text and no remote callback in the kitchen"): return false
		await glance(c.targets[SLIDE].global_position-c.ORIGIN)
		await capture_endpoint("departure")
		if not await super.walk("kitchen to sliding door",point("back_door")): return false
		await aim(c.targets[SLIDE])
		if not check(c.aim()==SLIDE,"select the actual sliding door"): return false
		if not c.model.flag(SLIDE+"_open"):
			key(KEY_E); key(KEY_E,false)
			for i in 120:
				await step()
				if c.five_day.reinforcement.opening("back")>.99: break
		return check(c.model.flag(SLIDE+"_open") and c.five_day.reinforcement.opening("back")>.99,"the original rear exit opens")
	if not await super.walk(label,to): return false
	if label=="alley_panel" and not callback: return await ring()
	if label=="alley_panel" and c.public.five_day.done.has("isolate"):
		return check(advice().size()==1,"isolating does not replay this caller's advice")
	return true

func run_home() -> bool:
	await glance(c.five_day.alley.Saddle.MARK); await capture_endpoint("look-home")
	if not await super.walk("back across the street",c.ORIGIN+ROAD): return false
	if not await leap(false): return false
	for i in range(CUT.size()-2,-1,-1):
		if not await walk_line("yard home "+str(i),c.ORIGIN+CUT[i]): return false
	if not await walk_line("enter patio",c.ORIGIN+PORCH): return false
	if not await super.walk_line("inside the rear door",point("back_door")): return false
	if not check(journeys[-1].frames<90,"directly through the open patio door on return"): return false
	if not await close_door(SLIDE): return false
	return true

func walk_line(label: String,to: Vector3,sprint: bool=false,precision: float=.18) -> bool:
	if label!="house front threshold to alley": return await super.walk_line(label,to,sprint,precision)
	if not await super.walk_line("leave by patio",c.ORIGIN+PORCH): return false
	if not check(journeys[-1].frames<90,"directly through the open patio door on departure"): return false
	await glance(c.five_day.alley.Saddle.MARK); await capture_endpoint("patio")
	for i in CUT.size():
		if not await super.walk_line("yard out "+str(i),c.ORIGIN+CUT[i]): return false
		if i==1:
			await glance(c.five_day.alley.Saddle.MARK); await capture_endpoint("rail")
	return await leap(true)

func route():
	await super.route()
	if not failures.is_empty(): return
	check(trips==2 and callback and advice().size()==1,"same kerb both ways; one call, one voice")
	check(meter,"live E ring advances during isolation with no duplicate callback hint")
	check(c.State.FiveDay.other_exit_locked(c.public,SLIDE) and not c.public.flags.get(SLIDE+"_open",false),"third morning restores the original door seal")
