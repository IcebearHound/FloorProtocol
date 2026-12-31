extends "res://dev/qa_field_instruments.gd"
## Native input over the first six real stacks, without generating supplies.
const Dial=preload("res://scripts/campaign/field_belt.gd")

func check_dial():
	var quick=["water","energy_bar","phone","chocolate","compressed_biscuit","energy_drink"]
	var stock={}
	for key in quick: stock[key]=2
	var items=Dial.ring(quick,stock)
	check(Dial.display_order(items,quick,stock)==["none"]+quick,"all six occupied slots in order, including Tab")
	check(Dial.next(items,"energy_bar",1)=="chocolate" and Dial.next(items,"none",-1)=="energy_drink","Tab is display-only, reverse wraps")
	for key in Dial.NIGHT: stock[key]=1
	var night=Dial.display_order(Dial.ring(["phone"],stock,true),["phone"],stock)
	check(night==["none","phone"]+Dial.NIGHT,"no clipping the night list to the home belt")
	for count in [2,7,night.size()]:
		var fits=true
		var previous=Vector2.ZERO
		for i in count:
			var at=Dial.HUB+Vector2.from_angle(Dial.angle_at(i,count))*Dial.RADIUS
			fits=fits and at.y<Dial.HUB.y and at.x>previous.x and at.x<Dial.HUB.x*2.
			if i: fits=fits and at.distance_to(previous)>40.
			previous=at
		check(fits,"separate left-to-right targets on the upper arc: "+str(count))

func wheel(direction: int,amount=1.):
	var down=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_WHEEL_DOWN if direction>0 else MOUSE_BUTTON_WHEEL_UP
	down.factor=amount; down.pressed=true
	root.push_input(down,true)
	var up=down.duplicate(); up.pressed=false; root.push_input(up,true)

func settled(target: String):
	# Render readback can take longer than a whole equip. The belt runs on
	# real input time, not the accumulated physics delta of the previous frame.
	var b=c.campaign_inventory.belt
	var preview=b.choice
	var limit=Time.get_ticks_msec()+1300
	while (b.deadline or p.inventory.equipped!=target) and Time.get_ticks_msec()<limit:
		await process_frame
	if p.inventory.equipped!=target:
		print("BELT wanted ",target," preview ",preview," hand ",p.inventory.equipped," action ",p.inventory.action," busy ",p.inventory.busy(p)," allowed ",b.allowed(c,p)," quick ",c.campaign_inventory.quick)

func check_closeup(target: String):
	var limit=Time.get_ticks_msec()+1500
	while (p.held_item.current!=target or p.held_item.phase!="ready") and Time.get_ticks_msec()<limit:
		await process_frame
	var arms=p.arm_motion
	var drawing=target!="none"
	var mode=SubViewport.UPDATE_ALWAYS if drawing else SubViewport.UPDATE_DISABLED
	check(p.held_item.current==target and p.held_item.phase=="ready" and arms.overlay.visible and arms.view_camera.current,"ready equipment lens: "+target)
	check(arms.surface.visible==drawing and arms.viewport.render_target_update_mode==mode,"composite and equipment world switch together: "+target)
	if drawing: check(arms.item_models.has(target) and arms.item_models[target].visible,"returning item is in the live close-up: "+target)

## A partial latch is persistent work, not a permanent lock on both hands.
func interrupted_work():
	var inv=c.campaign_inventory
	var dial=inv.belt
	var w=c.five_day
	c.State.FiveDay.enter(c.model,"D4-02")
	c.public=c.model.public_view()
	w.initialize_event()
	c.public=c.model.public_view()
	await create_timer(.75).timeout
	inv.assign("quick",0,{"item":"food"})
	inv.assign("quick",1,{"item":"aid"})
	var stock=inv.contents().duplicate()
	var serial=p.inventory.serial
	wheel(1)
	if not check(dial.is_visible_in_tree() and dial.choice=="food","wheel reaches first occupied pocket before work"): return
	dial.cancel()
	var latch={"actor":p.peer_id,"station":"five_board_latch","progress":.16}
	c.model.data.five_day.holds.board_latch=latch.duplicate()
	c.public=c.model.public_view()
	w.hold_event="D4-02"; w.local_hold="board_latch"
	wheel(1)
	check(not dial.visible and p.inventory.serial==serial,"no swap during latch operation")
	# No key is held. Let the regular world tick stop the local attempt.
	await physics_frame; await physics_frame
	if not check(w.local_hold.is_empty() and c.public.five_day.holds.get("board_latch")==latch,"release retains progress only"): return
	wheel(1); wheel(1)
	if not check(dial.is_visible_in_tree() and dial.choice=="aid" and dial.arc_items==["none","food","aid"],"release restores the whole wheel despite saved work"): return
	await settled("aid")
	check(p.inventory.equipped=="aid" and p.inventory.serial==serial+1,"one equip after release")
	if DisplayServer.get_name()!="headless": await capture("field-latch")
	wheel(-1)
	await settled("food")
	check(p.inventory.equipped=="food" and inv.contents()==stock and c.model.data.five_day.holds.get("board_latch")==latch,"reverse keeps progress and stock intact")

