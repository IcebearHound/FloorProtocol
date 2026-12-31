extends RefCounted
## Optional continuous-QA input helpers. Never grants supplies or nutrition.
## Integration is prepared separately; current main QA does not call this file.
static func snapshot(h,label: String) -> Dictionary:
	var token=str(h.c.member_tokens.get(h.p.peer_id,""))
	var medical=h.c.public.five_day.world.get("medical_care",{})
	return {"label":label,"event":h.c.public.five_day.event,"stage":h.c.public.stage,"seconds":h.c.public.total_time,"token":token,"health":h.p.health,"needs":h.c.Nutrition.state(h.c.model.data,h.p.peer_id).duplicate(true),"carried_water":int(h.c.model.data.supplies.get("water",0)),"stored_water":int(h.c.model.data.five_day.world.get("reserve",{}).get("goods",{}).get("water",0)),"total_water":h.c.five_day.preparation.reserve.total(h.c.model.data,"water"),"wallet_cents":int(h.c.model.data.get("personal_wallets",{}).get(token,{}).get("cents",0)),"medical_comfort":medical.get("comfort",false),"boot_generation":h.c.boot_generation}
static func receipt(h,row: Dictionary):
	h.survival_receipts.append(row)
	print("CONTINUOUS_REAL_SUPPLY ",JSON.stringify(row))
static func hospital_fill(h) -> bool:
	if not h.check(h.c.public.five_day.event=="D3-02","hospital bottle is filled during the normal hospital visit"): return false
	return await fill(h,"water_Hospital_0","original hospital bottle fill")
static func diner_fill(h) -> bool:
	if not h.check(h.c.public.five_day.event=="D4-02","diner bottle is filled during original Day4 food procurement"): return false
	return await fill(h,"water_Diner_0","original Day4 diner bottle fill")
static func fill(h,source: String,label: String) -> bool:
	var before=snapshot(h,label)
	before["source"]=source; before["source_remaining"]=int(h.c.Nutrition.source(h.c.model.data,source).remaining); before["source_drawn"]=h.c.Nutrition.drawn(h.c.model.data,h.p.peer_id,source)
	if before.source_drawn or before.source_remaining<=0:
		receipt(h,{"operation":"dispenser_fill","used":false,"reason":"original source already used or empty","before":before})
		return not h.c.failure and not h.p.downed
	if not h.check(h.c.targets.has(source),"normal route retains original dispenser: "+source): return false
	var target=h.c.targets[source]
	var at=target.get_parent().to_global(target.get_meta("approach",target.position))
	if not await h.walk_target(label,source,at): return false
	await h.aim(target)
	if not h.check(h.c.aim()==source,"ordinary ray selects original dispenser: "+source): return false
	h.c.actions.collect(source,true); var index=-1
	for i in h.c.actions.options.size():
		var option=h.c.actions.options[i]
		if option.action=="water_source" and option.value=="fill" and option.station==source: index=i; break
	if not h.check(index>=0,"original dispenser exposes Fill through ordinary choice key: "+source): return false
	h.key(h.c.actions.KEYS[index]); h.key(h.c.actions.KEYS[index],false); await h.step(100)
	var after=snapshot(h,label+" completed")
	after["source"]=source; after["source_remaining"]=int(h.c.Nutrition.source(h.c.model.data,source).remaining); after["source_drawn"]=h.c.Nutrition.drawn(h.c.model.data,h.p.peer_id,source)
	receipt(h,{"operation":"dispenser_fill","used":true,"before":before,"after":after})
	return h.check(after.source_drawn and after.source_remaining==before.source_remaining-1 and after.carried_water==before.carried_water+1 and after.stored_water==before.stored_water and after.total_water+after.source_remaining==before.total_water+before.source_remaining and after.wallet_cents==before.wallet_cents and after.token==before.token and after.boot_generation==before.boot_generation,"actual Fill transfers one source portion to the same person's stock without purchasing or granting water")
static func reserve_for_care(h) -> int:
	# This is the QA's consumption plan, not a new gameplay limit or guard.
	if h.c.public.five_day.event=="D4-02": return h.game.players.size()*2
	# Late care already has the original posture alternative. At critical
	# thirst use the conserved bottle through normal inputs instead of dying
	# while reserving water for an optional later choice.
	if h.c.public.five_day.event in ["D5-05","D5-06","D5-07","E-01","E-02"] and float(h.c.Nutrition.state(h.c.model.data,h.p.peer_id).hydration)<=20: return 0
	return 0 if h.c.public.five_day.world.get("medical_care",{}).get("comfort",false) else 1
