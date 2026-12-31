extends "res://dev/qa_five_day_continuous.gd"
## Isolated D2-02 fixture: a paid order and both courier types are supplied.
## Movement, observation, callback, rejection, claim and the parcel surfaces
## use the real scene. This does not validate checkout or random sampling.
const Module=preload("res://scripts/campaign/five_day_delivery.gd")
func route():
	var del=c.five_day.delivery
	var f=c.model.data.five_day
	var ledger=Module.state(c.model.data)
	if not check(ledger.orders.is_empty() and f.event=="D2-02","fixture after both regular deliveries"): return
	if not await walk("inside front door",point("home_door")+Vector3(0,0,-.9)): return
	await aim(c.targets.home_door)
	if c.model.flag("home_door_open"): key(KEY_E); key(KEY_E,false); await step(103)
	if not await walk("viewer",point("visitor")): return
	var row={"id":1,"number":"HY-EX-"+str(f.codes.order)+"-001","day":1,"delivery_day":2,"goods":{"battery":1},"paid":int(Module.Catalog.DEFINITIONS.battery.price)+Module.SHIPPING,"status":"station","attempts":0}
	ledger.serial=1; ledger.orders.append(row)
	if OS.get_environment("FLOOR_PROTOCOL_STATION_PICKUP")=="1":
		await at_counter(del,row)
		return
	for kind in ["food","paper"]:
		del.launch(c.model,row)
		ledger.visit.mimic=kind=="food"; ledger.visit.box="旧食品保温箱" if ledger.visit.mimic else "灰纸箱"
		c.five_day.commit()
		await step(15)
		if not await wait_actor(Module.ACTOR,"waiting"): return
		await aim(c.targets.home_door)
		key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(26)
		var lens=c.actions.lens
		if not check(lens.visible and is_instance_valid(lens.ticket),"real optical surface for "+kind): return
		for i in 300:
			if c.public.five_day.delivery.visit.get("examined",false): break
			await step()
		var screen=c.actions.camera.unproject_position(lens.ticket.global_position)/root.get_visible_rect().size
		print("POSITION ",screen," facing ",lens.ticket.global_basis.z.normalized().dot((c.actions.camera.global_position-lens.ticket.global_position).normalized()))
		await capture_endpoint("extra-"+kind)
		if not check(ledger.visit.examined and not c.public.five_day.delivery.visit.has("mimic"),"sight records the original label without revealing identity"): return
		key(KEY_SHIFT)
		for i in 23: await process_frame
		await capture_endpoint("zoom-"+kind)
		key(KEY_SHIFT,false)
		if not check(lens.ticket.text==("速冻披萨" if kind=="food" else row.number),"label matches its box"): return
		var before=int(c.public.get("dialogue_serial",0))
		var words=Module.question(ledger.visit)
		key(KEY_3); key(KEY_3,false); await step(4)
		var log=c.public.dialogue_log
		if not check(ledger.visit.get("asked",false) and not ledger.visit.checked and int(c.public.dialogue_serial)==before+2 and log[-2].text==words and log[-1].source_key==Module.ACTOR,"one question to the actual courier, not a callback or claim"): return
		for frame in 1000:
			if not c.dialogue_audio.door_busy(): break
			await step()
		await step(2)
		key(KEY_ENTER); key(KEY_ENTER,false); await step(32)
		if not check(ledger.visit.checked and c.actions.textbox.speaker.text=="驿站 · 电话","Enter calls original station"): return
		await capture_endpoint("callback-"+kind)
		if kind=="food":
			key(KEY_2); key(KEY_2,false); await step(23)
			if not check(row.status=="station","2 rejects and retains existing bill"): return
			await exit_dialogue()
			if not await wait_actor(Module.ACTOR,"left"): return
			await step(35)
		else:
			await exit_dialogue()
			retained_parcel()
			await aim(c.targets.home_door)
			key(KEY_E); key(KEY_E,false); await step(88)
			if not check(c.model.flag("home_door_open"),"opening after genuine callback"): return
			if not await walk("parcel",point(Module.PACKAGE)): return
			await aim(del.label)
			await step(4)
			print("AIM ",c.aim()); await capture_endpoint("ground")
			key(KEY_E); key(KEY_E,false); await step(10)
			check(row.status=="claimed","aim at printed slip to take extra package")

func retained_parcel():
	# Exercise the next morning's actual option collector against a detached
	# snapshot. Keep the physical D2 claim below as a separate acceptance.
	var saved=c.public
	c.public=saved.duplicate(true)
	var f=c.public.five_day
	c.public.day=3; f.event="D3-01"; f.done={}; f.branches.erase("donation")
	f.world.actors[Module.ACTOR].phase="left"
	f.world.actors.hospital_logistics={"phase":"waiting"}
	var rows=c.actions.collect("visitor",true)
	check(rows.any(func(row):return row.value=="D3-01/ask") and not rows.any(func(row):return row.action=="five_delivery"),"a delivered box cannot take over the hospital caller's opening question")
	f.done.ask=true; f.done.hospital=true
	rows=c.actions.collect("visitor",true)
	check(rows.any(func(row):return row.value=="D3-01/decline") and not f.delivery.visit.is_empty(),"after the callback the cloth decision and prior shipment both survive")
	c.public=saved
	c.actions.collect("visitor",true)

func at_counter(del,row: Dictionary):
	c.five_day.commit(); await step(16)
	if not await walk_target("counter",Module.PICKUP,point(Module.PICKUP)): return
	await aim(del.station_label)
	for i in 195:
		if row.get("station_examined",false): break
		await step()
	await capture_endpoint("desk")
	if not check(row.get("station_examined",false),"physical label at the counter can be seen"): return
	print("PICKUP ",c.aim()," offset ",del.station_label.global_position-c.targets[Module.PICKUP].global_position," facing ",del.station_label.global_basis.z.normalized().dot((p.camera.global_position-del.station_label.global_position).normalized()))
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(18)
	if not check(c.panel.visible and c.modal_key==Module.PICKUP,"read full slip from the actual label"): return
	await capture_endpoint("paper")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(6)
	key(KEY_E); key(KEY_E,false); await step(19)
	check(row.status=="claimed","E takes the observed order at original desk")