# Deliver the second edge in the same input pass. Waiting a rendered frame
# before T/G/right-click would let a slow machine miss the preview entirely.
func pending_actions():
	var inv=c.campaign_inventory
	var stock=inv.contents().duplicate()
	p.health=p.max_health()-35.
	var health=p.health
	for code in [KEY_ESCAPE,KEY_G,KEY_T,KEY_E,MOUSE_BUTTON_RIGHT]:
		inv.equip("aid")
		await settled("aid")
		await create_timer(.5).timeout
		if not check(inv.has_inventory_use("aid") and p.inventory.equipped=="aid","old stack is usable medicine"): return
		var serial=p.inventory.serial
		wheel(-1)
		if not check(inv.belt.deadline>0 and inv.belt.choice=="repair_pliers","preview a different occupied stack"): return
		for down in [true,false]:
			if code==MOUSE_BUTTON_RIGHT:
				var event=InputEventMouseButton.new()
				event.button_index=MOUSE_BUTTON_RIGHT; event.pressed=down
				root.push_input(event,true)
			else:
				root.push_input(preload("res://dev/pointer_phone_input.gd").field_event(code,down),true)
		if code==KEY_ESCAPE:
			check(not inv.belt.visible and not c.paused and not c.panel.visible and p.inventory.equipped=="aid" and p.inventory.serial==serial,"Esc cancels only the pending wheel")
		else:
			await settled("repair_pliers")
			check(p.inventory.equipped=="repair_pliers" and p.inventory.serial==serial+1,"one change, no old-stack action: "+str(code))
		check(inv.contents()==stock and p.health==health,"no stale dose or dropped item: "+str(code))

	# A partially spent bank has a separate, earlier E handler. Exercise
	# both mapped paths before the next rendered frame can settle the belt.
	var profile=c.phone_power.ensure(p.peer_id)
	profile.bank_uses=1; profile.source=""; profile.level=37.
	inv.reconcile()
	for source in [&"field_mouse",&"field_pad"]:
		inv.belt.cancel()
		inv.equip("powerbank")
		await settled("powerbank")
		await create_timer(.5).timeout
		if not check(c.phone_power.ready_bank(p),"opened bank ready for E"): return
		wheel(-1)
		var next=inv.belt.choice
		if not check(inv.belt.deadline>0 and next!="powerbank","preview leaving the power bank"): return
		for down in [true,false]:
			var event=preload("res://dev/pointer_phone_input.gd").field_event(KEY_E,down)
			event.set_meta(source,true)
			root.push_input(event,true)
		if not check(inv.belt.deadline==0 and profile.bank_uses==1 and profile.source=="","mapped E confirms only the new hand: "+str(source)): return
		await settled(next)
		check(p.inventory.equipped==next and c.five_day.local_hold.is_empty(),"no old-stack charge or world hold on release")

func stowed_actions():
	var inv=c.campaign_inventory
	inv.belt.cancel()
	var stock=inv.contents().duplicate()
	inv.assign("quick",0,{"item":"food"})
	await tap(KEY_1)
	await settled("food")
	if not check(inv.has_inventory_use("food") and p.inventory.equipped=="food" and "phone" in inv.order,"usable soup on the first key, handset in the bag"): return
	inv.assign("quick",1,{"item":"battery"})
	inv.assign("quick",0,{"item":"battery"})
	check(inv.quick[inv.selected]=="battery" and inv.quick[1]=="food" and inv.use_target(p.inventory.equipped)=="food","the held meal wins over a same-frame belt swap")
	inv.assign("quick",0,{"item":"food"})
	wheel(-1)
	await settled("none")
	if not check(p.inventory.equipped=="none" and inv.quick[inv.selected]=="food" and inv.quick_cue("none").key.is_empty(),"stowing retires the old Use cue"): return
	await tap(KEY_T)
	if not check(inv.contents()==stock and p.inventory.equipped=="none","T cannot eat from a stowed pocket"): return
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	if not check(not c.panel.visible and p.inventory.equipped=="phone" and inv.use_target("phone")=="phone","reading an unbound phone never arms soup"): return
	# Bind the handset and press T before the next frame can update selected.
	inv.assign("quick",1,{"item":"phone"})
	check(inv.quick[inv.selected]=="food" and inv.quick[1]=="phone","old highlight still points at food")
	for down in [true,false]:
		root.push_input(preload("res://dev/pointer_phone_input.gd").field_event(KEY_T,down),true)
	await process_frame
	check(c.panel.visible and c.handbook.phone.device.raised and inv.contents()==stock,"same-frame T reopens the phone without spending food")

