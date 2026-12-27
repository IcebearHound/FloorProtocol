extends "res://dev/qa_meter_relay.gd"
## Transfer one of the actual six waters to the guest; only hydration and
## positions are staged. Throw by pressing T through the real guest socket.
const Arc=preload("res://scripts/campaign/bottle_cast.gd")

func play_scene():
	p=game.local_player; game.pointer.engaged=true; story=c.five_day.carbon
	await step(30)
	if not await join_at("ready"): return
	if not await positions(): return
	var w=c.five_day
	var guest=int(game.players.keys().filter(func(id):return int(id)!=1)[0])
	var catalog=c.campaign_inventory.Catalog
	var total=int(c.public.supplies.water)
	if not await join_at("counted"): return
	if host:
		var bags=c.model.data.physical_items.bags
		var from=bags[c.member_tokens[1]]; var to=bags[c.member_tokens[guest]]
		if not check(int(from.water)==total and int(to.get("water",0))==0,"all water accounted for"): return
		from.water-=1; to.water=1
		c.model.data.nutrition[str(guest)].hydration=42.
		w.commit()
	if not await wait_for(func():return catalog.amount(c.public,guest,"water")==1,"one bottle to the guest",15.): return
	if not await join_at("water"): return
	if not host: c.campaign_inventory.use("water")
	if not await wait_for(func():return catalog.amount(c.public,guest,"rattle")==1,"only the drinker keeps a rattle",15.): return
	check(catalog.amount(c.public,1,"rattle")==0 and int(c.public.supplies.water)==total-1,"same team water total; host inventory untouched")
	await step(140)
	if not host: c.campaign_inventory.equip("rattle")
	if not await wait_for(func():return game.players[guest].inventory.equipped=="rattle","actual equip on both peers",15.): return
	await step(50)
	if not host:
		p.yaw=1.5*PI; p.pitch=.22
		c.request("five_cast","100","invalid")
	await step(20)
	check(w.clinks.flying.is_empty() and catalog.amount(c.public,guest,"rattle")==1,"refuse forged landing")
	if not await join_at("ready-to-throw"): return
	if not host: await take(KEY_T)
	if not await wait_for(func():return w.clinks.flying.size()==1,"one cast delivered",8.): return
	var shot=w.clinks.flying[0]
	if not await wait_for(func():return shot.has("contact"),"contact on the floor",8.): return
	print("RATTLE_CONTACT ",side," ",shot.contact-c.ORIGIN)
	check(shot.contact.distance_to(c.ORIGIN+Vector3(-5.84,.476,-19.69))<.23,"same floorboard struck")
	check(catalog.amount(c.public,guest,"rattle")==0 and not c.public.has("bottle_cast"),"spend replicated; no replayable throw")
	if host: c.sync_state()
	else: c.request("five_cast")
	await step(135)
	check(w.clinks.flying.is_empty() and game.players[guest].inventory.equipped=="none","no replay or duplicate")
	await join_at("clear")
