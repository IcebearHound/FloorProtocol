extends "res://dev/qa_hallway_hud.gd"
## Real first-day map, isolated save. Exercise key dispatch, both custody
## projections, the pickup ray, and stale / repeated requests.
const Physical=preload("res://scripts/campaign/physical_items.gd")

func look(at: Vector3):
	var d=at-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.16).timeout

func settle():
	await create_timer(.71).timeout

func capture(label: String):
	if DisplayServer.get_name()!="headless": await floor_test.shot(label)

func drill():
	var id=p.peer_id
	var data=c.model.data
	var token=c.member_tokens[id]
	var bag=Physical.bag(data,token)
	if c.panel.visible: c.close_panel()
	c.actions.finish()
	p.global_position=c.Layout.home_point(c,"EntryInside","HouseA")
	await settle()
	data.supplies.water=3; data.supplies.flashlight=1
	Physical.reconcile(c,id); c.sync_state()
	c.equip_owned_item(id,"water"); await settle()
	await tap(KEY_J)
	check(p.inventory.equipped=="water" and bag.water==3,"J no longer drops")
	if not check(c.panel.visible and c.modal_key==c.five_day.carbon.MODAL,"J opens the notebook without moving the held bottle"): return
	await tap(KEY_J)
	if not check(not game.ui_block and not c.panel.visible and p.inventory.equipped=="water","close the notebook before dropping"): return
	await tap(KEY_G)
	var rows=data.physical_items.get("ground",{})
	print("GROUND ",rows," hand=",p.inventory.equipped," water=",bag.water," note=",c.notice.text)
	if not check(rows.size()==1 and bag.water==2 and data.supplies.water==2 and p.inventory.equipped=="none","G debits one from the right stack and clears hand"): return
	await process_frame
	check(is_instance_valid(c.stock_slip) and c.stock_slip.is_visible_in_tree() and c.stock_slip.flow=="drop" and c.stock_slip.item=="water" and c.stock_slip.amount==1 and c.stock_slip.icon!=null and "已放下" not in c.notice.text,"signed drop ticket replaces a line of activity text")
	var first=rows.keys()[0]
	var at=game.ground.position(rows[first])
	Physical.reconcile(c,id)
	check(bag.water==2 and not game.ground.visuals.is_empty(),"reconciliation does not mint another bottle")
	check(Physical.valid(JSON.parse_string(JSON.stringify(data))),"JSON ledger valid")
	await settle()
	await tap(KEY_G)
	check(rows.size()==1 and bag.water==2,"empty hand is safe")
	await look(at+Vector3.UP*.08)
	check(game.ground.target(p)==first and "捡起" in c.prompt.text,"physical E prompt")
	var water=rows[first]
	rows.clear()
	rows["99"]={"item":"phone","region":water.region,"at":water.at,"owner":"a".repeat(64) if token!="a".repeat(64) else "b".repeat(64)}
	rows[first]=water
	check(game.ground.target(p)==first,"a teammate's phone cannot mask the bottle underneath in a legacy stack")
	rows.erase("99")
	await capture("floor-pickup")
	p.yaw+=PI
	game.ground.transact(p,"ground_take",first)
	check(rows.size()==1,"server rejects pickup from behind")
	p.yaw-=PI
	await tap(KEY_E); await settle()
	game.ground.transact(p,"ground_take",first)
	check(rows.is_empty() and data.supplies.water==3 and bag.water==3 and game.ground.visuals.is_empty(),"E and replay yield exactly one bottle")
	check(is_instance_valid(c.stock_slip) and c.stock_slip.flow=="take" and c.stock_slip.amount==1 and "已捡起" not in c.notice.text,"opposite transfers never cancel each other or double count")
	check(-p.camera.global_basis.z.y<-.68 and "猫眼" not in c.prompt.text,"the lens is above the dropped bottle, not on the floor")
	await capture("stock-take")
	await tap(KEY_B); await settle()
	c.handbook.phone.selected_item="repair_pliers"; c.handbook.phone.refresh_inventory_detail()
	await process_frame
	await capture("bag-drop")
	await tap(KEY_G); await settle()
	check(c.panel.visible and not c.campaign_inventory.contents().has("repair_pliers") and bag.repair_pliers==0,"G on selected personal tool stays out of reconciliation")
	await tap(KEY_ESCAPE); await settle()
	if not check(rows.size()==1,"one personal drop"): return
	await look(game.ground.position(rows.values()[0])+Vector3.UP*.08)
	await tap(KEY_E); await settle()
	check(bag.repair_pliers==1 and rows.is_empty(),"pliers recover")
	await tap(KEY_B); await settle()
	var phone=c.handbook.phone
	phone.selected_item="water"; phone.refresh_inventory_detail()
	await process_frame; await process_frame
	var drop=phone.inventory_drop
	if not check(drop.is_visible_in_tree() and c.panel.get_global_rect().encloses(drop.get_global_rect()),"drop is a visible, reachable button"): return
	await click(drop); await settle()
	check(is_instance_valid(c.stock_slip) and c.stock_slip.is_visible_in_tree() and c.stock_slip.compact and c.stock_slip.flow=="drop" and phone.inventory_count.get_parent().get_global_rect().encloses(c.stock_slip.get_global_rect()) and not phone.inventory_count.get_global_rect().intersects(c.stock_slip.get_global_rect()),"in-bag receipt fits the header and does not cover capacity")
	check(is_instance_valid(c.stock_slip) and phone.dividers.tabs.all(func(button): return not c.stock_slip.get_global_rect().intersects(button.get_global_rect())),"a drop ticket never covers a category tab")
	await capture("stock-bag")
	if not check(rows.size()==1 and bag.water==2 and data.supplies.water==2 and c.panel.visible,"one click drops exactly one from the selected stack"): return
	await tap(KEY_ESCAPE); await settle()
	await look(game.ground.position(rows.values()[0])+Vector3.UP*.08)
	await tap(KEY_E); await settle()
	if not check(rows.is_empty() and bag.water==3 and data.supplies.water==3,"click and G use the same recovery path"): return
	for key in ["flashlight","phone","paper_map","powerbank","spiderbot","npc_302_key","dirty_laundry","clean_laundry"]:
		var inspect=key in ["npc_302_key","dirty_laundry","clean_laundry"]
		if key=="paper_map" or inspect: bag[key]=1
		if key=="powerbank": c.phone_power.ensure(id).bank_uses=1
		if key=="spiderbot": data.spiderbot.merge({"owned":true,"packed":true,"inventory_holder":token},true)
		c.sync_state(); c.equip_owned_item(id,key)
		if inspect:
			await settle()
			var model=p.arm_motion.item_models.get(key)
			if not check(is_instance_valid(model) and model.is_visible_in_tree() and p.arm_motion.hand.visible(),"real grip "+key): return
			if key.ends_with("_laundry"):
				var held=p.arm_motion
				var local_box=game.ground.library.bounds(model,model.transform.affine_inverse())
				check(local_box.size.x>=.50 and held.hand.model.global_basis.get_scale().is_equal_approx(Vector3.ONE),"full bundle and unscaled hand "+key)
			await capture(key+"-held")
		if key=="flashlight": p.flashlight=true
		await tap(KEY_G); await settle()
		if not check(rows.size()==1 and p.inventory.equipped=="none" and not p.inventory.available(key,p),"drop "+key): return
		check(Physical.valid(JSON.parse_string(JSON.stringify(data))),"saved "+key)
		if key=="phone":
			var finder=c.campaign_inventory.quiet_hud.finder
			finder.remaining=0.; finder.hide()
			var goal=c.handbook.tracked_place
			await tap(KEY_TAB); await settle()
			check(not c.panel.visible,"phone cannot open from floor")
			check(finder.target=="handset" and finder.is_visible_in_tree() and finder.remaining>0. and c.handbook.tracked_place==goal,"Tab points to the dropped phone instead of a charger without replacing a pin")
			await capture("phone-bearing")
		if key=="flashlight": check(not p.flashlight,"dropped flashlight is not still lit in hand")
		if key=="powerbank":
			var lamp=game.ground.visuals.values()[0].get_node("Aluminium")
			check(lamp.get_meta("bars",2)==1,"floor lights show actual charge")
		await look(game.ground.position(rows.values()[0])+Vector3.UP*.08)
		if inspect:
			var placed=game.ground.visuals.values()[0]
			check(placed.get_child(0).mesh==p.arm_motion.item_models[key].get_child(0).mesh,"matching floor mesh "+key)
			var visible_edges=true
			var floor_at=game.ground.position(rows.values()[0])
			var facing=Basis(Vector3.UP,rows.values()[0].yaw)
			var box=game.ground.library.bounds(placed,Transform3D(facing.inverse(),Vector3.ZERO))
			check(box.size.x>=(.50 if key.ends_with("_laundry") else .27),"readable floor size "+key)
			for side in [-1.,1.]:
				for end in [-1.,1.]:
					var corner=facing*Vector3(box.size.x*side*.5,.05,box.size.z*end*.5)
					if not game.ground.line(p,p.camera.global_position,floor_at+corner).is_empty(): visible_edges=false
			check(visible_edges,"entry wall clears "+key)
			if key=="npc_302_key": check(placed.get_node("Unit").text=="101","actual unit on floor")
			await capture(key+"-ground")
		await tap(KEY_E); await settle()
		check(rows.is_empty() and p.inventory.available(key,p),"recover "+key)
		if key=="phone": check(c.campaign_inventory.quiet_hud.finder.target!="handset","phone marker retires on pickup")
		if key=="powerbank": check(c.phone_power.state().bank_uses==1,"bank keeps remaining charge")
	var profile=c.phone_power.ensure(id)
	var before=bag.get("powerbank",0)
	var stock=data.supplies.get("powerbank",0)
	bag.powerbank=0; data.supplies.powerbank=0
	profile.source="bank"; profile.level=34.
	c.sync_state()
	for uses in [1,0]:
		profile.bank_uses=uses
		for device in ["powerbank","phone"]:
			check(not c.campaign_inventory.can_drop(device) and not game.ground.remove(p,{"item":device}),"connected pair stays together: "+device+" / "+str(uses))
		check(profile.source=="bank" and profile.bank_uses==uses and not c.phone_power.dropped(),"active charge cannot be moved or repeated")
	bag.powerbank=1; data.supplies.powerbank=1
	c.sync_state()
	var spare={"item":"powerbank"}
	check(c.campaign_inventory.can_drop("powerbank") and game.ground.remove(p,spare) and not spare.has("charge") and bag.powerbank==0 and profile.source=="bank","only a sealed spare can leave while charging")
	profile.source=""; profile.bank_uses=1
	bag.powerbank=before; data.supplies.powerbank=stock
	c.sync_state()
	check(c.campaign_inventory.can_drop("powerbank") and c.campaign_inventory.can_drop("phone"),"disconnect restores both drop actions")
	# Exercise the common stock path for every grant, including props not
	# present on day one, and a future item with no dedicated drop branch.
	var ordinary={"future_item":1}
	for grant in Physical.GRANTS.values(): ordinary.merge(grant)
	for key in ordinary:
		var old=bag.get(key,0)
		bag[key]=old+1
		if data.supplies.has(key): data.supplies[key]+=1
		var row={"item":key}
		check(game.ground.remove(p,row) and bag[key]==old and game.ground.restore(p,row) and bag[key]==old+1,"loose item "+key)
		bag[key]=old
		if data.supplies.has(key): data.supplies[key]-=1
	c.equip_owned_item(id,"water")
	if DisplayServer.get_name()!="headless": await tap(KEY_ESCAPE)
	else: c.paused=true; game.ui_block=true
	await process_frame
	var count=bag.water
	await tap(KEY_G)
	check(bag.water==count and rows.is_empty(),"pause blocks drop")
	if c.panel.visible: c.close_panel()
	c.paused=false; game.ui_block=false
	await settle()
	print("GROUND checks ",floor_test.checks.size()," failed ",floor_test.failed)