func drill():
	if "--interrupted-work" in OS.get_cmdline_user_args():
		await interrupted_work()
		print("FIELD_BELT interrupted checks=",floor_test.checks.size()," failures=",floor_test.failed)
		return
	check_dial()
	await create_timer(.75).timeout
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	var stock=inv.contents().duplicate()
	var packed=inv.order.duplicate()
	var quick=inv.quick.duplicate()
	var original=p.inventory.serial
	check(inv.use_target("none")=="phone","the initial phone shortcut remains available with empty hands")
	wheel(1); wheel(1)
	check(inv.belt.visible and inv.belt.choice=="aid" and p.inventory.serial==original,"fast flick previews two detents, no intermediate equip")
	var shown_items=inv.belt.detents.duplicate()
	if "phone" in quick and stock.has("phone"): shown_items.insert(1,"phone")
	check(inv.belt.arc_items==shown_items and shown_items.size()>3 and inv.belt.amounts==stock,"wheel previews the entire kit with actual quantities")
	check(inv.belt.get_global_rect().end.y<=inv.slots.get_global_rect().position.y,"wheel stays above the numbered rail")
	await settled("aid")
	check(p.inventory.equipped=="aid" and p.inventory.serial==original+1,"one equip at rest")
	await capture("field-aid")
	wheel(-1)
	await settled("repair_pliers")
	check(p.inventory.equipped=="repair_pliers","wheel selects personal cutters")
	wheel(-1)
	await tap(KEY_B)
	await create_timer(.32).timeout
	check(c.panel.visible and not inv.belt.visible and p.inventory.equipped=="repair_pliers","opening B cancels pending stow")
	check(not phone.dividers.tabs[1].disabled and phone.dividers.tabs[4].disabled,"cannot filter to absent story pieces")
	await capture("dividers")
	await click(phone.dividers.tabs[1])
	await capture("supplies")
	var shown=inv.bag_buttons.filter(func(b):return b.is_visible_in_tree())
	check(shown.size()==2 and shown.all(func(b): return b.item in ["water","food"]),"only food and water are projected")
	var water=inv.bag_buttons[packed.find("water")]
	await click(water)
	check(phone.selected_item=="water","click uses original slot index")
	var drag=TextureRect.new()
	drag.texture=inv.item_icon("water")
	water.force_drag({"kind":"bag","index":water.slot_index,"item":"water"},drag)
	if not check(root.gui_is_dragging(),"start an inventory drag"): return
	await tap(KEY_ESCAPE)
	if not check(not root.gui_is_dragging() and c.panel.visible and c.handbook.page=="inventory" and inv.order==packed and inv.quick==quick,"Esc cancels only the drag, preserving both slot lists"): return
	await tap(KEY_4)
	check(inv.quick[3]=="water" and not water.visible and phone.selected_item=="water","binding a filtered pocket promotes its stack")
	await click(phone.inventory_quick_slots[3])
	check(water.visible and water.item=="water" and inv.order==packed,"return restores exact cell in filter")
	await click(phone.dividers.tabs[2])
	check(phone.selected_item=="aid" and phone.inventory_bag_slots.filter(func(b): return b.visible).size()==1,"selected item follows filter")
	await tap(KEY_5)
	check(inv.quick[4]=="aid" and phone.dividers.current==0,"empty section returns to all")
	await tap(KEY_ESCAPE)
	await create_timer(.3).timeout
	wheel(1)
	check(inv.belt.detents==["none","aid"] and inv.belt.bindings[4]=="aid" and inv.belt.icons.aid!=null,"one bound stack keeps its real number and icon")
	await settled("aid")
	check(p.inventory.equipped=="aid" and inv.selected==4,"custom belt wins over automatic kit")
	wheel(-1)
	await settled("none")
	check(p.inventory.equipped=="none","empty hands without dropping")
	await check_closeup("none")
	wheel(1); await settled("aid")
	await check_closeup("aid")
	wheel(-1); await settled("none")
	await check_closeup("none")
	await tap(KEY_B)
	await create_timer(.3).timeout
	await click(phone.inventory_quick_slots[4])
	check(inv.order==packed and inv.quick==quick and inv.contents()==stock,"no consumed, reordered or duplicated items")
	await tap(KEY_ESCAPE)
	await create_timer(.2).timeout
	p.hidden=true
	wheel(1)
	check(not inv.belt.visible,"hiding cannot start a change")
	p.hidden=false
	await pending_actions()
	await stowed_actions()
	print("FIELD_BELT checks=",floor_test.checks.size()," failures=",floor_test.failed)
