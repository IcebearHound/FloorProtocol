extends "res://dev/qa_five_day_continuous.gd"
## Starts with the real pause save after the fourth-day robot drill.
const Items=preload("res://scripts/campaign/physical_items.gd")

func sheet() -> bool:
	await aim(c.targets.five_lower_stock)
	if not check(c.aim()=="five_lower_stock","reserve selected by ordinary camera ray"): return false
	key(KEY_F); key(KEY_F,false); await step(6); await process_frame
	var scroll=c.panel_body.get_parent()
	print("SHEET_LAYOUT ",c.panel.size," body=",c.panel_body.size," visible=",scroll.size," v=",scroll.get_v_scroll_bar().visible)
	return check(c.panel.visible and c.modal_key=="five_lower_stock" and not scroll.get_v_scroll_bar().visible and c.panel_body.size.x<=scroll.size.x+1,"F shows the entire storage manifest in one view")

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
			captured=true; c._process(DT); await capture_endpoint("handoff")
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
	var base=phone_open_count
	var bottles=box.total(c.public,"water"); var cells=box.total(c.public,"battery")
	if not await sheet(): return
	await capture_endpoint("manifest")
	var interrupt=OS.get_environment("FLOOR_PROTOCOL_STOCK_INTERRUPT")=="1"
	if interrupt:
		if not await actual_button("按清单存放　5 项"): return
		if not check(box.packing.phase=="armed" and not game.ui_block,"sheet arms handoff without moving any item"): return
		if not await fill(1): return
		var partial=box.state().duplicate(true)
		await step(90)
		if not check(box.state()==partial and int(partial.goods.get("bread",0))==2 and partial.goods.size()==1,"one completed stack persists and unattended queue does not run"): return
		if not await sheet(): return
		key(KEY_E,true,true); await step(8); p.pitch=1.3; await step(3); key(KEY_E,false,true); await step(36)
		if not check(not box.packing.active() and box.state()==partial and p.inventory.equipped=="none","looking away cancels without depositing or leaving a staged stack in hand"): return
		if not await sheet(): return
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
	if not await sheet(): return
	if not check(not c.has_meta("physical_pickup"),"reopening the case cancels the pickup"): return
	key(KEY_F); key(KEY_F,false); await step(4)
	if not await physical("cache",false): return
	if interrupt:
		if not await reserve_pickup("取出一份饮水","water"): return
		if not check(not c.public.five_day.done.has("cache") and box.state().goods.water==1 and box.total(c.public,"water")==bottles,"taking required water reopens the check without creating or losing a bottle"): return
		if not await sheet(): return
		if not await actual_button("拿出饮水"): return
		await step(42); key(KEY_E); key(KEY_E,false); await step(5)
		if not check(box.state().goods.water==bottles and p.inventory.equipped=="none" and box.guard().is_empty(),"selected stack still deposits manually on E"): return
		if not await sheet() or not await actual_button("核对储备"): return
	check(c.public.five_day.done.has("cache") and not game.ui_block,"cache task and controls restored")
