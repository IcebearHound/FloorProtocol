extends "res://dev/qa_five_day_continuous.gd"
## A real payment leaves a receipt; neither looking at it nor opening
## Battery consumes it. Only the held charger can start a transfer.
const Extras=preload("res://scripts/campaign/five_day_delivery.gd")
func close_app():
	if c.panel.visible:
		key(KEY_TAB); key(KEY_TAB,false); await step(9)

func open_energy() -> bool:
	if not await phone_app("设置"): return false
	await step(5)
	if not c.panel_body.find_child("EnergyGauge",true,false):
		if not await opening_click(c.panel_body.find_child("Settings_电池",true,false),"battery"): return false
	await step(8)
	return check(is_instance_valid(gauge()) and gauge().amount==c.phone_power.shown_percent(),"battery page reads the live player instead of a constant")

func gauge():
	return c.panel_body.find_child("EnergyGauge",true,false)

func buy() -> bool:
	if not await open_energy(): return false
	await capture_endpoint("energy")
	print("POWER_PREVIEW ",gauge().accessibility_name," stage=",c.public.stage," event=",c.public.five_day.event)
	if not check(not gauge().take.visible and gauge().at_home and gauge().bank=="未携带","no phantom action for an unowned bank"): return false
	if c.public.five_day.event=="D1-05":
		if not check(not c.phone_power.chargers_powered(c.public) and gauge().destination=="停电","no mains estimate during the evening outage"): return false
		await close_app()
		return await night_market()
	if not check(c.phone_power.mains(c.public) and gauge().pad=="床头 / 餐桌","reachable mains reported before a morning errand"): return false
	var mode=c.panel_body.find_child("PhoneToggle_low_power",true,false)
	if not await opening_click(mode,"low power"): return false
	if not check(gauge().saving and c.phone_power.preference("low_power"),"live gauge enters power saving"): return false
	if not await opening_click(c.panel_body.find_child("PhoneToggle_low_power",true,false),"normal power"): return false
	await close_app()
	if not await phone_app("商店"): return false
	await step(6)
	var price=c.social.money()
	print("POWER_MARKET event=",c.public.five_day.event," online=",c.phone_power.online()," cash=",price," wallet=",c.social.formatted())
	if not check(c.phone_power.online() and price>=101,"real receipt fixture has both signal and the full fare"): return false
	await capture_endpoint("shop")
	var caption="加入："+Extras.Catalog.title("powerbank")+" · ¥99"
	if not await opening_click(shop_button(caption),"buy a dual charger",shop_button.bind(caption)): return false
	if not check(int(c.public.five_day.delivery.cart.get("powerbank",0))==1,"exactly one item enters the shared basket"): return false
	var basket=c.panel_body.find_child("DeliveryBasket",true,false)
	if not check(is_instance_valid(basket) and int(basket.goods.get("powerbank",0))==1 and basket.shipping==2,"basket illustrates the actual goods and postage"): return false
	await capture_endpoint("cart")
	var offer="次日自提结算 ¥101"
	if not await opening_click(shop_button(offer),"review the order",shop_button.bind(offer)): return false
	if not check(c.social.money()==price and c.public.five_day.delivery.orders.is_empty(),"reviewing the displayed fare moves no funds"): return false
	var checkout="支付额外订单 ¥101"
	if not await opening_click(shop_button(checkout),"pay actual shipping",shop_button.bind(checkout)): return false
	if not check(c.public.five_day.delivery.orders.size()==1 and c.social.money()==price-101 and p.inventory.amount("powerbank",p)==0,"personal wallet charged once, no premature possession"): return false
	var parcel=c.public.five_day.delivery.orders.back()
	var receipt=c.panel_body.find_child("Waybill"+str(parcel.id),true,false)
	if not check(is_instance_valid(receipt) and receipt.paid==101 and receipt.number==parcel.number,"paid waybill shows the matching ledger number and balance"): return false
	await capture_endpoint("paid")
	await close_app()
	await save_checkpoint("ordered")
	return true

