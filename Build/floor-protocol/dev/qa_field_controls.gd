extends "res://dev/qa_galgame.gd"
## Use the real scene, pointer dispatch and owner requests with isolated
## inventory, store and power fixtures, never external saves.
var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

func frames(n=5):
	for i in n: await process_frame

func capture_view(tag: String):
	await frames()
	if c.panel.visible:
		var viewport=c.panel_body.get_parent()
		check(c.panel.size.x<=1440 and c.panel.get_rect().end.y<=900 and c.panel_body.size.x<=viewport.size.x+1,tag+" fits the interaction surface")
	if DisplayServer.get_name()=="headless" or out.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(out.path_join(tag+".webp"),true,.94)

func control_named(title: String):
	for b in c.panel_body.find_children("*","Button",true,false):
		if b.accessibility_name==title or b.text==title: return b
	return null

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames()
	game.pointer=TestPointer.new(); game.pointer.setup(game)
	c=game.campaign; c.model.save_path="user://qa-field-controls.json"
	game.start_campaign(false); game.set_physics_process(false)
	p=game.local_player
	c.set_process(false); c.residential_life.set_process(false)
	# Wait for the local camera to switch from the avatar layer to
	# first-person visibility before freezing the actor at each prop.
	await physics_frame; await physics_frame
	p.set_physics_process(false)
	game.pointer.focused=true; game.pointer.engaged=true
	c.refresh_loaded_hud()
	c.prompt.text=c.actions.hints("home_door")
	await capture_view("context")
	c.prompt.text=""
	c.interaction_indicator.present(preload("res://scripts/interaction_feedback.gd").hold("box","拆开纸箱",2.,1.15,true,"preview"))
	await capture_view("holding")
	c.interaction_indicator.reset()
	c.handbook.phone.apps.store_section="蜂窝时长"
	c.handbook.open("shop"); await frames(26); await capture_view("pack")
	c.close_panel()
	var lift=c.elevator
	p.position=c.ORIGIN+lift.center()+Vector3.UP*float(c.public.elevator.y)
	check(lift.inside(p,.05),"fixture is inside the original cabin")
	c.open_panel("lift_control"); c.refresh_loaded_hud(); c.refresh_story_notice({}); await frames()
	await press(KEY_2); await frames()
	check(1 in c.model.data.elevator.queue,"floor key 2 reaches host queue")
	check(not c.panel.visible and not c.paused,"an accepted stop stows the insert")
	c.open_panel("lift_control"); await frames()
	var four=lift.controls.stops[3]
	var center=four.get_global_transform_with_canvas()*(four.size*.5)
	await hover(center); await click(center)
	check(3 in c.model.data.elevator.queue,"click on 4F uses the map's actual stop")
	c.open_panel("lift_control"); await capture_view("lift")
	await press(KEY_ESCAPE); check(not c.panel.visible and not c.paused,"close lift without pausing")
	p.position=c.Layout.home_point(c,"EntryInside")
	c.model.data.flags.fridge_storage={"food":2}
	c.model.data.supplies.food=2
	c.public=c.model.public_view()
	c.open_panel("fridge"); c.refresh_loaded_hud(); c.refresh_story_notice({})
	await capture_view("fridge")
	var stored=c.panel_body.find_children("*","Button",true,false).filter(func(b): return b.accessibility_name.begins_with("取出") and not b.disabled)
	check(not stored.is_empty(),"food has an individual take action")
	c.close_panel()
	c.handbook.open("inventory"); c.refresh_loaded_hud(); await capture_view("bag")
	c.close_panel()
	var power=c.phone_power.ensure(1); power.cellular_seconds=999.
	power.settings=power.get("settings",{}); power.settings.cellular=true
	c.phone_power.peers[1]=power
	c.model.data.five_day.event="D2-02"
	c.model.data.day=2
	c.handbook.phone.apps.store_section="商城"
	c.model.data.five_day.order={"number":"A02-101","status":"received"}
	c.model.data.five_day.delivery=c.five_day.delivery.initial()
	c.public=c.model.public_view()
	c.handbook.open("tasks"); await frames(30); await capture_view("tasks")
	check(c.phone_power.online(),"host handset has cellular time after the intro")
	c.handbook.open("shop"); await frames(20)
	var button=control_named("加购"+c.five_day.delivery.Catalog.title("water"))
	check(is_instance_valid(button) and not button.disabled,"shop has a live water button")
	if is_instance_valid(button):
		button.pressed.emit(); await frames()
		check(c.model.data.five_day.delivery.cart.get("water",0)==1,"one press adds one item to the host cart")
		c.handbook.open("shop"); await frames(14)
		await capture_view("shop")
		var remove=control_named("移除："+c.five_day.delivery.Catalog.title("water"))
		check(is_instance_valid(remove),"minus appears only for a real cart entry")
		if remove:
			remove.pressed.emit(); await frames()
			check(c.model.data.five_day.delivery.cart.is_empty(),"minus removes a unit without charging")
	else: await capture_view("shop")
	c.close_panel()
	c.model.data.five_day.event="D5-03"; c.model.data.five_day.items.blueprint=true
	c.public=c.model.public_view()
	c.open_panel("five_archive"); await frames()
	await press(KEY_3)
	var diagrams=c.panel_body.get_children().filter(func(node): return node.get_script()==preload("res://scripts/campaign/five_day_blueprint.gd"))
	check(diagrams.size()==1 and diagrams[0].selected==2 and diagrams[0].note.text.contains("导索"),"blueprint highlights the selected route and note")
	check(not c.handbook.phone.device.visible,"switching straight from handset to blueprint clears the stowing phone")
	await capture_view("blueprint")
	c.close_panel()
	c.open_panel("five_well_watch"); await frames()
	check(c.field_panel.keys.size()==4,"four live bindings for well and toolkit")
	await capture_view("well")
	c.close_panel(); c.five_day.underground.watch.clear()
	c.model.data.five_day.event="D5-04"; c.public=c.model.public_view()
	c.public.five_day.world.preparation={"alarm_energy":39.}
	c.public.five_day.world.well_aid={"alarm_on":true}
	c.public.supplies.battery=1
	if c.public.has("physical_items"):
		var stock=preload("res://scripts/campaign/physical_items.gd").bag(c.public,c.public.physical_items.members[str(p.peer_id)])
		stock.battery=1
	c.open_panel("five_fixed_alarm")
	await capture_view("alarm")
	check(control_named("关外放")!=null and control_named("更换备用电池").visible,"active low-charge alarm offers shutoff and one-cell replacement")
	c.public.five_day.world.preparation.alarm_energy=77.
	c.public.five_day.world.well_aid.alarm_on=false; await create_timer(.35).timeout
	check(control_named("开外放")!=null and not control_named("更换备用电池").visible,"live alarm state removes the battery key when the level recovers")
	check(c.field_panel.keys[KEY_1]==control_named("开外放") and c.field_panel.keys[KEY_2]==control_named("更换备用电池"),"the keys operate the physical controls, never a duplicate list")
	await capture_view("alarm-full")
	c.public.five_day.world.preparation.alarm_energy=0.
	c.public.supplies.battery=0
	await create_timer(.35).timeout
	check(not c.field_panel.keys[KEY_1].visible and not c.field_panel.keys[KEY_2].visible,"no offer without power or a spare")
	await capture_view("alarm-empty")
	await press(KEY_1); await press(KEY_2)
	check(c.panel.visible and c.modal_key=="five_fixed_alarm","inactive keys cannot close the unit or send an action")
	await press(KEY_ESCAPE); check(not c.panel.visible,"return to view after checking the alarm")
	check(await inserts(),"all interactive inserts reached their final inspection")
	c.model.data.five_day.event="D5-07"
	c.public=c.model.public_view()
	c.public.five_day.world.medical_care={"consumed":true,"record":{"issued":true},"lamp_fixed":true,"light_seconds":132.,"comfort":true}
	c.open_panel("bath"); await frames()
	var fired=[]
	var one=control_named("准备休息")
	if one: one.pressed.connect(func(): fired.append(1))
	await press(KEY_1,true); check(fired.is_empty(),"number auto-repeat doesn't choose")
	await press(KEY_1); check(fired==[1],"number selects one field action via game input")
	if c.panel.visible: c.close_panel()
	c.open_panel("pause"); await frames()
	check(c.field_panel.keys.is_empty() and c.modal_key=="pause" and c.field_panel.owner.is_empty(),"field bindings released even if the action closed the panel")
	c.close_panel()
	game.return_menu(); await frames()
	print("ACTIONS ",checks.size()," checks ",failures.size()," failures")
	game.free(); await frames(); quit(0 if failures.is_empty() else 1)

