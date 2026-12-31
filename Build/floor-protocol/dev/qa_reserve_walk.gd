extends "res://dev/qa_five_day_continuous.gd"
## Starts with the real pause save after the fourth-day robot drill.
const Items=preload("res://scripts/campaign/physical_items.gd")

func sheet() -> bool:
	await aim(c.targets.five_lower_stock)
	if not check(c.aim()=="five_lower_stock","reserve selected by ordinary camera ray"): return false
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(6); await process_frame
	var plates=c.panel_body.find_children("StockPlate","TextureRect",true,false)
	var names=c.five_day.preparation.reserve.manifest(c.public,p.peer_id)
	if not check(plates.size()>=names.size() and plates.all(func(v): return v.texture is AtlasTexture and v.texture.atlas!=null and v.mouse_filter==Control.MOUSE_FILTER_IGNORE),"printed item names leave pocket inputs exposed"): return false
	var scroll=c.panel_body.get_parent()
	print("SHEET_LAYOUT ",c.panel.size," body=",c.panel_body.size," visible=",scroll.size," v=",scroll.get_v_scroll_bar().visible)
	return check(c.panel.visible and c.modal_key=="five_lower_stock" and not scroll.get_v_scroll_bar().visible and c.panel_body.size.x<=scroll.size.x+1,"Left click shows the entire storage manifest in one view")

func arm() -> bool:
	if not await opening_click(c.panel_body.find_child("FillShortages",true,false),"arm the item sequence on the real latch"): return false
	return check(c.five_day.preparation.reserve.packing.phase=="armed" and not game.ui_block,"sheet arms handoff without moving any item")

func check_bank_priority() -> bool:
	var charge=c.phone_power.state()
	var before=[charge.level,charge.source,charge.bank_uses,p.inventory.equipped]
	charge.level=37.; charge.source=""; charge.bank_uses=1; p.inventory.equipped="powerbank"
	var ready=c.phone_power.holding_bank(p) and c.phone_power.remaining_uses(p)>0
	var press=preload("res://dev/pointer_phone_input.gd").field_event(KEY_E)
	var yielded=not c.phone_power.ready_bank(p) and not c.phone_power.input(press)
	charge.level=before[0]; charge.source=before[1]; charge.bank_uses=before[2]; p.inventory.equipped=before[3]
	return check(ready and yielded,"the bank dial and early E both yield to the selected reserve command")

func blur_at_stock() -> bool:
	# ReviewPointer normally asserts focus unconditionally.
	var original=game.pointer
	game.pointer=preload("res://dev/pointer_phone_input.gd").new()
	game.pointer.game=game; game.pointer.focused=true
	game.pointer.lose_focus()
	var held=game.solo_clock_held()
	c._process(DT)
	game.pointer=original
	return check(held and not c.has_meta("physical_pickup") and not c.five_day.preparation.reserve.packing.active(),"solo blur discards unconfirmed storage commands without a fixed tick")

func fill(stop_after: int=0) -> bool:
	var box=c.five_day.preparation.reserve; var seen=[]; var captured=false
	key(KEY_E,true,true)
	for tick in 600:
		held_poll(KEY_E)
		await step()
		if not box.packing.active(): break
		var item=p.inventory.equipped
		if item!="none" and not item in seen:
			seen.append(item); print("LIVE_HAND ",item," at ",tick)
		if stop_after and box.packing.index>=stop_after: break
		if not stop_after and not captured and box.packing.index==1 and box.packing.spent>.38:
			captured=true; c._process(DT)
			var hud=c.interaction_indicator
			if not check(hud.packing_cue.is_visible_in_tree() and not hud.inset.visible and hud.current.index==1 and hud.current.fraction>.5 and hud.current.tray==box.packing.order,"one confirmed stack, an advancing held item and the actual remaining order replace the generic hold card"): return false
			await capture_endpoint("handoff")
	print("HANDOFF_END hands=",seen," phase=",box.packing.phase," done=",box.packing.index," stock=",box.state()," notice=",c.notice.text)
	key(KEY_E,false,true); await step(4)
	if not check(not box.packing.active() and not c.panel.visible,"release restores field control without a queued operation"): return false
	if stop_after: return check(not seen.is_empty(),"real hand drew supply before first deposit")
	return check(seen.size()>=3 and captured and box.guard().is_empty(),"physical equip sequence fills player and household targets")

