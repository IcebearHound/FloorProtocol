extends "res://dev/qa_five_day_continuous.gd"
## Resume the fourth morning with thirst and one unclaimed household spring.
## Open B *before* the fill model is gone. Test the UI as well as the server:
## they must agree even if several physics ticks fit between drawn frames.

func route():
	var seat="water_HouseA_0"
	if not check(c.public.five_day.event=="D4-02" and not c.Nutrition.drawn(c.model.data,p.peer_id,seat),"household spring still available"): return
	var target=c.targets[seat]
	if not await walk_target("kitchen tap",seat,target.get_parent().to_global(target.get_meta("approach",target.position))): return
	await aim(target)
	if not check(c.aim()==seat,"tap in reach"): return
	var original=p.inventory.amount("water",p)
	var option=c.actions.collect(seat,true).filter(func(entry): return entry.action=="water_source" and entry.value=="fill")
	if not check(option.size()==1,"actual fill action"): return
	var button=c.actions.KEYS[c.actions.options.find(option.front())]
	key(button); key(button,false)
	await step(10)
	if not check(c.nutrition_view.effects.has(p.peer_id) and p.inventory.amount("water",p)==original+1,"fill accepted and still animating"): return
	if not await acknowledge_items(): return
	key(KEY_B); key(KEY_B,false)
	await step(4)
	var phone=c.handbook.phone
	var inv=c.campaign_inventory
	var slots=inv.bag_buttons.filter(func(slot): return slot.item=="water")
	if not check(c.panel.visible and slots.size()==1,"select filled bottle"): return
	slots.front().pressed.emit()
	var use=phone.inventory_use
	var end=float(c.nutrition_cooldowns[p.peer_id])
	if not check(float(c.public.total_time)<end and use.visible and use.disabled and "稍候" in use.text and not phone.context_use.visible,"filling shows a disabled countdown, not a disappearing button"): return
	check(not use.text.begins_with("E") and phone.inventory_equip.text=="拿在手里","no inactive keyboard shortcut is advertised while filling")
	check(not inv.has_inventory_use("water"),"no premature right-click")
	key(KEY_E); key(KEY_E,false)
	if not check(c.panel.visible and p.inventory.amount("water",p)==original+1,"E respects the disabled use action while filling"): return
	c.request("use_item","water")
	check(p.inventory.amount("water",p)==original+1,"early use cannot consume the bottle")
	await capture_endpoint("handling")
	for i in 165:
		if not use.disabled: break
		await step()
	if not check(float(c.public.total_time)>=end and use.visible and not use.disabled and phone.context_use.visible and inv.has_inventory_use("water"),"same selection becomes usable without a second click"): return
	check(use.text=="E  饮用" and phone.inventory_equip.text=="T  拿在手里","both shortcuts return on the buttons when the countdown ends")
	use.pressed.emit(); await step(10)
	check(not c.panel.visible and p.inventory.amount("water",p)==original and c.nutrition_view.effects.has(p.peer_id),"one filled, one drunk; ordinary use exits the bag")