func night_market() -> bool:
	if not await phone_app("商店"): return false
	await step(8)
	var meter=c.panel_body.find_child("CellularTime",true,false)
	var initial=c.social.cents()
	if not check(is_instance_valid(meter) and meter.remaining==0 and initial>=10200,"the evening ledger needs a data pack before browsing"): return false
	await capture_endpoint("no-service")
	var buy_pack=c.panel_body.find_child("BuyDataPack_2",true,false)
	if not await opening_click(buy_pack,"two minutes of service"): return false
	await step(40)
	meter=c.panel_body.find_child("CellularTime",true,false)
	if not check(is_instance_valid(meter) and meter.active and meter.remaining>115 and meter.remaining<=120 and c.social.cents()==initial-100,"live SIM countdown begins at the advertised price"): return false
	await capture_endpoint("data")
	# Buy whole shares to leave enough for the charger and postage, but
	# not the mandatory lamp as well. Keep the actual first-night ledger.
	var mark=c.social.Bank.Market.quote(c.public,"612")
	var shares=(c.social.cents()-10100)/mark
	if shares>0: c.social.request("trade","市价买|612|%d|0"%shares)
	var remaining=c.social.cents()
	if not check(remaining>=10100 and remaining<14000,"charger would spend lamp reserve"): return false
	await step(10)
	if not await opening_click(shop_button("商城"),"online store",shop_button.bind("商城")): return false
	var caption="加入："+Extras.Catalog.title("powerbank")+" · ¥99"
	if not await opening_click(shop_button(caption),"quote a charger",shop_button.bind(caption)): return false
	var lock=shop_button("首晚手电筒需留 ¥39")
	if not check(is_instance_valid(lock) and lock.disabled and c.social.cents()==remaining and c.public.five_day.delivery.orders.is_empty(),"no spend button for a basket that would strand the story"): return false
	c.panel_body.get_parent().ensure_control_visible(lock)
	await step(6)
	await capture_endpoint("reserved-funds")
	var remove="移除："+Extras.Catalog.title("powerbank")
	if not await opening_click(shop_button(remove),"remove last item",shop_button.bind(remove)): return false
	if not check(c.public.five_day.delivery.cart.is_empty(),"the whole quote disappears without a charge"): return false
	await close_app()
	return true

func shop_button(text: String):
	for btn in c.panel_body.find_children("*","Button",true,false):
		if btn.text==text or btn.accessibility_name==text: return btn
	return null

func collect() -> bool:
	if not await preparation_meal() or not await drink_water(45): return false
	var key_name=Extras.PICKUP
	var row=c.model.data.five_day.delivery.orders[0]
	if not check(row.status=="station","the next morning brings the paid order"): return false
	if not await walk_target("paid order at original station",key_name,point(key_name)): return false
	await aim(c.five_day.delivery.station_label)
	for frame in 600:
		if row.get("station_examined",false) or c.failure: break
		await step()
	if not check(row.get("station_examined",false),"physical label is readable at the original counter"): return false
	await aim(c.targets[key_name])
	if not check(c.aim()==key_name,"the collection ray hits the paid parcel"): return false
	await capture_endpoint("collect")
	key(KEY_E); key(KEY_E,false); await step(8)
	if not check(row.status=="claimed" and p.inventory.amount("powerbank",p)==1,"E signs one order into the collector's bag"): return false
	await exit_dialogue()
	if not await acknowledge_items(): return false
	p.yaw+=PI*.7; p.pitch=0.; await step(7)
	await save_checkpoint("held")
	return true

