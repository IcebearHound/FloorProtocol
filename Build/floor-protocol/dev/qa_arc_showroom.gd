extends "res://dev/qa_five_day_continuous.gd"
## Focused dealership acceptance using an isolated host save. Do not walk
## the story: use the first day and evening to exercise the shop.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Motors=preload("res://scripts/campaign/arc_catalog.gd")
const Plates=preload("res://scripts/campaign/arc_prints.gd")
const Sales=preload("res://scripts/campaign/arc_sales.gd")
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
var hall
var handset
var cash
var tour_only=false
var reached_end=false

func photo(tag: String,clean:=false):
	if DisplayServer.get_name()=="headless" or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): return
	var visibility=[game.hud.visible,c.ui.visible]
	if clean:
		game.hud.hide()
		c.ui.hide()
	await step(8)
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	game.hud.visible=visibility[0]
	c.ui.visible=visibility[1]
	check(frame.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(tag+".png"))==OK,"captured "+tag)
	print("ARC_FRAME ",tag," size=",frame.get_size()," at=",hall.to_local(p.position)," aim=",c.aim())

func pose_at(foot: Vector3,view: Vector3):
	var at=hall.to_global(foot)
	p.global_position=at; p.target_pos=at; p.last_safe=at
	p.velocity=Vector3.ZERO; p.grounded=true; p.motion_guard.air_since=-1.
	await look_at_showroom(view)

func look_at_showroom(view: Vector3):
	for i in 3:
		var to=hall.to_global(view)-p.camera.global_position
		p.yaw=atan2(-to.x,-to.z)
		p.pitch=atan2(to.y,Vector2(to.x,to.z).length())
		await step(4)

func click_button(label: String) -> bool:
	# The handset rises from below the screen. A button already exists
	# during that animation but a real pointer cannot hit it there.
	var b: Button
	var at=Vector2.INF
	var settled=0
	for i in 60:
		await process_frame
		b=c.panel_body.find_child(label,true,false) as Button
		if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled: continue
		var center=b.get_global_transform_with_canvas()*(b.size*.5)
		settled=settled+1 if center.distance_to(at)<.2 and root.get_visible_rect().has_point(center) else 0
		at=center
		if settled>=2: break
	if not check(b is Button and b.is_visible_in_tree() and not b.disabled,"visible enabled "+label):
		await photo("failed-"+label)
		return false
	var point=InputEventMouseMotion.new()
	point.position=at; point.global_position=at; root.push_input(point,true)
	var sent=[false]
	b.pressed.connect(func(): sent[0]=true,CONNECT_ONE_SHOT)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.position=at; ev.global_position=at; ev.pressed=down; ev.button_index=MOUSE_BUTTON_LEFT
		root.push_input(ev,true)
	await step(9)
	if sent[0]: return true
	await photo("missed-"+label)
	return check(false,"mouse missed "+label+" at "+str(at)+", hovered: "+str(root.gui_get_hovered_control()))

func hit_e(station: String) -> bool:
	await aim(c.targets[station])
	c.update_interaction_prompt()
	if not check(c.aim()==station,"physical line of sight to "+station): return false
	key(KEY_E); key(KEY_E,false)
	await step(8)
	return check(c.modal_key==Motors.COUNTER and c.panel_body.has_node("ArcGallery"),"E opens sales folio: "+station)

func gallery(): return c.panel_body.get_node_or_null("ArcGallery")

func route():
	tour_only=OS.get_cmdline_user_args().has("--gallery-tour")
	await showroom_route()
	check(reached_end,"completed the showroom route through "+("the signed quote preview" if tour_only else "payment, handover, save and overflow"))

