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
	await press_n(12); key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(42)
	if not check(c.modal_key=="five_lower_stock" and cue.held.is_empty() and Physical.owned(c.public,1).water==1,"switching to storage cancels hold and releases input"): return
	key(KEY_N,false,true); key(KEY_ESCAPE); key(KEY_ESCAPE,false); await advance_hud()
	n.hydration=7.0; await advance_hud(10)
	if not check(cue.visible and cue.urgent and p.stamina_limit()<p.max_stamina(),"low hydration actually limits stamina before drinking"): return
	await press_n(14); await advance_hud(1)
	if not check(cue.elapsed>.1 and cue.held=="water","visible hold represents one exact item"): return
	if not check(cue.art==c.campaign_inventory.Catalog.ui_icon("water") and cue.gain_water==45 and cue.gain_food==0 and "按住 N" in cue.accessibility_name,"icon, permitted hotkey and benefit all describe the offered bottle"): return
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
	if not check(cue.gain_water==20 and cue.gain_food==38 and cue.art==c.campaign_inventory.Catalog.ui_icon("food"),"both benefits shown for stew"): return
	await capture_endpoint("stew")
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
	# Project a departure and a return without changing the live solo save.
	var roster=c.public.duplicate(true)
	roster.physical_items.bags["away"]={"water":3}
	roster.supplies.water+=3
	if not check(Offer.choose(roster,1,1)=="food","offline bottles cannot release the last carried night ration"): return
	roster.physical_items.members["23"]="away"
	if not check(Offer.choose(roster,1,2)=="water","a returning owner restores the real fifth bottle above the two-person reserve"): return
	c.request("field_ration","water")
	if not check(Physical.owned(c.public,1).water==1 and box.state().goods.water==1,"host protects planned stock from stale quick request"): return
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await step(6)
	if not check(c.modal_key=="five_lower_stock","actual sheet ready to put back the borrowed bottle"): return
	if not await opening_click(c.panel_body.find_child("FillShortages",true,false),"select the one missing bottle before holding E"): return
	key(KEY_E,true,true)
	for tick in 85:
		held_poll(KEY_E); await step()
		if not box.packing.active(): break
	key(KEY_E,false,true); await advance_hud()
	if not check(box.state()==original and box.guard().is_empty(),"no stock creation after low-needs handoff"): return
	if not await physical("cache",false): return
	if not check(not game.ui_block and c.public.five_day.done.has("cache"),"ordinary control and night readiness recover"): return
	var source="water_HouseA_0"
	var target=c.targets[source]
	var at=target.get_parent().to_global(target.get_meta("approach",target.position))
	if not await walk_target("leave the reserve intact and use an unused cooler",source,at): return
	await aim(target); await advance_hud()
	if not check(c.aim()==source and c.icon_hints.has_node("DispenserMeter"),"actual household dispenser shows the sight glass"): return
	var tap=c.icon_hints.tap
	var portion=int(c.Nutrition.source(c.model.data,source).remaining)
	var personal=int(Physical.owned(c.public,1).get("water",0))
	var level=float(n.hydration)
	if not check(tap.get("drink",false) and tap.fill and tap.left==portion and tap.benefit=="+45","current portion count and drink benefit, with separate E / 左键"): return
	var fixtures=c.nutrition_view.springs
	var water_keys=c.targets.keys().filter(func(k):return k.begins_with("water_"))
	print("ACTIVE_WATER ",water_keys," model=",fixtures.keys())
	if not check(water_keys.size()==4 and fixtures.has_all(water_keys),"four live taps get a new shell, no dummy interaction"): return
	for k in fixtures:
		var plant=fixtures[k]; var anchor=c.targets[k]
		var end=anchor.get_parent().to_global(anchor.get_meta("spout"))
		var lip=plant.to_global(preload("res://scripts/campaign/spring_works.gd").LIP)
		print("SPRING_LIP ",k," tap=",end," error_mm=",snappedf(lip.distance_to(end)*1000.,.1))
		if not check(lip.distance_to(anchor.global_position)<.38 and lip.distance_to(end)<.002 and plant.jug.is_visible_in_tree() and plant.portions==c.Nutrition.source(c.public,k).remaining,"fitted spout at current pour anchor "+k): return
	var cooler=fixtures[source]
	await capture_endpoint("tap")
	await aim(cooler.jug)
	await advance_hud(10)
	await capture_endpoint("tower")
	await aim(target); await advance_hud()
	key(KEY_E); key(KEY_E,false); await advance_hud(12)
	if not check(c.Nutrition.drawn(c.public,1,source) and int(c.Nutrition.source(c.model.data,source).remaining)==portion-1 and float(n.hydration)>level+44,"E draws one portion without taking a bottle"): return
	var gain=c.survival.supply_gain
	if not check(gain.tap and gain.visible and gain.title=="饮水机" and gain.gain.contains("+45") and not "−1" in gain.accessibility_name,"receipt is for the source and never implies a bottle spend"): return
	for frame in 40:
		if not c.nutrition_view.props.has(1): break
		if c.nutrition_view.props[1].is_visible_in_tree() and cooler.lever.rotation.x>.06: break
		await advance_hud(1)
	var vessel=c.nutrition_view.props.get(1)
	if not check(is_instance_valid(vessel) and vessel.visible and cooler.lever.rotation.x>.06 and vessel.get_node("WaterStream").visible,"valve goes down while water runs"): return
	var under=cooler.to_global(preload("res://scripts/campaign/spring_works.gd").LIP)
	var nozzle=vessel.get_node("WaterStream")
	var base=vessel.global_position+Vector3.DOWN*.115
	var grate=cooler.to_global(Vector3(.1,.805,.3))
	var gap=grate.distance_to(base)
	print("SPRING_FLOW tray_mm=",gap*1000.," jet_mm=",nozzle.global_position.distance_to(under-Vector3.UP*.032)*1000.," tilt=",cooler.lever.rotation.x," volume=",cooler.volume)
	if not check(nozzle.global_position.distance_to(under-Vector3.UP*.032)<.002 and gap<.002,"bottle sits on grate, flow starts at cold spout"): return
	await capture_endpoint("tap-gain")
	await advance_hud(130)
	await aim(target); await advance_hud()
	if not check(c.aim()==source and c.icon_hints.tap.get("state","")=="今日已取" and not c.icon_hints.tap.fill and not c.icon_hints.tap.drink and "今日已取" not in c.prompt.text and c.actions.collect(source,true).is_empty(),"both tap actions are unavailable; no reason on hover"): return
	if not check(is_equal_approx(cooler.volume,float(portion-1)) and is_zero_approx(cooler.lever.rotation.x),"one dose gone from real jug and paddle comes back"): return
	await capture_endpoint("tap-spent")
	key(MOUSE_BUTTON_LEFT); key(MOUSE_BUTTON_LEFT,false); await advance_hud()
	if not check(c.notice.text=="今日已取","a second attempt explains the daily limit below the controls"): return
	c.request("water_source","fill",source)
	await advance_hud()
	check(int(c.Nutrition.source(c.model.data,source).remaining)==portion-1 and int(Physical.owned(c.public,1).get("water",0))==personal and box.state()==original,"neither the key nor a stale request draws again")