func charge():
	if not await open_energy(): return
	if not check(gauge().take.visible and gauge().bank=="可充 2 次","unopened charger offers two uses"): return
	await capture_endpoint("bank")
	if not await opening_click(gauge().take,"take bank from Battery"): return
	var power=c.phone_power
	if not check(not c.panel.visible and p.inventory.equipped=="powerbank" and power.state().source=="" and power.state().bank_uses==0,"only equips; still no discharge"): return
	var start=power.level()
	await step(34)
	await capture_endpoint("plug")
	var unit=p.arm_motion.item_models.powerbank.get_node("Aluminium")
	var skin=unit.get_active_material(0)
	if not check(skin is ShaderMaterial and is_equal_approx(skin.get_shader_parameter("bars"),2.),"the physical charge windows agree with a sealed unit"): return
	var dial=c.icon_hints.meter
	if not check(is_instance_valid(dial) and dial.visible and dial.available and dial.supply==2 and dial.verbs==[["E","连接手机"]],"the hand prompt only advertises a possible connection"): return
	if not check(p.arm_motion.hand.visible() and p.arm_motion.item_models.powerbank.visible and p.arm_motion.grip_error<.002,"the visible hand has its socket on the held powerbank"): return
	for i in 2:
		key(KEY_E); key(KEY_E,false); await step(6)
	if not check(power.state().source=="bank" and power.state().bank_uses==1 and power.level()>start,"real held input starts one charge, repeated E spends nothing"): return
	await step(24)
	await capture_endpoint("current")
	if not check(is_equal_approx(unit.get_active_material(0).get_shader_parameter("bars"),1.) and is_equal_approx(skin.get_shader_parameter("bars"),2.),"only the connected cell dims; fresh units retain both windows"): return
	var tether=p.arm_motion.item_models.powerbank.get_node_or_null("Tether")
	if not check(is_instance_valid(tether) and tether.is_visible_in_tree() and p.arm_motion.hand.visible() and not power.world.props.has(p.peer_id),"one tethered phone on the held prop, never a second camera-following phone"): return
	if not check(not dial.available and dial.verbs.is_empty() and c.campaign_inventory.quick_cue("powerbank").label.is_empty(),"no redundant E on the dial or footer"): return
	var again=InputEventKey.new(); again.physical_keycode=KEY_E; again.pressed=true
	if not check(not power.input(again),"the charger yields E to world interactions as soon as a transfer begins"): return
	if not await open_energy(): return
	if not check(not gauge().take.visible and gauge().bank=="可充 1 次" and gauge().source=="bank","timer replaces the action while current flows"): return
	if not check(gauge().destination=="底座待机" and gauge().pad.begins_with("住宅"),"an idle home base cannot invite input from the freight office"): return
	await capture_endpoint("charging")
	await step(140)
	print("PHONE_ENERGY from=",start," level=",power.level()," quote=",gauge().status," remaining=",gauge().bank)
	check(power.level()>start+3. and power.state().bank_uses==1,"the live device replenishes at its advertised rate")
	await close_app()
	for i in 980:
		if power.state().source!="bank": break
		await step(1)
	await step(9)
	await capture_endpoint("full")
	if not check(is_equal_approx(unit.get_active_material(0).get_shader_parameter("bars"),1.),"unplugging keeps one window, not two"): return
	print("PHONE_ENERGY completed=",power.level()," active=",tether.visible," hands=",p.held_item.current," uses=",power.remaining_uses(p))
	check(power.shown_percent()==100 and not tether.visible and not power.ready_bank(p) and power.remaining_uses(p)==1,"full phone releases the tether without consuming the second use")
	if p.held_item.current=="phone": check(p.arm_motion.hand.visible() and p.arm_motion.grip_error<.002,"the handset rests in the palm after stowing the charger")

func route():
	if c.public.five_day.event in ["D1-05","D2-01","D2-02"] and c.public.five_day.delivery.orders.is_empty():
		if not await buy(): return
		if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_STOP")==c.public.five_day.event: return
	if c.public.five_day.event!="D3-02":
		await super.route()
		if not failures.is_empty() or c.public.five_day.event!="D3-02": return
		await save_checkpoint("pickup")
	if not check(c.public.five_day.delivery.orders.size()==1 and int(c.public.five_day.delivery.orders[0].goods.get("powerbank",0))==1,"the buyer's actual order reaches day three"): return
	if p.inventory.amount("powerbank",p)==0:
		if not await collect(): return
	await charge()