func showroom_route():
	var orders_only=OS.get_cmdline_user_args().has("--orders-only")
	OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone
	var d=c.model.data
	var f=d.five_day
	cash=c.social.account(1)
	hall=c.map.get_node_or_null("Buildings/ArcMotors")
	if not check(is_instance_valid(hall) and c.targets.has(Motors.DESK),"street, doors and advisor bound"): return
	if DisplayServer.get_name()!="headless" and not orders_only:
		root.size=Vector2i(1440,900)
		await process_frame
		var initial=hall.to_local(p.global_position)
		var look=Vector2(p.yaw,p.pitch)
		await pose_at(Vector3(5.6,.045,23.639),Vector3(0,6.1 if hall.has_node("Gallery2") else 2.45,6.52))
		await photo("day-front",true)
		await pose_at(Vector3(.18,.042,8.04),Vector3(0,1.49,-3.51))
		await photo("day-door",true)
		await pose_at(Vector3(-.69,.042,3.936),Vector3(4.914,1.077,2.))
		await photo("day-jade",true)
		await pose_at(initial,initial+Vector3.FORWARD)
		p.yaw=look.x; p.pitch=look.y
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=false
	c.phone_power.publish(); c.sync_state()
	handset.open("home",false)
	await step(8)
	if not await ready_phone(): return
	if not orders_only:
		await visit_showroom()
		if not failures.is_empty(): return
	else:
		c.close_panel()
		c.campaign_inventory.equip("none")
	await visit_counter()

func visit_showroom():
	handset.open("home",false)
	await photo("01-home")
	if not await click_button("Open_arcline"): return
	await photo("02-phone")
	if not check(gallery()!=null,"standalone app"): return
	check(gallery().lineup==hall.inventory,"same offer in phone, peer projection and showroom")
	check(c.network_view(c.public).arc_stock==gallery().lineup,"only installed offers projected to peers")
	check(Motors.stock(1,["elva","jade","motorcycle"]).is_empty(),"a base-game room cannot advertise local optional models")
	for model in Motors.Cars.DUTY:
		check(not Motors.available(model) and not model in gallery().lineup and not c.targets.has("arc_car_"+model),"no display or quote for "+model)
	for item in gallery().lineup:
		check(c.targets.has("arc_car_"+item) and c.targets.has("arc_card_"+item),"physical vehicle and specification: "+item)
		var total=Motors.cost(item)
		check(Plates.EDITION[item][1]*100==total,"printed price = signed price for "+item)
		for n in Motors.TERMS:
			var sum=Motors.down(total,n)
			for i in n: sum+=Motors.instalment(total,n,i)
			check(sum==total,"balanced %d terms: "%n+item)
	if not await click_button("ArcList"): return
	await photo("03-list")
	if hall.has_node("Gallery3"):
		if not await click_button("ArcFloor3"): return
		await photo("03-coupe-list")
		if not await click_button("ArcPick_"+Motors.stock(2).back()): return
		await photo("03-coupe-photo")
		if not await click_button("ArcList"): return
		if not await click_button("ArcFloor1"): return
	if not await click_button("ArcPick_motorcycle"): return
	await photo("04-bike")
	if not await click_button("ArcLocate"): return
	await step(15)
	check(c.handbook.page=="map" and c.handbook.tracked_place==Motors.DESK,"navigation to the dealer")
	await photo("05-map")
	c.close_panel()
	c.campaign_inventory.equip("none")
	await pose_at(Vector3(3.87,.04,22.65),Vector3(0,6.22 if hall.has_node("Gallery2") else 2.49,6.6))
	await photo("06-exterior",true)
	await pose_at(Vector3(0,.03,10.47),Vector3(0,1.45,-3.8))
	if not await walk_line("automatic door into 4S",hall.to_global(Vector3(0,.032,5.14))): return
	check(hall.slide>1.1,"automatic doors open for a walking visitor")
	await pose_at(Vector3(0,.039,6.859),Vector3(0,1.54,-3.61))
	await photo("07-interior",true)
	await pose_at(Vector3(-2.58,.035,5.59),Vector3(-5.85,1.08,2.04))
	await photo("08-elva",true)
	await pose_at(Vector3(-2.14,.034,-.24),Vector3(-6.31,1.21,-3.78))
	await photo("09-motorcycle",true)
	await pose_at(Vector3(2.77,.033,-1.03),Vector3(6.71,1.456,-4.88))
	await photo("10-lounge",true)
	if hall.has_node("Gallery2"):
		await pose_at(Vector3(-4.22,.038,5.99),Vector3(-9.58,1.78,5.1))
		if not await stairs(1): return