func inserts():
	var f=c.public.five_day; var world=f.world
	f.event="D2-02"
	var orders=c.five_day.delivery.initial()
	orders.orders=[{"id":5,"number":"HY-EX-0502","status":"station","goods":{"water":2,"food":3,"bread":2,"battery":3,"parts":2,"aid":1,"camera":1,"powerbank":1,"spiderbot":1}},{"id":6,"number":"HY-EX-0503","status":"station","goods":{"battery":2}}]
	f.delivery=orders
	c.open_panel("five_extra_pickup"); await capture_view("slip")
	var slip=c.panel_body.get_child(-2)
	check(c.panel.size.y<600 and slip.next.get_global_rect().end.y<c.panel.get_global_rect().end.y,"even a full shipment keeps next and close on screen at first layout")
	await press(KEY_1)
	check(slip.serial=="HY-EX-0503" and orders.orders[0].status=="station" and not orders.orders[0].get("station_examined",false),"paging slips never examines a box or claims the queue out of turn")
	c.close_panel()
	orders.orders[1].status="door"; orders.orders[1].attempts=1
	orders.visit={"order":6,"examined":false,"checked":false,"observed":"QA-HIDDEN"}
	world.actors={"optional_courier":{"phase":"waiting"}}
	c.open_panel("five_extra_package"); await frames()
	slip=c.panel_body.get_child(-2)
	check(not slip.contents.text.contains("QA-HIDDEN") and slip.ring.visible and slip.refuse.visible,"unexamined waybill keeps physical evidence hidden and offers a callback")
	orders.visit.observed="灰纸箱：House · HY-EX-0503。\n面单货物：电池 ×2。快递员愿意放下箱子，退到门外小路等候。"
	orders.visit.examined=true; await create_timer(.4).timeout
	check(slip.contents.text==orders.visit.observed,"observed physical label appears without reopening the slip")
	await capture_view("parcel")
	orders.orders[1].attempts+=1
	await create_timer(.4).timeout
	check(not c.panel.visible,"a replacement delivery closes the old waybill rather than retargeting its buttons")
	f.event="D5-05"; f.done={"wire":true,"archive":true,"radio":true}; f.branches={}
	c.handbook.open("tasks"); await frames(29)
	await capture_view("signals")
	var radio=c.panel_body.find_child("Pin_pipe",true,false)
	var hatch=c.panel_body.find_child("Pin_five_hatch",true,false)
	check(is_instance_valid(radio) and is_instance_valid(hatch),"both the receiver and the hatch are discoverable without choosing")
	if is_instance_valid(radio):
		radio.pressed.emit(); await frames()
		check(c.handbook.tracked_place=="pipe" and not f.branches.has("broadcast_choice"),"the radio map pin never commits the choice")
	c.close_panel()
	f=c.public.five_day; world=f.world
	f.event="D5-05"
	world.false_platform={"danger":{"lost":{"phase":"caught"}},"votes":{}}
	c.open_panel("five_false_retry")
	await press(KEY_1); await press(KEY_J,true)
	check(c.modal_key=="five_false_retry" and c.field_panel.keys.is_empty() and world.false_platform.votes.is_empty(),"inventory numbers and repeat cannot consent to a rollback")
	await capture_view("fork")
	await press(KEY_ESCAPE)
	check(not c.panel.visible and world.false_platform.votes.is_empty(),"Escape keeps survivors without casting a vote")
	f.event="D5-07"; f.done={"record":true}; f.branches={}
	world.medical_care={"priority":"","lamp_fixed":true,"light_seconds":132.}
	world.preparation={"backup_seconds":0.}
	c.open_panel("five_medical_power"); await frames()
	check(control_named("门外监控").disabled and not control_named("操作面照明").disabled,"no backup power disables only monitoring")
	await press(KEY_2)
	check(c.panel.visible and f.branches.is_empty(),"depleted camera branch cannot be selected by key")
	world.preparation.backup_seconds=420.
	await create_timer(.35).timeout
	var rocker=control_named("门外监控")
	var center=rocker.get_global_transform_with_canvas()*(rocker.size*.5)
	await hover(center); await capture_view("switch")
	var hits=[]
	rocker.pressed.connect(func(): hits.append(1))
	await click(center)
	check(hits==[1] and not c.panel.visible,"a click on the rocker submits once and leaves inspection")
	# A real click issued a host request and replaced the public snapshot.
	f=c.public.five_day; world=f.world
	f.event="D5-07"
	world.medical_care={"priority":"","lamp_fixed":true,"light_seconds":132.}
	c.open_panel("five_medical_lamp"); await capture_view("torch")
	check(c.panel.visible and control_named("用一节储备电池补充手电")!=null,"low mounted flashlight exposes a spare cell")
	c.close_panel()
	# Train optics post an observation which replaces the local snapshot.
	# Enter the station on the host so the medical counter after it is live.
	c.State.FiveDay.enter(c.model,"E-02")
	f=c.model.data.five_day
	f.injury={"part":"前臂","treated":true}
	f.done={"route":true,"batch":true}
	var desk=c.five_day.evacuation
	c.model.data.total_time=maxf(5.,c.model.data.total_time)
	desk.initialize()
	desk.state().line={"invited":false,"dial_at":0.}
	desk.state().sources.callback.registry.clear()
	c.public=c.model.public_view()
	desk.visuals()
	for key in ["receiver","phone","terminal","train","medic"]:
		c.five_day.evacuation.record_key="five_evac_"+key
		c.open_panel("five_evac_record")
		await capture_view("desk-"+key)
		check(c.field_panel.has_dock and c.panel.visible,"actual field insert mounted at "+key)
		if key=="train":
			check(c.public.five_day.event=="E-02","checking the train returns a station snapshot")
		if key=="phone":
			var reg=c.field_panel.keys.get(KEY_Q)
			check(is_instance_valid(reg) and reg.is_visible_in_tree() and reg==control_named("补登记"),"callback offers a missing resident their own registration")
		c.close_panel()
	return true
