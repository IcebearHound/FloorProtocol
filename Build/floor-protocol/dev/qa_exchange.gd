extends "res://dev/qa_route_frames.gd"
## No teleport, fake key ownership, task writes or pre-filled inventory.
## Test both endpoints of one wire, then hand back to the ordinary route.
const Desk=preload("res://scripts/campaign/desk_exchange.gd")
var exchange
var carrier_at=Vector3.ZERO

func press(code: int):
	key(code); key(code,false)

func until(state: String,steps_allowed=310) -> bool:
	for i in steps_allowed:
		if is_instance_valid(exchange.view) and exchange.party.get("phase","")==state: return true
		await step()
	return check(false,"never reached "+state+" "+str(exchange.party))

func pending_receipt(phase: String) -> String:
	# Deliver the last host tick before the next receiver frame, as happens
	# with focus loss or a pending remote hang-up. No operator or flag writes.
	for i in 840:
		if exchange.party.get("phase","")!=phase: break
		if exchange.time_left<=.25:
			exchange.host_tick(.25)
			break
		await step()
	var receipt=str(exchange.party.get("receipt_key",""))
	if not check(not receipt.is_empty() and exchange.party.phase==phase,"host waits for the open handset at "+phase): return ""
	exchange.request(p.peer_id+13,receipt,exchange.party.station)
	c.request(exchange.ACTION,"pulse:"+str(exchange.party.serial),exchange.party.station)
	if not check(exchange.party.get("receipt_key","")==receipt,"neither another peer nor an old pulse confirms "+phase): return ""
	return receipt

func take(station: String) -> bool:
	if not check(c.targets.has(station),"actual extension bound: "+station): return false
	var at=point(station)
	print("EXTENSION ",station," ",at-c.ORIGIN," aim at ",c.targets[station].global_position-c.ORIGIN)
	if not await walk("at "+station,at): return false
	await aim(c.targets[station])
	await capture_endpoint(station)
	if not check(c.aim()==station,"handset in reach; ray: "+c.aim()): return false
	carrier_at=p.global_position
	press(KEY_E)
	if not await until("ready",120): return false
	await step(6)
	await capture_endpoint(station+"-dial")
	return check(game.ui_block and not c.panel.visible and exchange.view.camera.current and exchange.party.station==station,"local camera, no document panel")

func put(code=KEY_ESCAPE) -> bool:
	press(code); await step(32)
	if not check(not game.ui_block and p.camera.current and not is_instance_valid(exchange.view) and exchange.party.is_empty(),"handset returned, player has control"): return false
	return check(p.global_position.distance_to(carrier_at)<.09,"actor did not move through the cabinet")

func press_dial(at: Vector2,pressed: bool):
	var e=InputEventMouseButton.new()
	e.position=at; e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT; e.pressed=pressed
	root.push_input(e,true)

func hole(i: int,drag=false) -> bool:
	var dial=exchange.view
	var start=Desk.Cast.direction(i)*Desk.Cast.RING+Vector3.UP*.005
	var at=dial.screen(start)
	if not check(dial.hit_test(at)==i,"screen ray reaches physical hole "+str((i+1)%10)): return false
	var motion=InputEventMouseMotion.new()
	motion.position=at; motion.global_position=at
	root.push_input(motion,true)
	press_dial(at,true)
	if drag:
		for j in range(1,19):
			at=dial.screen(start.rotated(Vector3.UP,-j*Desk.Cast.travel(i)/18.))
			var move=InputEventMouseMotion.new()
			move.position=at; move.global_position=at
			move.button_mask=MOUSE_BUTTON_MASK_LEFT
			root.push_input(move,true)
			await step(2)
		await capture_endpoint("finger")
		if not check(absf(dial.drag_angle-Desk.Cast.travel(i))<.03,"finger reaches the metal stop"): return false
	press_dial(at,false)
	await step(7)
	return check(exchange.party.get("phase","")=="wheel" and exchange.party.index==i,"click or release winds the selected digit")

func phone_opening() -> bool:
	var ok=await super.phone_opening()
	if not ok:
		print("OPENING_BLOCK ",c.handbook.page," notice=",c.services.notifications.toast_sender," guided=",is_instance_valid(c.five_day.phone_intro.overlay))
		await capture_endpoint("opening-block")
	return ok

