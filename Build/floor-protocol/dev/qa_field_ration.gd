extends "res://dev/qa_five_day_continuous.gd"
## Real post-drill save, supplies and controls. Set only the hunger and thirst
## levels to isolate threshold and interruption paths without waiting to starve.
const Offer=preload("res://scripts/campaign/field_ration.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
func advance_hud(ticks: int=4):
	await step(ticks)
	if not native_route_scheduler: c._process(DT)
	await process_frame

func press_n(ticks: int):
	key(KEY_N,true,true)
	for i in ticks: held_poll(KEY_N); await step()

func release_n():
	key(KEY_N,false,true); await advance_hud()

func route():
	var box=c.five_day.preparation.reserve; var n=c.Nutrition.state(c.model.data,p.peer_id)
	var cue=c.survival.ration
	var original=box.state().duplicate(true); var carried=Physical.owned(c.public,1)
	if not check(c.public.five_day.done.has("cache") and carried.water==1 and original.goods.water==2,"original stock check with two stowed and one spare bottle"): return
	await aim(c.targets.five_lower_stock); await advance_hud()
	if not check(not cue.visible and Offer.choose(c.public,1,1)=="","no nuisance prompts above low threshold"): return
	await capture_endpoint("cache")
	n.hydration=18.0; await advance_hud(10)
	if not check(cue.visible and cue.item=="water" and not cue.urgent,"advance warning offers only the carried spare"): return
	await press_n(15); await release_n()
	if not check(Physical.owned(c.public,1).water==1 and n.hydration<18 and cue.held.is_empty(),"release before full hold consumes nothing"): return
	await press_n(12); key(KEY_F); key(KEY_F,false); await step(42)
	if not check(c.modal_key=="five_lower_stock" and cue.held.is_empty() and Physical.owned(c.public,1).water==1,"switching to storage cancels hold and releases input"): return
	key(KEY_N,false,true); key(KEY_ESCAPE); key(KEY_ESCAPE,false); await advance_hud()
	n.hydration=7.0; await advance_hud(10)
	if not check(cue.visible and cue.urgent and p.stamina_limit()<p.max_stamina(),"low hydration actually limits stamina before drinking"): return
	await press_n(14); await advance_hud(1)
	if not check(cue.elapsed>.1 and cue.held=="water","visible hold represents one exact item"): return
	await capture_endpoint("thirst")
	for i in 44: held_poll(KEY_N); await step()
	await release_n()
	if not check(Physical.owned(c.public,1).water==0 and box.state()==original and n.hydration>50 and n.hydration<52 and p.stamina_limit()==p.max_stamina(),"one bottle restores ordinary +45 with live decay, no transfer from cabinet"): return
	if not check(c.nutrition_view.effects.has(1) and not cue.visible and c.public.five_day.done.has("cache"),"normal drinking animation, no extra UI, manifest still valid"): return
	var hands=c.nutrition_view.item_hands.get(1)
	if not check(is_instance_valid(hands) and hands.usable(),"bottled water uses the original hand and active bottle"): return
	if not check(p.arm_motion.item_models.water.visible and not is_instance_valid(hands.arms),"one first-person bottle without the hidden avatar shoulders"): return
	await capture_endpoint("drink")
	for i in 84:
		if not is_instance_valid(hands) or hands.tilt>1.60: break
		await advance_hud(1)
	if is_instance_valid(hands):
		print("WATER_HAND tilt=",hands.tilt," mouth gap=",hands.mouth_error," bounds=",hands.bounds)
		check(hands.tilt>1.54 and hands.mouth_error<.04,"bottle reaches the player face while held")
		await capture_endpoint("sip")
	else: check(false,"sip lasted through visible hold"); return
	await advance_hud(108)
	n.hunger=5; n.hydration=8; await advance_hud(5)
	if not check(cue.item=="food","stew covers both hunger and dehydration when out of spare water"): return
	var food=int(carried.food)
	c.request("field_ration","pizza")
	if not check(Physical.owned(c.public,1).pizza==carried.pizza,"unadvertised alternative cannot be spent by quick action"): return
	await press_n(54); await release_n()
	if not check(n.hunger>40 and n.hydration>26 and Physical.owned(c.public,1).food==food-1 and box.state()==original,"stew used once and only by the person holding N"): return
	await advance_hud(115)
	if not await reserve_pickup("取出一份饮水","water"): return
	await advance_hud(7)
	print("RECEIPT size=",c.item_intro.pickup.size," min=",c.item_intro.pickup.get_combined_minimum_size())
	if not check(c.item_intro.pickup.size.x>=266 and c.item_intro.pickup.size.y<80,"item receipt stays horizontal rather than one glyph per line"): return
	await capture_endpoint("receipt")
	n.hydration=8.0; await advance_hud(8)
	if not check(cue.item=="food" and Offer.held_back(c.public,1,"water"),"quick action reserves the last two fourth-night bottles"): return
	c.request("field_ration","water")
	if not check(Physical.owned(c.public,1).water==1 and box.state().goods.water==1,"host protects planned stock from stale quick request"): return
	key(KEY_F); key(KEY_F,false); await step(6)
	if not check(c.modal_key=="five_lower_stock","actual sheet ready to put back the borrowed bottle"): return
	key(KEY_E,true,true)
	for tick in 85:
		held_poll(KEY_E); await step()
		if not box.packing.active(): break
	key(KEY_E,false,true); await advance_hud()
	if not check(box.state()==original and box.guard().is_empty(),"no stock creation after low-needs handoff"): return
	if not await physical("cache",false): return
	check(not game.ui_block and c.public.five_day.done.has("cache"),"ordinary control and night readiness recover")