func visit_counter():
	await pose_at(Vector3(2.02,.033,2.67),Vector3(5.64,.78,2.13))
	if not await hit_e("arc_car_jade"): return
	await photo("11-display")
	if not check(gallery().channel=="exhibit" and gallery().sku=="jade" and not c.panel_body.find_child("ArcConfirm",true,false),"viewing a car is not signing an order"): return
	if not await click_button("ArcTerm24"): return
	if not await click_button("ArcReserve"): return
	var original=cash.cents
	if not tour_only:
		c.request(Motors.ACTION,"jade",Sales.quote(c,"desk","buy",24,298000,cash))
		check(cash.cents==original,"counter order out of reach is refused")
	await pose_at(Vector3(0,.038,-1.654),Vector3(0,1.45,-4.54))
	await photo("12-advisor",true)
	if not await hit_e(Motors.DESK): return
	if not check(gallery().sku=="jade" and gallery().terms==24,"advisor remembers selected finish and term"): return
	if not await click_button("ArcTerm0"): return
	check(c.panel_body.find_child("ArcReview",true,false).disabled,"full-price payment unaffordable in a new save")
	if not await click_button("ArcTerm24"): return
	await photo("13-order")
	if not await click_button("ArcReview"): return
	await photo("14-review")
	if not check(cash.cents==original,"quote does not deduct funds"): return
	if tour_only:
		c.close_panel()
		reached_end=true
		return
	await purchase(original)

func stairs(index: int) -> bool:
	var h=(index-1)*Motors.RISE
	var upper=h+Motors.RISE
	if not await walk_line("reach flight "+str(index),hall.to_global(Vector3(-9.71,h+.03,6.04))): return false
	await look_at_showroom(Vector3(-9.68,h+4.52,-3.2))
	await photo("stairs-"+str(index),true)
	if not await walk_line("walk to level "+str(index+1),hall.to_global(Vector3(-9.68,upper+.03,-5.78))): return false
	if not check(c.residential_space.clear_position(c,p.position) and absf(p.position.y-h-Motors.RISE)<.15,"walkable upper landing"): return false
	if not await walk_line("turn onto the gallery floor",hall.to_global(Vector3(-8.102,upper+.03,-5.8)),false,.075): return false
	if not await walk_line("walk past rear bumper",hall.to_global(Vector3(-8.144,upper+.03,-.066))): return false
	await look_at_showroom(Vector3(2.19,upper+1.62,-.22))
	await photo("gallery-"+str(index+1),true)
	var listing=Motors.stock(index).front()
	if not await hit_e("arc_card_"+listing): return false
	if not check(gallery().sku==listing,"the upstairs price stand selects its own car"): return false
	c.close_panel()
	if index==1 and hall.has_node("Gallery3"):
		if not await walk_line("continue to the next flight",hall.to_global(Vector3(-8.148,upper+.03,5.844))): return false
		if not await stairs(2): return false
		if not await walk_line("turn back around the stair spine",hall.to_global(Vector3(-8.103,upper+.03,5.82)),false,.075): return false
	if not await walk_line("return to the staircase",hall.to_global(Vector3(-8.147,upper+.03,-5.77))): return false
	if not await walk_line("arrive at the down sign",hall.to_global(Vector3(-9.72,upper+.03,-5.781))): return false
	if not await walk_line("walk down from level "+str(index+1),hall.to_global(Vector3(-9.68,h+.03,5.67))): return false
	return true

