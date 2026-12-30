extends "res://dev/qa_road_cars.gd"
## Real phone navigation, catalogue, paint preview, inventory and delivery.
## No showroom dependency. Drive the very car that the workshop repainted.
func click_ride(b: Button):
	var spot=b.get_global_transform_with_canvas()*(b.size*.5)
	var motion=InputEventMouseMotion.new()
	motion.position=spot; motion.global_position=spot
	root.push_input(motion,true)
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT; event.pressed=down
		event.position=spot; event.global_position=spot
		root.push_input(event,true)

func unfolded(node: Control) -> bool:
	var box=node.get_parent()
	while box and not box is ScrollContainer: box=box.get_parent()
	if not box: return false
	var local=box.get_global_transform_with_canvas().affine_inverse()*node.get_global_transform_with_canvas()
	var rect=local*Rect2(Vector2.ZERO,node.size)
	return Rect2(Vector2(-1.,-1.),box.size+Vector2(2.,2.)).encloses(rect)

func press_ride(name: String,scope=null) -> bool:
	var host_node=scope if scope else c.panel_body
	var b=host_node.find_child(name,true,false)
	if not check(b is Button and b.is_visible_in_tree() and not b.disabled,"ride button: "+name): return false
	var parent=b.get_parent()
	while parent and not parent is ScrollContainer: parent=parent.get_parent()
	if parent: parent.ensure_control_visible(b)
	await step(3)
	if not check(is_instance_valid(b) and not b.disabled,"retained "+name): return false
	click_ride(b)
	await step(19)
	return true

