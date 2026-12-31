extends "res://dev/qa_five_day_continuous.gd"
## Live handset and porch. Skip story hours, not the actor's wallet or RPC handlers.
const Economy=preload("res://scripts/campaign/neighborhood_bank.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
var handset

func photo(label: String):
	await step(6)
	if DisplayServer.get_name()=="headless": return
	await process_frame; await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	image.save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("money-"+label+".png"))

func press_named(label: String):
	var parent=c.aircraft.screen.hud if label.begins_with("Drone") else c.panel_body
	var b=parent.find_child(label,true,false)
	if not check(b is Button and not b.disabled and b.is_visible_in_tree(),"live button "+label): return
	b.pressed.emit()
	await step(18)

func route():
	if not OS.has_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP"): OS.set_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP","D1-05")
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	handset=c.handbook.phone
	var d=c.model.data
	var f=d.five_day
	var cash=c.social.account(1)
	check(cash.cents==380000 and d.watch_round.keys()==["board"] and c.rides.vehicles.has("board"),"savings and physical starter fleet")
	f.branches.network_repaired=true
	f.order={"number":f.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	f.history=["D1-01","D1-02","D1-03","D1-04"]
	Rules.enter(c.model,"D1-05")
	var power=c.phone_power.ensure(1)
	power.settings.airplane=false; power.settings.cellular=true; power.cellular_seconds=600.
	c.phone_power.publish(); c.sync_state()
	handset.open("home",false)
	await step(6)
	if not await ready_phone(): return
	handset.open("home",false)
	await photo("home")
	handset.open("stocks",false)
	await photo("market")
	await press_named("StockQuickBuy")
	check(cash.cents<380000 and cash.cents>=330000 and cash.has("stocks"),"one tap budget")
	handset.exchange.section="进阶"; handset.open("stocks",false)
	await photo("ticket")
	if not is_instance_valid(handset.exchange.limit): return
	handset.exchange.limit.text="1.25"
	await press_named("StockSubmit")
	check(cash.orders.size()==1,"matching engine retains non-marketable limit")
	handset.open("wallet",false)
	await press_named("Borrow")
	await photo("loans")
	await press_named("Loan_home")
	var old=cash.cents
	check(old>2000000,"loan settled")
	var start=p.global_position
	c.close_panel()
	var outside=c.ORIGIN+c.rides.Round.Power.OLD_BOARD+Vector3.RIGHT*1.8
	p.global_position=outside; p.target_pos=outside; p.last_safe=outside
	await step(6)
	p.global_position=start; p.last_safe=start; p.target_pos=start
	await step(12)
	check(cash.cents==old-5000,"one ¥50 charge on real reentry")
	handset.open("shop",false); handset.apps.store_section="商城"
	c.rides.open_desk=true; handset.open("shop",false)
	await photo("fleet")
	for i in 2:
		await press_named("RideOrder_motorcycle")
	print("FLEET ",d.watch_round," cash ",cash.cents," expected ",old-5000-1379800)
	check(d.watch_round.has("motorcycle_2") and c.rides.vehicles.has("motorcycle") and cash.cents==old-5000-1379800,"same-model repeat buys")
	c.rides.open_desk=false
	var open_bays=true
	for serial in range(1,13):
		var pad=c.aircraft.Dock.touchdown({"id":serial,"site":"garage"})
		if not c.aircraft.pilot.corridor(c.aircraft,pad+Vector3.UP*20.,pad): open_bays=false
	check(open_bays,"extra motorcycle parking remains clear of all garage charge pads")
	handset.open("drone",false)
	await step(6)
	await press_named("DroneStore")
	var spare=c.panel_body.find_child("Product_drone_cell",true,false)
	var add_cell=c.panel_body.find_child("Add_drone_cell",true,false)
	if not check(is_instance_valid(spare) and is_instance_valid(add_cell) and add_cell.accessibility_name=="加入：无人机备用电池 · ¥199" and not add_cell.disabled,"dedicated 199-yuan battery in the shop"): return
	await photo("spare")
	var shelf=spare.get_parent()
	while shelf and not shelf is ScrollContainer: shelf=shelf.get_parent()
	var visible=shelf.get_global_rect().grow(2.)
	check(visible.encloses(spare.get_parent().get_global_rect()),"flight shortcut reveals the complete cell and price")
	await press_named("Add_drone_cell")
	c.request("five_delivery","add:sandwich","phone_shop")
	c.request("five_delivery","add:drone","phone_shop")
	var active_cart=f.delivery.cart.duplicate(); old=cash.cents
	d.team_cart={"bread":1}; d.cart_revision=1
	c.request("phone_buy","battery"); c.request("cart_remove","bread")
	c.request("cart_checkout",str(d.cart_revision))
	check(d.team_cart=={"bread":1} and d.cart_revision==1 and d.get("phone_orders",[]).is_empty() and f.delivery.cart==active_cart and cash.cents==old,"old team cart actions cannot charge an unreachable order or alter either cart")
	d.erase("team_cart"); d.erase("cart_revision")
	handset.open("shop",false)
	await photo("checkout")
	old=cash.cents
	await press_named("ExpressCheckout")
	if not check(cash.cents==old and f.delivery.orders.is_empty(),"express review reserves no funds"): return
	await press_named("ConfirmOrder")
	var box=c.five_day.delivery
	await step(12)
	if not check(cash.cents==old-(2699+199+13+88)*100 and not box.rush_box.visible and c.targets[box.RUSH].collision_layer==0,"one 88-yuan fee and no premature carton"): return
	var parcel=f.delivery.orders[0]
	check(parcel.status=="airborne" and c.model.valid(JSON.parse_string(JSON.stringify(d))),"persist in-flight order")
	c.close_panel()
	var porch=c.targets[box.RUSH].global_position
	print("FLIGHT ORIGIN ",box.station_parcel.position," MAT ",box.rush_box.position," player ",p.global_position-c.ORIGIN)
	var watch=porch+Vector3(0,-.15,4.8)
	p.global_position=watch; p.target_pos=watch; p.last_safe=watch
	p.yaw=0.; p.face_yaw(0.); p.pitch=0.
	while d.total_time-parcel.flight_at<8.: await step(3)
	if not check(box.flights.fleet.has(1),"station courier arrives"): return
	var craft=box.flights.fleet[1]
	check(craft.position.distance_to(box.rush_box.position)<16 and craft.motor.playing and craft.parcel.visible,"courier overhead within 10 seconds with sound and payload")
	p.pitch=-.1
	while d.total_time-parcel.flight_at<10.31: await step(1)
	await photo("approach")
	check(craft.position.y<box.rush_box.position.y+2 and not box.rush_box.visible,"visible descent before release")
	while d.total_time-parcel.flight_at<12.15: await step(2)
	check(box.rush_box.visible and not craft.parcel.visible and c.targets[box.RUSH].collision_layer==4,"one carton becomes reachable at touchdown")
	c.close_panel()
	c.request("five_delivery","rush:1",box.RUSH)
	check(not box.first_express(f.delivery).is_empty(),"remote pickup denied")
	var at=c.targets[box.RUSH].global_position+Vector3(0,-.13,.85)
	p.global_position=at; p.last_safe=at; p.target_pos=at
	p.yaw=PI; p.pitch=0.; p.face_yaw(PI)
	c.request("five_delivery","rush:1",box.RUSH)
	check(parcel.status=="express","standing with one's back to the carton cannot sign for it")
	p.yaw=0.; p.pitch=-1.01; p.face_yaw(0.)
	await step(6)
	await step(20)
	await photo("porch")
	print("PORCH aim=",c.aim()," reach=",box.reachable(1,box.RUSH)," at=",p.global_position," box=",c.targets[box.RUSH].global_position)
	check(c.aim()==box.RUSH,"porch carton in reach and under crosshair")
	p.revive_target=7
	c.request("five_delivery","rush:1",box.RUSH)
	p.revive_target=0
	check(parcel.status=="express","a rescuer's hands cannot simultaneously take the parcel")
	game.pointer.engaged=true
	key(KEY_E,true,true)
	await step(40)
	check(box.rush_box.visible and f.delivery.orders[0].status!="claimed","no inventory grant partway through signing")
	await step(110)
	key(KEY_E,false,true)
	await step(8)
	check(not box.rush_box.visible and f.delivery.orders[0].status=="claimed","physical receipt into inventory")
	var saved=c.State.new()
	if check(saved.load_game(c.model.save_path) and not saved.loaded_backup,"read receipt from disk before launch"):
		var store=saved.data.physical_items
		check(store.bags[c.member_tokens[1]].get("drone_cell",0)==1 and c.aircraft.Power.selected(store,c.member_tokens[1]).get("charge")==100.,"the receipt snapshot includes the signed battery and serial")
	await fly_cargo(watch+Vector3(0,0,2.5))
	if not failures.is_empty(): return
	handset.apps.store_section="玩家升级"
	handset.open("shop",false)
	await photo("training")
	c.request("upgrade","speed:0")
	check(d.get("upgrades",{}).get("speed")==1,"upgrade takes effect")
	handset.apps.contact="team"
	handset.open("messages",false)
	var b=c.panel.find_child("GivePacket",true,false)
	if check(b!=null,"team composer has red packets"): b.pressed.emit()
	await photo("gift")
	check(c.model.valid(JSON.parse_string(JSON.stringify(d))),"live economy round-trips")
	c.close_panel()

func fly_cargo(outside: Vector3):
	var d=c.model.data
	var token=c.member_tokens[1]
	var link=c.aircraft
	var bag=d.physical_items.bags[token]
	if not check(bag.get("drone",0)==1 and bag.get("drone_cell",0)==1 and bag.get("sandwich",0)>0,"signed drone, battery and cargo in buyer's physical bag"): return
	check(link.Power.selected(d.physical_items,token).charge==100. and link.pads.size()==1,"delivery includes a new pad and a full independent battery")
	p.global_position=outside; p.target_pos=outside; p.last_safe=outside
	p.yaw=0.; p.yaw=PI; p.face_yaw(PI); p.pitch=0.
	await step(12)
	c.campaign_inventory.use("drone")
	await photo("radio")
	await press_named("DroneLaunch")
	if not check(link.fleet(d).has(token) and bag.drone==0,"launch spends one stowed airframe"): return
	var row=link.fleet(d)[token]
	var start=link.point(row)
	var before=bag.sandwich
	c.request("drone","load","sandwich")
	c.request("drone","load","sandwich")
	await step(6)
	check(row.load=="sandwich" and bag.sandwich==before-1,"cargo leaves the bag once")
	check(c.model.valid(JSON.parse_string(JSON.stringify(d))),"airborne cargo persists")
	await photo("pilot")
	check(link.screen.camera.is_current() and root.get_camera_3d()==link.screen.camera,"live monitor camera")
	c.close_panel()
	await step(6)
	for i in 18:
		link.steer(1,c.session_clock_epoch,Vector3.UP,Vector2.ZERO,true)
		await step(2)
	print("AIRLIFT ",start," -> ",link.point(row)," speed ",link.velocities.get(token))
	check(link.point(row).y>start.y+7. and link.velocities[token].length()>22.,"boosted flight at 23 m/s")
	for i in 12:
		link.steer(1,c.session_clock_epoch,Vector3.FORWARD,Vector2(0,-.36),true)
		await step(2)
	await step(62)
	var hover=link.point(row)
	await step(20)
	check(link.point(row).distance_to(hover)<.03 and hover.z>start.z+7.,"cargo flown across courtyard; lost input hovers")
	var floor_count=d.physical_items.get("ground",{}).size()
	c.request("drone","unload")
	check(row.load=="sandwich","no drop from high altitude")
	handset.open("drone",false); await step(10)
	await photo("altitude")
	c.close_panel()
	for i in 120:
		if link.point(row).y<start.y+2: break
		link.steer(1,c.session_clock_epoch,Vector3.DOWN,Vector2.ZERO,false)
		await step(2)
	await step(50)
	print("LAND ",link.point(row)," origin ",start)
	c.request("drone","unload"); c.request("drone","unload")
	check(row.load=="" and d.physical_items.get("ground",{}).size()==floor_count+1,"one delivery to the real ground ledger")
	c.request("drone","pack"); c.request("drone","pack")
	check(link.fleet(d).is_empty() and bag.drone==1 and bag.sandwich==before-1,"recall returns one empty drone")
	await step(8)