func route():
	if not check(current_endpoint()=="D4-02" and c.public.five_day.done.has("lure"),"resume after actual robot drill"): return
	if OS.get_environment("FLOOR_PROTOCOL_STOCK_MANUAL")=="1":
		if await preparation_stock(): await physical("cache",false)
		return
	var box=c.five_day.preparation.reserve
	if not await approach_reserve(): return
	await aim(c.targets.five_lower_stock)
	key(KEY_Q); key(KEY_Q,false); await step(3)
	if not check(not c.panel.visible and not box.packing.active(),"physical Q does not operate the reserve"): return
	var base=phone_open_count
	var bottles=box.total(c.public,"water"); var cells=box.total(c.public,"battery")
	var direct=OS.get_environment("FLOOR_PROTOCOL_RESERVE_HOLD")=="1"
	var interrupt=OS.get_environment("FLOOR_PROTOCOL_STOCK_INTERRUPT")=="1"
	if direct:
		await aim(c.targets.five_lower_stock); await step(4)
		print("LATCH ",p.inventory.equipped," / ",box.hint()," prompt ",c.prompt.text)
		if not check(c.aim()=="five_lower_stock" and box.hint().begins_with("[ 按住 E ]") and c.prompt.text==box.hint() and not c.panel.visible,"physical latch offers direct hold and left click before opening the manifest"): return
		await capture_endpoint("latch")
		var untouched=box.state().duplicate(true); var held=p.inventory.equipped
		key(KEY_E,true,true); key(KEY_E,false,true); await step(30)
		if not check(box.state()==untouched and not box.packing.active() and p.inventory.equipped==held and not c.panel.visible and not c.interaction_indicator.packing_cue.is_visible_in_tree(),"a tap cannot deposit, draw anything or leave a queue behind"): return
	else:
		if not await sheet(): return
		await capture_endpoint("manifest")
		key(KEY_E); key(KEY_E,false); await step(4)
		if not check(c.panel.visible and not box.packing.active(),"E cannot select an item or arm the tray"): return
		if not await arm(): return
		if not check_bank_priority(): return
		key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(5)
		if not check(not box.packing.active() and not c.panel.visible and not c.paused,"Esc cancels packing without opening pause"): return
		if not await sheet() or not await arm() or not blur_at_stock(): return
		if not await sheet() or not await arm(): return
	if interrupt:
		if not await fill(1): return
		var partial=box.state().duplicate(true)
		await step(90)
		if not check(box.state()==partial and int(partial.goods.get("bread",0))==2 and partial.goods.size()==1,"one completed stack persists and unattended queue does not run"): return
		if not direct and (not await sheet() or not await arm()): return
		key(KEY_E,true,true)
		for tick in 72:
			held_poll(KEY_E); await step()
			if p.inventory.equipped=="water": break
		if not check(box.packing.active() and p.inventory.equipped=="water","next stack really is in hand before looking away"): return
		p.pitch=1.3; await step(3); key(KEY_E,false,true); await step(36)
		if not check(not box.packing.active() and box.state()==partial and p.inventory.equipped=="none" and not c.interaction_indicator.packing_cue.is_visible_in_tree(),"looking away cancels without depositing or leaving a staged stack in hand"): return
		if direct: await aim(c.targets.five_lower_stock)
		elif not await sheet() or not await arm(): return
	if not await fill(): return
	var owned=Items.owned(c.public,1); var s=box.state()
	if not check(s.goods.bread==2 and s.goods.water==2 and s.goods.parts==6 and s.gear.medical_kit and s.gear.portable_power and s.radio_cell and c.Domestic.radio_location(c.public)=="bathroom","two rations and six repair units, installed backup, kit and powered radio"): return
	if not check(box.total(c.public,"water")==bottles and owned.water==bottles-2 and owned.battery==cells-1 and box.total(c.public,"battery")==cells-1 and owned.flashlight==1,"one cell used, surplus water, batteries and light remain personal"): return
	if not check(phone_open_count==base and p.inventory.equipped=="none","no backpack or phone opened and E released for the task"): return
	if not check(c.public.five_day.done.has("cache"),"guided packing seals after the last physical transfer"): return
	if not await sheet(): return
	await capture_endpoint("filled")
	key(KEY_RIGHT); key(KEY_RIGHT,false); await step(3)
	var focus=c.panel_body.get_viewport().gui_get_focus_owner()
	if not check(focus is Button and focus.accessibility_name=="取出一份饮水","arrows land on the water pocket, not its secondary store cap"): return
	key(KEY_ENTER); key(KEY_ENTER,false); await step(3)
	if not check(not c.panel.visible and c.get_meta("physical_pickup","")=="take:water" and s.goods.water==2,"Enter stages the bottle without consuming stock"): return
	if not check(box.hint()=="[ E ] 取回饮水","one confirmation for the staged bottle; the manifest remains accessible"): return
	if not check_bank_priority() or not blur_at_stock(): return
	if not check(s.goods.water==2 and not c.paused,"no withdrawal or charge on focus loss"): return
	if not await sheet() or not await actual_button("取出一份饮水"): return
	if not check(c.has_meta("physical_pickup"),"restage the same bottle after focus returns"): return
	if not await sheet(): return
	if not check(not c.has_meta("physical_pickup"),"reopening the case cancels the pickup"): return
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	if not check(not c.panel.visible and not c.paused and not game.ui_block,"one Esc closes the manifest and restores field control"): return
	if not await physical("cache",false): return
	if interrupt:
		if not await reserve_pickup("取出一份饮水","water"): return
		await process_frame; await process_frame
		var bottle=c.item_intro.pickup_stack.get_node_or_null("Pickup_water") if is_instance_valid(c.item_intro.pickup_stack) else null
		if not check(is_instance_valid(bottle) and bottle.is_visible_in_tree() and bottle.accessibility_name.begins_with("从储备箱取回") and bottle.get_node("Delta").text=="+1" and not c.notice.text.contains("已取回"),"one illustrated receipt for a physical bottle, with no duplicate notice"): return
		await capture_endpoint("withdrawal")
		if not check(not c.public.five_day.done.has("cache") and box.state().goods.water==1 and box.total(c.public,"water")==bottles,"taking required water reopens the check without creating or losing a bottle"): return
		if not await sheet(): return
		if not await actual_button("拿出饮水"): return
		await step(42); key(KEY_E); key(KEY_E,false); await step(5)
		if not check(box.state().goods.water==bottles and p.inventory.equipped=="none" and box.guard().is_empty(),"selected stack still deposits manually on E"): return
		if not await sheet() or not await actual_button("核对储备"): return
	check(c.public.five_day.done.has("cache") and not game.ui_block,"cache task and controls restored")
