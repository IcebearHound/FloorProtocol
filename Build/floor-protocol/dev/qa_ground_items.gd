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
	await tap(KEY_G)
	var rows=data.physical_items.get("ground",{})
	print("GROUND ",rows," hand=",p.inventory.equipped," water=",bag.water," note=",c.notice.text)
	if not check(rows.size()==1 and bag.water==2 and data.supplies.water==2 and p.inventory.equipped=="none","G debits one from the right stack and clears hand"): return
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
	await capture("floor-pickup")
	p.yaw+=PI
	game.ground.transact(p,"ground_take",first)
	check(rows.size()==1,"server rejects pickup from behind")
	p.yaw-=PI
	await tap(KEY_E); await settle()
	game.ground.transact(p,"ground_take",first)
	check(rows.is_empty() and data.supplies.water==3 and bag.water==3 and game.ground.visuals.is_empty(),"E and replay yield exactly one bottle")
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
			await tap(KEY_TAB)
			check(not c.panel.visible,"phone cannot open from floor")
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
		if key=="powerbank": check(c.phone_power.state().bank_uses==1,"bank keeps remaining charge")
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