func phone(task_id: String) -> bool:
	if task_id!="callback": return await super.phone(task_id)
	if not take_is_available(): return false
	if not await take(Desk.HALL): return false
	var start=c.social.cents()
	var peer=p.peer_id
	var wire=exchange.party
	c.request(exchange.ACTION,"07",Desk.HALL)
	c.request(exchange.ACTION,str(wire.serial)+":0:0",Desk.BED)
	exchange.request(peer+13,str(wire.serial)+":0:0",Desk.HALL)
	if not check(wire.phase=="ready" and not c.public.five_day.done.has("callback"),"wrong endpoint, wrong peer and whole-number requests do nothing"): return false
	press(KEY_8)
	if not await until("busy"): return false
	if not check(not c.model.has_fact("five_repair_callback"),"wrong digit returns busy, never an approval"): return false
	press(KEY_F)
	if not await until("ready"): return false
	press(KEY_0); press(KEY_7)
	if not await until("connect"): return false
	var previous=await pending_receipt("connect")
	if previous.is_empty(): return false
	press(KEY_F)
	c.request(exchange.ACTION,previous,Desk.HALL)
	if not await until("ready"): return false
	if not check(not c.public.five_day.done.has("callback") and not c.model.has_fact("five_repair_callback"),"reset and a delayed connect receipt do not verify the repair"): return false
	press(KEY_0); press(KEY_7)
	await step(11); await capture_endpoint("spring")
	if not await until("verified"): return false
	await step(22); await capture_endpoint("order")
	if not check(c.public.five_day.done.has("callback") and not c.public.five_day.done.has("admit") and not c.public.flags.get("home_door_open",false),"calling back never opens the door"): return false
	var fact=c.public.evidence.five_repair_callback
	if not check(fact.source.begins_with("玄关座机") and fact.text.contains(c.public.five_day.codes.repair) and c.social.cents()==start,"registered receipt for this campaign, wallet unchanged"): return false
	if not check(c.public.dialogue_log.any(func(row): return row.get("speaker","")=="物业值班员 · 原号码" and row.get("voice_source","")=="phone"),"confirmed by the original duty officer"): return false
	await step(150)
	return await put(KEY_ESCAPE)

func take_is_available() -> bool:
	return check(exchange.verify(c.public.five_day),"slip is actually legible before callback")

func capture_endpoint(tag: String="endpoint"):
	await super.capture_endpoint(tag)
	if tag!="aunt-sms": return
	var messages=c.handbook.phone.apps.chat_body
	var pin=messages.get_child(1).find_child("EarlierNumber",true,false)
	if not check(is_instance_valid(pin) and pin.is_visible_in_tree() and pin.tail==str(c.public.five_day.codes.parcel).right(4),"only the 11:01 parcel has the earlier audio"): return
	if not check(messages.find_children("EarlierNumber","Button",true,false).size()==1,"one report, not three repeated controls"): return
	if not await sms_real_click("EarlierNumber"): return
	await step(6)
	if not check(pin.audio.playing and pin.audio.get_playback_position()>0. and not c.public.five_day.done.has("parcel"),"tap that bubble to hear its own recording without moving the parcel"): return
	await super.capture_endpoint("matched")
	if not await sms_real_click("EarlierNumber"): return
	check(not pin.audio.playing,"tap again to release the line")

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="question" and current_endpoint()=="D1-02":
		var greet=c.five_day.invitation.welcome
		for i in 140:
			if exchange.inside_rang: break
			await step()
		if not check(exchange.inside_rang and is_instance_valid(greet),"having heard 101, the occupied line rings behind the door"): return false
		for i in 42:
			if greet.startled<0. or greet.startled>=.44: break
			await step()
		if greet.startled>0.:
			if not check(greet.flinch(.076)>.65,"her eyes leave the box for the sound behind her"): return false
			await capture_endpoint("overheard")
		await step(77)
	return await super.physical(task_id,move_to_station)

func route():
	exchange=c.five_day.exchange
	if not check(current_endpoint()=="D1-01" and not c.public.five_day.done.has("slip"),"start before the service call"): return
	if not await take(Desk.BED): return
	for i in 10:
		var d=exchange.view
		if not check(d.hit_test(d.screen(Desk.Cast.direction(i)*.0784))==i,"ink and hole agree "+str((i+1)%10)): return
	if not await hole(9,true): return
	if not await until("ready"): return
	if not await hole(6): return
	if not await until("play"): return
	await step(21); await capture_endpoint("tomorrow")
	if not check(not c.model.has_fact(exchange.FUTURE) and not c.public.five_day.done.has("callback"),"future audio first, no premature receipt"): return
	if not await until("end",620): return
	if not check(c.model.has_fact(exchange.FUTURE) and c.public.evidence[exchange.FUTURE].advance==str(c.public.five_day.codes.parcel).right(4),"08:00 call matches future parcel, not the whole pickup code"): return
	if not check(not c.model.data.has("exchange") and not c.model.data.five_day.world.has("exchange"),"saved campaign has no open circuit"): return
	press(KEY_F); await step(24)
	press(KEY_1); press(KEY_0); press(KEY_1)
	if not await until("play",365): return
	var delayed=await pending_receipt("play")
	if delayed.is_empty(): return
	if not await put(): return
	if not check(not c.model.has_fact(exchange.OTHER),"hanging up early does not save an unheard reply"): return
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")=="D1-01": return
	if not await take(Desk.BED): return
	c.request(exchange.ACTION,delayed,Desk.BED)
	if not check(not c.model.has_fact(exchange.OTHER) and exchange.party.phase=="ready","hanging up invalidates the previous playback receipt"): return
	press(KEY_1); press(KEY_0); press(KEY_1)
	if not await until("end",840): return
	if not check(c.model.has_fact(exchange.OTHER),"the other voice is preserved"): return
	if not await put(): return
	var pages=c.services.notifications
	if not check(not pages.toast_sender.begins_with("fact:exchange_") and not pages.pending.any(func(row): return str(row[4]).begins_with("fact:exchange_")),"the recording never redirects the next Tab to the archive"): return
	await super.route()