func test_model():
	var data=c.model.data; var story=data.five_day
	story.order={"number":story.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	story.history=["D1-01","D1-02","D1-03","D1-04"]
	Events.enter(c.model,"D1-05")
	var phone=c.handbook.phone; var screen=c.aircraft.screen
	c.phone_power.publish(); c.sync_state()
	rides.open_desk=false
	phone.apps.store_section="商城"
	phone.open("shop",false); await step(8)
	if not await ready_phone(): return
	if c.handbook.page!="shop": phone.open("shop",false)
	await step(12)
	if not await press_ride("WatchCatalogue"): return
	if not await press_ride("PhoneBack"): return
	check(c.panel_body.find_child("WatchCatalogue",true,false).is_visible_in_tree(),"shop restored from garage")
	phone.open("drone",false); await step(12)
	if not await press_ride("Fleet_car",screen.hud): return
	check(not screen.hud.info.owned and is_instance_valid(screen.hud.car_view),"starter car preview")
	if not await press_ride("Fleet_motorcycle",screen.hud): return
	check(not is_instance_valid(screen.hud.car_view),"empty motorcycle slot has no car preview")
	if not await press_ride("Fleet_car",screen.hud): return
	if not await press_ride("FleetStore",screen.hud): return
	var list=c.panel_body.find_child("RoadCatalogue",true,false)
	if not check(is_instance_valid(list) and list.cards.size()==Cars.keys().size(),"one loan per installed model"): return
	check(c.panel_body.find_child("RideOrder_motorcycle",true,false) is Button,"existing motorcycle shop")
	check(is_instance_valid(c.panel_body.find_child("VisitArcline",true,false))==c.targets.has("arc_advisor"),"only link to an installed 4S")
	for tag in ["CarName","CarNumber","CarType"]:
		var label=list.find_child(tag,true,false)
		check(is_instance_valid(label) and label.get_line_count()==1 and unfolded(label),"single-line catalogue "+tag)
	check(unfolded(list.find_child("Loan_elva",true,false)),"loan action on first page")
	await photo("car-shop")
	if list.cards.size()>1:
		if not await press_ride("PreviousCar"): return
		check(list.cards[list.index][0]==Cars.keys().back(),"carousel wraps at first")
		if not await press_ride("NextCar"): return
		if list.groups.has("Frack"):
			if not await press_ride("Brand_Frack"): return
			var title=list.find_child("CarName",true,false)
			check(title.text==Cars.name_for(list.cards[list.index][0]) and title.get_line_count()==1,"long model title")
			await photo("car-utility")
			if not await press_ride("Brand_McLaren"): return
	var before=c.social.cents()
	if not await press_ride("Loan_elva"): return
	check(c.social.cents()==before and rides.vehicles.has("elva"),"free shared registration")
	if not await press_ride("Paint_elva"): return
	var booth=c.panel_body.find_child("RideFinish",true,false)
	if not check(is_instance_valid(booth) and booth.key=="elva" and booth.save.disabled,"factory pair opens"): return
	check(unfolded(booth.preview) and unfolded(booth.save),"preview and apply visible without scrolling")
	if not await press_ride("Finish_matte"): return
	check(booth.draft=={"body":Desk.Paint.SAMPLES.elva[0],"finish":"matte"},"material first retains stock pigment")
	if not await press_ride("PaintStock"): return
	check(booth.draft.is_empty(),"reset only current surface")
	if not await press_ride("Swatch_23847b"): return
	if not await press_ride("Finish_metallic"): return
	if not await press_ride("PaintRim"): return
	booth.field.text="#12x"; booth.field.text_changed.emit("#12x")
	check(booth.save.disabled,"incomplete hex not submittable")
	booth.field.text="#C68E54"; booth.field.text_changed.emit("#C68E54")
	if not await press_ride("Finish_satin"): return
	var expected={"body":"23847b","finish":"metallic","rim":"c68e54","rim_finish":"satin"}
	check(booth.draft==expected and not data.watch_round.elva.has("paint"),"preview stays local")
	if shots:
		check(unfolded(booth.save),"two edited surfaces still fit")
		booth.preview.orbit(.24)
		await photo("car-paint-controls")
		var parent=booth.get_parent()
		while parent and not parent is ScrollContainer: parent=parent.get_parent()
		if parent: parent.scroll_vertical=0
		await photo("car-paint-hero")
	if not await press_ride("ApplyPaint"): return
	check(data.watch_round.elva.get("paint",{})==expected and booth.save.disabled,"real submit accepted once")
	if not await press_ride("PhoneBack"): return
	if not check(c.panel_body.find_child("RoadCatalogue",true,false)!=null,"header returns to same garage"): return
	if not await press_ride("Paint_board"): return
	if not await press_ride("Swatch_8d4cbb"): return
	if not await press_ride("Finish_carbon"): return
	if not await press_ride("ApplyPaint"): return
	check(data.watch_round.board.paint=={"body":"8d4cbb","finish":"carbon"} and data.watch_round.elva.paint==expected,"independent board paint")
	if not await press_ride("PaintReset"): return
	if not await press_ride("ApplyPaint"): return
	check(not data.watch_round.board.has("paint"),"factory reset applies only to chosen registration")
	if not await press_ride("ClosePaint"): return
	phone.open("drone",false); await step(12)
	if not check(is_instance_valid(screen.hud),"fleet dashboard"): return
	if not await press_ride("Fleet_car",screen.hud): return
	check(screen.hud.info.key=="elva" and screen.hud.info.paint==expected,"physical car on device dashboard")
	await photo("car-dashboard")
	if not await press_ride("RideView",screen.hud): return
	check(screen.stream and is_instance_valid(screen.camera),"roof feed in real street")
	await photo("car-roof")
	if not await press_ride("Back",screen.hud): return
	if not await press_ride("RidePaint",screen.hud): return
	booth=c.panel_body.find_child("RideFinish",true,false)
	check(is_instance_valid(booth) and booth.key=="elva" and booth.draft==expected,"dashboard opens same paint job")
	c.close_panel(); game.ui_block=false; c.paused=false; c.actions.finish(true); game.pointer.engaged=true
	await step(42)
	if rides.vehicles.has("elva"):
		await on_road(rides.vehicles.elva)
		for id in rides.riders.keys(): rides.leave(id)
