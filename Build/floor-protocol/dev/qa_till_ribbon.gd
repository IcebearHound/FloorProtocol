extends "res://dev/qa_five_day_continuous.gd"
## Resume the actual D1 checkout; keep the original conversation, power,
## beam, timer, angles, authority checks and choice. Don't spawn anyone.
var heard=[]
func trace_window():
	var sound=c.dialogue_audio
	var talk=sound.current
	var voice=sound.current_voice
	if talk.get("station","")!="five_shop_window" or heard.has(talk.text): return
	if not is_instance_valid(voice) or not voice.player.playing: return
	var source=sound.Origin.resolve(c,talk)
	if not source.get("available",false) or not voice.player is AudioStreamPlayer3D: return
	var file=sound.Voice.recording(sound.Voice.lookup(talk.speaker,talk.text))
	if source.at.distance_to(voice.player.global_position)<.15 and voice.player.stream.resource_path==file:
		print("GLASS_VOICE ",talk.source_key," ",file," at ",voice.player.global_position-c.ORIGIN)
		if talk.source_key=="shop_staff":
			var shift=c.five_day.visitors.clerk.shift
			var marker=c.map.get_node("Buildings/SixTwelve/Shopkeeper")
			check(source.at.is_equal_approx(marker.global_position+Vector3.UP*1.4),"a talking cashier retains the authored acoustic origin")
			check(is_instance_valid(shift) and source.avatar==shift.actor and is_instance_valid(sound.articulation.current) and sound.articulation.current==shift.actor.detailed_face,"the reply reaches Xu's face, not the guest or a marker")
		heard.append(talk.text)
func route():
	if not check(current_endpoint()=="D1-05" and c.public.five_day.done.has("flashlight") and not c.public.five_day.done.has("receipt"),"resume at the counter, no sales evidence"): return
	var till=c.targets.five_shop_register
	var ribbon=c.five_day.visitors.receipt
	if not await wait_actor("shop_customer","trading"): return
	var first_line=int(c.public.five_day.world.actors.shop_customer.get("shop_line",0))
	process_frame.connect(trace_window)
	await aim(till); await step(11)
	if not check(not ribbon.is_visible_in_tree() and not ribbon.display and not c.public.five_day.done.has("receipt"),"no floating answer or ticket before the exchange"): return
	await capture_endpoint("before-sale")
	if not check(point("shop").x>c.targets.shop.global_position.x+2. and point("shop_register").x>till.global_position.x+1.,"route stays on the public side of the till on both visits"): return
	if not await walk("shop_window",point("shop_window")): return
	await aim(c.targets.five_shop_window)
	if not p.flashlight:
		dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(4)
	if not check(p.effective_flashlight(),"actual flashlight in hand"): return
	var shopper=c.five_day.actors.shop_customer
	var bag=shopper.get_node("ShopEvidenceBag")
	await step(17)
	var seq=c.five_day.visitors.shop_sequence
	print("CUSTOMER ",shopper.global_position-c.ORIGIN," bag ",bag.global_position-c.ORIGIN," lamp ",p.lamp.global_position-c.ORIGIN," person ",p.global_position-c.ORIGIN," aim ",c.aim())
	if not check(c.five_day.hint("five_shop_register").is_empty() or ribbon.visible,"no instruction for an unprinted sale"): return
	if not check(seq.bag_lit(p) and seq.across_glass(p,bag) and bag.sack.get_node("Cell0").is_visible_in_tree() and bag.sack.get_node("Cell1").is_visible_in_tree(),"beam crosses the pane and hits an actual pair of dry cells"): return
	var stance=p.global_position
	await capture_endpoint("evidence")
	await aim(till); await step(13)
	if not check(not seq.bag_lit(p) and p.global_position.distance_to(stance)<.1 and -p.lamp.global_basis.z.dot((bag.global_position-p.lamp.global_position).normalized())<cos(deg_to_rad(38.)),"lighting the counter never counts as observing the bag"): return
	if not await physical("bag"): return
	await capture_endpoint("battery-bag")
	process_frame.disconnect(trace_window)
	var expected=seq.LINES.slice(first_line).map(func(line): return line[1])
	if not check(heard==expected,"remaining storefront replies sound in order from either side of the glass: "+str(heard)): return
	var tray=c.services.notifications
	var history=tray.entries.filter(func(row): return row.page=="dialogue" and row.body=="今天就卖了你这一支。")
	if not check(history.size()==1 and tray.toast_page!="dialogue","last audible reply is archived exactly once, never copied into a banner"): return
	if not check(c.visible_completion_receipt().get("id","")=="bag" and c.milestone_receipt.main.text=="袋里只有两节电池","the field readback confirms what the player saw, not another direction"): return
	if not check(ribbon.visible and ribbon.stand and not ribbon.display.visible and not c.public.five_day.done.has("receipt"),"sale feeds out without taking attention or awarding a fact"): return
	if not await walk("till",point("shop_register")): return
	await aim(till)
	await step(21)
	var at=ribbon.global_position
	print("PLATEN ",at-c.ORIGIN," target=",till.global_position-c.ORIGIN," player=",p.global_position-c.ORIGIN," hit=",c.aim())
	if not check(ribbon.display.is_visible_in_tree() and ribbon.stand.get_active_material(0).albedo_texture==ribbon.display.texture and ribbon.stand.scale.y>.995 and at.distance_to(till.global_position)<.135,"curved paper and magnifier use the same print on the actual slot"): return
	var gaze=shopper.global_basis.z.dot((p.global_position-shopper.global_position).normalized())
	if not check(gaze>.992 and shopper.global_basis.z.x<-.045,"guest follows the actual buyer as they lean towards the till"): return
	await capture_endpoint("till-paper")
	await aim(c.targets.five_shop_window)
	await step(8)
	if not check(not ribbon.display.visible,"look away hides the close-up"): return
	if not await physical("receipt"): return
	await aim(till); await step(15)
	if not check(ribbon.display.visible and c.public.five_day.done.has("receipt"),"recheck the slip after the authority confirms"): return
	await capture_endpoint("till-verified")
	if not check(not c.public.five_day.done.has("refuse") and shopper.visible,"customer is still waiting when you turn back from the receipt"): return
	if not await physical("refuse"): return
	await capture_endpoint("slip-away")
	if not await wait_actor("shop_customer","departed"): return
	check(not ribbon.display.visible,"no sale prompt over the departing customer")
	for task in ["paper_map","store","rest"]:
		if not await physical(task): return
	check(c.public.five_day.event=="D2-01","return to the house with the working torch and map")
