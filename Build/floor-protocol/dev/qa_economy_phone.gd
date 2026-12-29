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
	var b=c.panel_body.find_child(label,true,false)
	if not check(b is Button and not b.disabled and b.is_visible_in_tree(),"live button "+label): return
	b.pressed.emit()
	await step(18)

func route():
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
	var outside=c.rides.vehicles.board.frame.origin+Vector3.RIGHT*1.8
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
	c.request("five_delivery","add:sandwich","phone_shop")
	handset.open("shop",false)
	await photo("checkout")
	old=cash.cents
	await press_named("ExpressCheckout")
	var box=c.five_day.delivery
	await step(12)
	check(cash.cents==old-6300 and box.rush_box.visible and c.targets[box.RUSH].collision_layer==4,"delivery appears at actual door immediately")
	c.close_panel()
	c.request("five_delivery","rush:1",box.RUSH)
	check(not box.first_express(f.delivery).is_empty(),"remote pickup denied")
	var at=c.targets[box.RUSH].global_position+Vector3(0,-.13,.85)
	p.global_position=at; p.last_safe=at; p.target_pos=at
	p.yaw=0.; p.pitch=-1.01; p.face_yaw(0.)
	await step(6)
	await step(20)
	await photo("porch")
	print("PORCH aim=",c.aim()," reach=",box.reachable(1,box.RUSH)," at=",p.global_position," box=",c.targets[box.RUSH].global_position)
	check(c.aim()==box.RUSH,"porch carton in reach and under crosshair")
	game.pointer.engaged=true
	key(KEY_E); key(KEY_E,false)
	await step(8)
	check(not box.rush_box.visible and f.delivery.orders[0].status=="claimed","physical receipt into inventory")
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
