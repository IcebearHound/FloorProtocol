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
	p=game.local_player; p.set_physics_process(false)
	c.set_process(false); c.residential_life.set_process(false)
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
	await click(lift.controls.stops[3].get_global_transform_with_canvas()*Vector2(38,33))
	check(3 in c.model.data.elevator.queue,"click on 4F uses the map's actual stop")
	await capture_view("lift")
	await press(KEY_ESCAPE); check(not c.panel.visible,"close lift without pausing")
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
	c.open_panel("five_fixed_alarm")
	await capture_view("alarm")
	await press(KEY_ESCAPE); check(not c.panel.visible,"return to view after checking the alarm")
	c.model.data.five_day.event="D5-07"
	c.public=c.model.public_view()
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