func purchase(original: int):
	for i in Sales.Pavilion.BAYS.size():
		var point=Motors.PLAZA-Vector3(Sales.Pavilion.BAYS[i],0,Sales.Pavilion.DELIVERY)
		var blocked=[]
		for item in Motors.installed():
			var kind=Motors.model(item)
			if item=="jade": continue
			if not c.rides.delivery_at(kind,point,0.).origin.is_finite(): blocked.append(kind)
		check(blocked.is_empty(),"clear handover bay %02d, blocked models: "%(i+1)+str(blocked))
	var stale=gallery().quote
	if not await click_button("ArcConfirm"): return
	var key_car=gallery().unit
	print("ARC_BUY sku=jade page=",gallery().page," warning=",gallery().warning," bay=",gallery().bay," unit=",key_car," funds=",cash.cents)
	if not check(gallery().page=="receipt" and cash.cents==original-298000,"only the 10% down payment leaves the wallet"): return
	await photo("15-keys")
	var d=c.model.data
	var first_size=d.watch_round.size()
	check(d.watch_round[key_car].get("paint",{})==Motors.paint("jade") and key_car in cash.garage,"private car registered with its actual paint")
	if not check(gallery().bay>0 and c.rides.vehicles.has(key_car),"new car delivered in front of dealership"): return
	var vehicle=c.rides.vehicles[key_car]
	var point=hall.to_local(vehicle.frame.origin)
	var bay_point=Vector3(Sales.Pavilion.BAYS[gallery().bay-1],0,Sales.Pavilion.DELIVERY)
	check(point.distance_to(bay_point)<.28,"real chassis matches the receipt bay")
	check(vehicle.frame.origin.distance_to(Motors.Round.decode(d.watch_round[key_car].park)+c.ORIGIN)<.004,"chassis matches the parked position on disk")
	c.request(Motors.ACTION,"jade",stale)
	check(cash.cents==original-298000 and d.watch_round.size()==first_size,"replaying a signed quote cannot purchase a duplicate")
	if not await click_button("ArcDone"): return
	await pose_at(point+Vector3(3.73,.04,4.19),point+Vector3.UP*.83)
	await photo("16-delivery",true)
	# The receipt promises a usable car, not a second showroom model.
	# Take the actual driver's seat and leave the car parked in its bay.
	await pose_at(point+Vector3(1.716,.04,0),point+Vector3.UP*.83)
	if not check(c.rides.nearest(p)==vehicle and c.rides.blocked(p,vehicle).is_empty(),"driver can approach the delivered car: "+c.rides.hint(p)): return
	key(KEY_E); key(KEY_E,false)
	await step(82)
	if not check(vehicle.seats[0]==1 and vehicle.ready_to_move(),"E hands the buyer the driver's seat"): return
	key(KEY_E); key(KEY_E,false)
	await step(78)
	if not check(not c.rides.riders.has(1) and not p.traversing,"buyer steps out at the handover bay"): return
	handset.open("home",false)
	await step(6)
	if not await ready_phone(): return
	if not await click_button("Open_arcline"): return
	if not await click_button("ArcList"): return
	if not await click_button("ArcPick_motorcycle"): return
	if not await click_button("ArcTerm12"): return
	if not await click_button("ArcReview"): return
	await photo("17-mobile-sign")
	if not await click_button("ArcConfirm"): return
	var bike=gallery().unit
	print("ARC_BUY sku=motorcycle page=",gallery().page," warning=",gallery().warning," bay=",gallery().bay," unit=",bike," funds=",cash.cents)
	if not check(gallery().page=="receipt" and cash.cents==original-298000-68990 and c.rides.vehicles.has(bike),"mobile motorcycle order delivered for ¥689.90"): return
	check(not bike in Bank.assets(d,cash),"financed motorcycle cannot secure a second loan")
	await photo("18-mobile-keys")
	var bay_key=Motors.BAY+str(gallery().bay)
	if not await click_button("ArcDone"): return
	check(c.handbook.page=="map" and c.handbook.tracked_place==bay_key and c.targets.has(bay_key),"pickup navigation points at the numbered bay")
	handset.open("arcline",false)
	await step(12)
	if not await click_button("ArcGarage"): return
	await photo("19-contracts")
	if not await click_button("ArcPeriod_"+bike): return
	if not await click_button("ArcConfirm"): return
	check(cash.auto_orders[bike].completed==0 and cash.cents==original-366990,"insufficient funds do not advance an instalment")
	for model in Motors.Cars.DUTY:
		var previous=cash.cents
		c.request(Motors.ACTION,model,Sales.quote(c,"app","buy",12,100,cash))
		check(cash.cents==previous and not model in cash.get("garage",[]),"host refuses "+model)
	Motors.Cash.credit(d,c.member_tokens[1],700000,"专项验收 · 还款资金")
	c.sync_state()
	var credit=int(cash.cents)
	if not await click_button("ArcPeriod_"+bike): return
	var once=gallery().quote
	if not await click_button("ArcConfirm"): return
	check(cash.auto_orders[bike].completed==1 and cash.cents==credit-51742,"manual period posts exactly once")
	c.request(Motors.ACTION,bike,once)
	check(cash.auto_orders[bike].completed==1,"duplicate repayment rejected")
	if not await click_button("ArcGarage"): return
	if not await click_button("ArcSettle_"+bike): return
	if not await click_button("ArcConfirm"): return
	check(Motors.due(cash.auto_orders[bike])==0 and cash.cents==credit-620910 and bike in Bank.assets(d,cash),"early settlement clears the last cent and releases collateral")
	await photo("20-cleared")
	c.close_panel()
	var restored=c.model.get_script().new()
	if not check(restored.load_game(c.model.save_path) and not restored.loaded_backup,"read committed isolated save, not its backup"): return
	var token=c.member_tokens[1]
	var owner=restored.data.personal_wallets[token]
	check(owner.auto_orders==cash.auto_orders and owner.cents==cash.cents and restored.data.watch_round[key_car].paint.body=="23847b","save restores both contracts, owner, paint and balance")
	if not check(restored.data.get("checkpoint",{}).has("five_day"),"a real retry checkpoint exists"): return
	# Distinguish a real rollback from the restore method declining to act.
	owner.cents=0
	restored.restore_checkpoint()
	var retry=restored.data.personal_wallets[token]
	check(retry.cents==cash.cents and retry.auto_orders==cash.auto_orders and restored.data.watch_round.has(bike),"story retry cannot separate the debit and both deliveries")
	await extra_deliveries(d,token)

