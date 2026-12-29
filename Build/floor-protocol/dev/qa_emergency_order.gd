extends "res://dev/qa_handset.gd"
## Normal D1-04 resume, recorded calls and real wallet purchases. Spend
## whole yuan on shares and carrier service, without editing balances.
func opening_click(control: Control,label: String,refresh: Callable=Callable()) -> bool:
	if control.name!="StoryFirstOrderCheckout":
		return await super.opening_click(control,label,refresh)
	var seal=func():return c.panel_body.find_child("CommunityCounterfoil",true,false)
	if not check(not is_instance_valid(seal.call()) and not control.disabled,"no seal for a solvent buyer"): return false
	var reference=c.public.five_day.world.community_call.incident
	var available=c.social.cents()
	var purchases=[]
	if available>3000:
		var mark=c.social.Bank.Market.quote(c.public,"612")
		c.social.request("trade","市价买|612|%d|0"%((available-250)/mark))
		available=c.social.cents()
	for i in 18:
		if available<250: break
		var package="5" if available>=350 else "2"
		c.social.request("pack",package)
		available-=c.social.PACKS[package].price
		purchases.append("wallet:"+str(c.social.own.ledger.front().id))
		await step(2)
	await step(22)
	if not check(c.social.cents()==available and available>=150 and available<250,"real carrier payments consume the order budget"): return false
	if not check(is_instance_valid(seal.call()) and refresh.call().disabled and seal.call().quote.ref==reference,"the incoming incident is the only counterfoil"): return false
	var feed=c.services.notifications
	var receipts=feed.entries.filter(func(e):return e.key in purchases)
	if not check(receipts.size()==purchases.size() and receipts.front().key==purchases.back(),"every carrier charge retained, newest first"): return false
	var previews=feed.pending.filter(func(row):return row[2]=="wallet").map(func(row):return row[1])
	if feed.toast_page=="wallet": previews.append(feed.toast_preview.text)
	if not check(previews.size()<=1 and previews.all(func(body):return body.ends_with(c.social.formatted())),"no outdated balance over the live counterfoil"): return false
	var scroll=refresh.call().get_parent()
	while scroll and not scroll is ScrollContainer: scroll=scroll.get_parent()
	if not check(scroll and scroll.get_v_scroll_bar().max_value<=scroll.get_v_scroll_bar().page+1.,"entire counterfoil and checkout fit on one screen"): return false
	await capture_endpoint("claim")
	if not await super.opening_click(seal.call(),"stamp verified callback",seal): return false
	if not check(seal.call().sealed and not refresh.call().disabled and c.social.cents()==available and not c.public.five_day.has("order"),"stamp alone spends nothing"): return false
	await capture_endpoint("stamped")
	var old=seal.call().quote.claim
	c.social.request("pack","2")
	available-=100
	await step(24)
	if not check(not seal.call().sealed and refresh.call().disabled and seal.call().quote.claim!=old,"payment change releases old stamp"): return false
	c.request("five_phone","D1-04/checkout/"+old,"phone_shop")
	await step(6)
	if not check(not c.public.five_day.has("order") and c.social.cents()==available,"host refuses a stale quote"): return false
	if not await super.opening_click(seal.call(),"stamp new payment",seal): return false
	if not await super.opening_click(refresh.call(),label,refresh): return false
	return check(c.social.cents()==available%100,"no cash returned, no fractional charge")

func route():
	await super.route()
	if not failures.is_empty() or c.public.five_day.event!="D1-05": return
	if not await phone("map"): return
	var remaining=c.social.cents()
	if not await physical("flashlight"): return
	if not check(c.public.supplies.flashlight==1 and c.social.cents()==remaining and remaining<100,"shop redeems one torch after blackout"): return
	await exit_dialogue()
	if not await walk("shop counter for manual flashlight trial",point("shop")): return
	if not p.flashlight:
		dispatched_key(KEY_F); dispatched_key(KEY_F,false); await step(3)
	if not await wait_actor("shop_customer","trading"):return
	check(p.effective_flashlight() and c.public.five_day.done.has("flashlight"),"the lamp still drives the shop visitor")
	await capture_endpoint("issued")
