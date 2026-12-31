extends "res://dev/qa_five_day_continuous.gd"
## Branches from authentic handoffs at D1-02, D1-04 or D2-04. No inserted messages.
const Slip=preload("res://scripts/campaign/lock_slip.gd")

func inspect_slip(label:String):
	var reading=p.arm_motion.lock_slip
	print("GLASS ",label," ",[reading.current,reading.text,reading.turn,reading.visible,reading.ink.get_shader_parameter("slip"),c.services.notifications.waiting,c.instrument.mode,c.instrument.meters,c.instrument.heading,c.phone_power.level(),game.pointer.focused,c.phone_power.preference("quiet"),p.inventory.equipped])
	await capture_endpoint(label)

func route():
	await step(42)
	if current_endpoint()=="D2-04":
		var feed=c.services.notifications
		if not check(feed.toast_page=="call" and feed.toast.title.text=="周师傅" and is_instance_valid(feed.toast.find_child("ContactAvatar",true,false)),"the known caller has his contact photo"): return
		await capture_endpoint("zhou-incoming")
		key(KEY_BACKSPACE); key(KEY_BACKSPACE,false); await step(10)
		check(feed.shelved and feed.toast_page!="call" and feed.waiting=="D2-04/call" and not c.public.five_day.done.has("call"),"silence the card without declining or answering")
	# Tab temporarily borrows the hands from a heavy pack. Use the
	# belt's empty-hand action first so the locked phone can stay out.
	if p.inventory.equipped not in ["phone","none"]:
		c.campaign_inventory.equip("none")
		await step(42)
		if not check(p.inventory.equipped=="none","stow the previous item before taking out the phone"): return
	if p.inventory.equipped!="phone":
		# Prepare the locked glass without opening the unread story thread.
		if current_endpoint()=="D1-02": c.handbook.open("home")
		else: key(KEY_TAB); key(KEY_TAB,false)
		await step(39)
		if not check(c.panel.visible and c.modal_key=="handbook","raise from a pocket"): return
		if not await ready_phone(): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false)
	await step(70)
	var model=p.arm_motion.item_models.phone
	var reading=p.arm_motion.lock_slip
	if not check(model.is_visible_in_tree() and reading.get_parent()==model.get_node("PhoneShell") and reading.clock.is_visible_in_tree(),"private glass under the live lock clock"): return
	var stand=c.social.handsets.get(p.peer_id)
	if is_instance_valid(stand):
		check(not is_instance_valid(stand.find_child("LockSlip",true,false)),"third person never sees a private notice")
	match current_endpoint():
		"D1-02":
			await inspect_slip("inbox")
			check(reading.current==Slip.SMS and reading.text=="3条短信" and reading.is_visible_in_tree(),"three unread messages without their contents")
			check(not c.public.five_day.done.has("sms"),"glancing never reads the messages")
			if not await phone("sms"): return
			await step(65)
			check(reading.unread(c.services)==0 and reading.current!=Slip.SMS,"read receipts clear the lock note")
			game.auto_watch=true
			await step(375)
			await inspect_slip("street")
			if not check(c.instrument.mode=="walk" and reading.current==Slip.LEG and reading.text==str(c.instrument.meters)+" m","navigating by the current leg"): return
			var before=reading.turn
			p.apply_mouse_look(Vector2(1.64,0)/game.sensitivity)
			await step(31)
			await inspect_slip("corner")
			check(reading.is_visible_in_tree() and absf(wrapf(reading.turn-before,-PI,PI))>1.2 and absf(wrapf(reading.turn-c.instrument.heading,-PI,PI))<.03,"arrow tracks a quarter turn")
		"D1-04","D2-04":
			await inspect_slip("receiver")
			var nameplate="陌生来电" if current_endpoint()=="D1-04" else "周师傅"
			check(reading.current==Slip.INCOMING and reading.text==nameplate and reading.is_visible_in_tree(),"ring without disclosing the later report number")
			if current_endpoint()!="D1-04": return
			if not await phone("incoming"): return
			await step(70)
			await inspect_slip("number")
			var issued=c.public.five_day.world.community_call
			if not check(issued.phase=="await_callback" and reading.current==Slip.RECEIPT and reading.text==str(issued.incident).right(4) and reading.is_visible_in_tree(),"repeat only the number spoken at the end"): return
			if not await phone("callback"): return
			await step(70)
			await inspect_slip("verified")
			check(c.public.five_day.world.community_call.phase=="complete" and reading.current not in [Slip.RECEIPT,Slip.INCOMING] and reading.text!=str(issued.incident).right(4),"callback clears the number")
		_: check(false,"start from D1-02, D1-04 or D2-04")
