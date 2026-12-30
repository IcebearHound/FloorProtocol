extends "res://dev/qa_patrol_seats_relay.gd"
## The guest owns a radio; both clients see its camera and the same delivery.
func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	await step(12)
	if not await joined("ready"): return
	c.actions.finish(true); c.close_panel(); game.ui_block=false; c.paused=false
	var pilot=0
	for id in game.players:
		if int(id)!=1: pilot=int(id)
	var link=c.aircraft
	if host:
		var d=c.model.data
		d.five_day.branches.network_repaired=true
		d.five_day.order={"number":d.five_day.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
		d.five_day.history=["D1-01","D1-02","D1-03","D1-04"]
		preload("res://scripts/campaign/five_day_rules.gd").enter(c.model,"D1-05")
		var profile=c.phone_power.ensure(pilot)
		profile.level=84.; profile.cellular_seconds=600.; profile.settings.airplane=false; profile.settings.cellular=true
		var bag=d.physical_items.bags[c.member_tokens[pilot]]
		for item in ["drone","sandwich","drone_cell"]:
			bag[item]=int(bag.get(item,0))+1
			d.supplies[item]=int(d.supplies.get(item,0))+1
		link.Power.reconcile(d.physical_items)
		link.Power.selected(d.physical_items,c.member_tokens[pilot]).charge=53.5
		c.phone_power.publish()
		d.revision+=1; c.sync_state()
	if not await wait_for(func(): return c.public.five_day.event=="D1-05","guest sees market",60.): return
	var target=c.ORIGIN+Vector3(-13.5,.17,-9.8)
	if host:
		var remote=game.players[pilot]
		remote.global_position=target; remote.last_safe=target; remote.target_pos=target; remote.velocity=Vector3.ZERO
		remote.campaign_pose_history.clear()
		c._restore_pose.rpc_id(pilot,target)
	else:
		if not await wait_for(func(): return p.global_position.distance_to(target)<.5,"guest in courtyard",30.): return
		p.yaw=PI; p.face_yaw(PI)
		c.request("five_delivery","add:bread","phone_shop")
	if not await wait_for(func(): return c.public.five_day.delivery.cart.has("bread"),"guest basket",45.): return
	if not host: c.request("five_delivery","express:1","phone_shop")
	if not await wait_for(func(): return c.public.five_day.delivery.orders.size()==1,"guest submits airborne delivery",45.): return
	var parcel=c.public.five_day.delivery.orders[0]
	check(parcel.express and parcel.paid==88+link.Catalog.DEFINITIONS.bread.price,"agreed drone fee")
	if not await joined("ordered"): return
	if not host: c.request("drone","launch")
	if not await wait_for(func(): return link.rigs.size()==1,"airframe replicates",35.): return
	var owner=link.rigs.keys()[0]
	if host:
		c.request("drone","pack")
		check(link.fleet(c.model.data).has(owner),"observer cannot retrieve guest aircraft")
		var row=link.fleet(c.model.data)[owner]
		var bag=c.model.data.physical_items.bags[c.member_tokens[1]]
		bag.repair_stock=1
		p.inventory.equipped="repair_stock"
		c.sync_state()
		var at=c.ORIGIN+link.point(row)
		p.global_position=at+Vector3(1.35,-1.45,0.)
		p.last_safe=p.global_position; p.target_pos=p.global_position
		p.yaw=PI*.5; p.pitch=-.14; p.face_yaw(p.yaw)
		var give=link.touch(p)
		check(give.begins_with("give:") and link.hint(p).contains("装上"),"nonpilot can hand a held part to a nearby hovering craft")
		c.request("drone","touch",give)
		c.request("drone","touch",give)
		check(row.load=="repair_stock" and bag.repair_stock==0 and p.inventory.equipped=="none","one physical load after replay")
	if not await wait_for(func(): return link.fleet(c.public)[owner].load=="repair_stock","both see the mission cargo",30.): return
	if not await joined("handoff"): return
	if host:
		if not await wait_for(func(): return not p.inventory.busy(p),"hand free",10.): return
		var take=link.touch(p)
		check(take.begins_with("take:"),"receiver can take back the part")
		p.yaw=-PI*.5
		c.request("drone","touch",take)
		check(link.fleet(c.model.data)[owner].load=="repair_stock","old aim cannot grab a parcel")
		p.yaw=PI*.5
		c.request("drone","touch",take)
		c.request("drone","touch",take)
		check(c.model.data.physical_items.bags[c.member_tokens[1]].repair_stock==1,"receiver gets exactly one part")
	if not await wait_for(func(): return link.fleet(c.public)[owner].load=="","both see the empty craft",30.): return
	if not await joined("unladen"): return
	if not host: c.request("drone","load","sandwich")
	if not await wait_for(func():return link.fleet(c.public).get(owner,{}).get("load")=="sandwich","guest load replicated",35.): return
	var start=link.point(link.fleet(c.public)[owner])
	c.handbook.phone.open("drone",false)
	await step(8)
	var deck=link.screen.hud
	if not check(is_instance_valid(deck),"flight controls open"): return
	if host:
		if not check(deck.buttons.has("Channel"),"guest channel listed"): return
		deck.buttons.Channel.pressed.emit()
		deck.popup.get_node("Feed1").pressed.emit()
		await step(6)
	check(deck.live and link.screen.watch==owner and link.screen.camera.is_current(),"both view guest lens")
	check(deck.own!=host and deck.buttons.has("DronePack")!=host,"only guest has controls")
	if not host and not await wait_for(func(): return ahead_of_chapter(link.tracks.get(owner)),"fast flight poses between snapshots",10.): return
	check(deck.energy>45. and deck.energy<=53.5 and deck.seconds>0 and deck.serial==1,"both receivers read the same airframe")
	check(deck.battery<70 if host else deck.battery>70,"the phone meter belongs to the viewer")
	if host:
		c.request("drone","swap","1")
		c.request("drone","return")
		check(link.fleet(c.model.data)[owner].phase=="manual" and not deck.buttons.has("DroneSwap") and c.model.data.physical_items.bags[owner].drone_cell==1,"observer cannot command return or consume cells")
	if not await joined("packed"): return
	if not host:
		var stick=InputEventKey.new()
		stick.physical_keycode=KEY_SPACE; stick.keycode=KEY_SPACE; stick.pressed=true
		Input.parse_input_event(stick); Input.flush_buffered_events()
		await step(45)
		stick.pressed=false
		Input.parse_input_event(stick); Input.flush_buffered_events()
	if not await wait_for(func(): return link.point(link.fleet(c.public)[owner]).y>start.y+2.,"guest steers on host",45.): return
	if not await joined("moved"): return
	if not host:
		deck.buttons.DroneSwap.pressed.emit()
		deck.popup.get_node("SwapCell").pressed.emit()
	if not await wait_for(func(): return deck.energy>95. and c.public.physical_items.bags[owner].drone_cell==0,"guest changes battery once on both clients",30.): return
	if not await joined("swapped"): return
	if host:
		link.fleet(c.model.data)[owner].unit.charge=9.98
		c.sync_state()
	if not await wait_for(func(): return link.fleet(c.public)[owner].phase in ["return","docked"],"failsafe state replicates",35.): return
	if not await wait_for(func(): return link.fleet(c.public)[owner].phase=="docked" and not deck.live and link.screen.camera==null,"both lenses release at the pad",75.): return
	if not await joined("docked"): return
	if not host: deck.buttons.DronePack.pressed.emit()
	if not await wait_for(func():return link.rigs.is_empty(),"recall replicated",45.): return
	check(link.tracks.is_empty(),"recall retires flight playback")
	if not await wait_for(func():return not deck.live and link.screen.camera==null,"both leave guest lens",10.): return
	c.close_panel()
	check(link.Power.selected(c.public.physical_items,owner).charge<20.,"flat battery survives guest recovery")
	check(c.public.physical_items.bags[owner].drone==1 and c.public.physical_items.bags[owner].sandwich>=1,"both items returned")
	if not await wait_for(func(): return c.public.five_day.delivery.orders[0].status=="express" and c.five_day.delivery.rush_box.visible,"touchdown replicated",90.): return
	await joined("finish")