func extra_deliveries(d: Dictionary,token: String):
	# Two live vehicles already occupy places. Buy another by phone at
	# full price, then fill the last place and test a stored delivery.
	Motors.Cash.credit(d,token,5000000,"专项验收 · 交车资金")
	c.sync_state()
	handset.open("arcline",false)
	await step(12)
	if not await ready_phone(): return
	var sku=Motors.stock(1).front() if hall.has_node("Gallery2") else "elva"
	if not await click_button("ArcList"): return
	if not await click_button("ArcFloor"+str(Motors.level(sku)+1)): return
	if not await click_button("ArcPick_"+sku): return
	if not await click_button("ArcTerm0"): return
	if not await click_button("ArcReview"): return
	var before=cash.cents
	if not await click_button("ArcConfirm"): return
	var car=gallery().unit
	if not check(gallery().page=="receipt" and cash.cents==before-Motors.cost(sku) and not Motors.owed(cash,car) and c.rides.vehicles.has(car),"full purchase of "+sku+" delivered without financing"): return
	var marker=c.social.wallet_marker(cash)
	var expected=cash.cents
	for proposal in [[12,1],[6,68990]]:
		c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",proposal[0],proposal[1],cash))
	check(cash.cents==expected and c.social.wallet_marker(cash)==marker,"invalid term and forged price cannot charge the account")
	# Make a single save impossible: the current temporary save is a file,
	# not a directory. The next real order must still get this serial.
	var path=c.model.save_path
	var candidate=Motors.Round.next_key(d.watch_round,"motorcycle")
	var prior=d.checkpoint
	c.model.save_path=path.path_join("blocked")
	c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",24,68990,cash))
	c.model.save_path=path
	check(c.model.deposit.get("ok")==false and cash.cents==expected and c.social.wallet_marker(cash)==marker and is_same(d.checkpoint,prior),"write failure restores the wallet, ledger and retry point")
	check(not (candidate in cash.garage or cash.auto_orders.has(candidate) or d.watch_round.has(candidate) or c.rides.vehicles.has(candidate)),"failed save leaves no vehicle or finance contract")
	var ordered=[]
	for i in 2:
		var id=Motors.Round.next_key(d.watch_round,"motorcycle")
		c.request(Motors.ACTION,"motorcycle",Sales.quote(c,"app","buy",24,68990,cash))
		await step(3)
		if not check(id in cash.garage and cash.auto_orders.has(id),"additional motorcycle registered exactly once"): return
		ordered.append(id)
	check(c.rides.vehicles.has(ordered.front()) and not c.rides.vehicles.has(ordered.back()) and d.watch_round[ordered.back()].park.is_empty(),"when all four bays are occupied, only the next order goes into storage")
	check(cash.cents==expected-137980 and Motors.valid(cash,d.watch_round),"private serials and financed contracts remain distinct")
	c.close_panel()
	reached_end=true