static func take_reserve_water(h,label: String) -> bool:
	if not await h.walk_target("original stored bottle for "+label,"five_lower_stock",h.point("bath_storage")): return false
	await h.aim(h.c.targets.five_lower_stock)
	if not h.check(h.c.aim()=="five_lower_stock","normal ray reaches original bottle reserve for "+label): return false
	h.key(MOUSE_BUTTON_LEFT); h.key(MOUSE_BUTTON_LEFT,false); await h.step(3)
	var before=snapshot(h,label+" before conserved transfer")
	if not await h.reserve_pickup("取出一份饮水","water"): return false
	var after=snapshot(h,label+" after conserved transfer")
	if not h.check(after.carried_water==before.carried_water+1 and after.stored_water==before.stored_water-1 and after.total_water==before.total_water,"original reserve button transfers one bottle without creation"): return false
	receipt(h,{"operation":"reserve_water","before":before,"after":after})
	if h.c.panel.visible: h.key(KEY_ESCAPE); h.key(KEY_ESCAPE,false); await h.step(3)
	return not h.c.failure and not h.p.downed
static func carry_departure_bottle(h) -> bool:
	var before=snapshot(h,"carry original remaining bottle before underground departure")
	if before.carried_water>0 or before.stored_water<=0 or h.p.position.y-h.c.ORIGIN.y< -8:
		receipt(h,{"operation":"departure_water","taken":false,"reason":"already carried, exhausted or original holder has already descended","before":before})
		return not h.c.failure and not h.p.downed
	if h.c.panel.visible: h.key(KEY_ESCAPE); h.key(KEY_ESCAPE,false); await h.step(3)
	var route=h.c.five_day.evacuation.route
	var carried_case=route.carrying(h.c.public,h.p.peer_id)
	var case_id=route.case.get_instance_id() if carried_case else 0
	if carried_case:
		h.key(KEY_G); h.key(KEY_G,false); await h.step(3)
		if not h.check(route.state().cargo.mode=="ground","ordinary G sets down original case before taking remaining departure water"): return false
	if not await take_reserve_water(h,"original remaining evacuation bottle"): return false
	if carried_case:
		if not await h.reclaim_evacuation_case(): return false
		if not h.check(route.case.get_instance_id()==case_id and route.carrying(h.c.public,h.p.peer_id),"ordinary E restores same toolbox after taking an original departure bottle"): return false
	receipt(h,{"operation":"departure_water","taken":true,"before":before,"after":snapshot(h,"remaining bottle carried for actual evacuation"),"original_case_instance":case_id})
	return true
static func bottle(h,label: String,threshold: float=40,allow_storage: bool=true) -> bool:
	var before=snapshot(h,label)
	if float(before.needs.hydration)>threshold: return true
	var keep=reserve_for_care(h)
	if int(before.total_water)<=keep or (int(before.carried_water)==0 and not allow_storage):
		receipt(h,{"operation":"drink","used":false,"reason":"retain original care stock or stored bottle is outside this safe waiting point","kept_for_later":keep,"before":before})
		return not h.c.failure and not h.p.downed
	var remote=h.c.spiderbot.viewing() and h.c.spiderbot.controls(h.p.peer_id)
	var route=h.c.five_day.evacuation.route
	var carried_case=route.carrying(h.c.public,h.p.peer_id)
	var case_id=route.case.get_instance_id() if carried_case else 0
	if h.c.panel.visible: h.key(KEY_ESCAPE); h.key(KEY_ESCAPE,false); await h.step(3)
	if carried_case:
		h.key(KEY_G); h.key(KEY_G,false); await h.step(3)
		if not h.check(not route.carrying(h.c.public,h.p.peer_id) and route.state().cargo.mode=="ground","ordinary G sets down original toolbox before actual backpack drinking"): return false
	if int(h.c.model.data.supplies.get("water",0))==0:
		if not await take_reserve_water(h,label): return false
	if not await h.drink_water(threshold): return false
	var after=snapshot(h,label+" after original Use")
	receipt(h,{"operation":"drink","used":true,"kept_for_later":keep,"before":before,"after":after,"original_case_instance":case_id})
	if not h.check(after.total_water==before.total_water-1 and after.total_water>=keep and after.token==before.token and after.boot_generation==before.boot_generation,"normal backpack Use consumes one conserved bottle and retains planned care stock"): return false
	if carried_case:
		if not await h.reclaim_evacuation_case(): return false
		if not h.check(route.case.get_instance_id()==case_id and route.carrying(h.c.public,h.p.peer_id),"ordinary E retrieves the same original toolbox after real drinking"): return false
	if remote and not h.c.public.spiderbot.destroyed:
		if not await h.remote_robot(): return false
	return not h.c.failure and not h.p.downed
