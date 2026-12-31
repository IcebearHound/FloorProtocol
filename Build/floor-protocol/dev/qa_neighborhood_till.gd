extends "res://dev/qa_hallway_hud.gd"
## Four actual district counters: aim, use the published hotkeys, click
## product meshes and confirm against the personal wallet and save.
const Till=preload("res://scripts/campaign/neighborhood_till.gd")
const Rules=Till.Rules

func drill():
	var account=c.social.account(p.peer_id)
	var before=int(account.cents)
	c.perform(p.peer_id,"buy","water","shop")
	check(int(account.cents)==before,"no transaction across town")
	var token=c.member_tokens[p.peer_id]
	Till.Money.credit(c.model.data,token,6217,"柜台实测")
	c.public=c.model.public_view(); c.social.publish()
	var points={}
	for station in Rules.SHOPS:
		if not check(c.targets.has(station),"has counter "+station):continue
		var target=c.targets[station]
		var at=target.get_parent().to_global(target.get_meta("approach"))
		print("TILL ",station," at ",target.global_position-c.ORIGIN," from ",at-c.ORIGIN," visible ",target.is_visible_in_tree()," layer ",target.collision_layer)
		points[station]=at
		p.velocity=Vector3.ZERO
		await aim_at(at,station)
		await floor_test.shot(station+"-aim")
		if not check(c.aim()==station and Rules.SHOPS[station][1] in c.prompt.text,"aim for "+station):continue
		if station!="shop":
			await tap(MOUSE_BUTTON_LEFT)
			if check(c.actions.talking==station,"independent question at "+station):
				check(c.actions.options.any(func(o):return o.action in ["civic_info","civic_visit"]) and not c.actions.options.any(func(o):return o.action=="civic_buy"),"one dialogue, no list of prices")
				await tap(KEY_1); await create_timer(.38).timeout
				var entry=c.public.dialogue_log.back()
				check(entry.station==station and entry.speaker==Rules.Civic.Ticket.STAFF[station][0] and entry.text==Rules.Civic.Ticket.STAFF[station][3],"hear the local witness")
				check(not c.actions.options.any(func(o):return o.value=="counter"),"answered question leaves the conversation")
				await floor_test.shot(station+"-talk")
				await tap(KEY_ESCAPE)
			c.actions.finish()
		await tap(KEY_E)
		if not check(c.modal_key==Till.KEY and is_instance_valid(c.counter),"counter, not an empty conversation: "+station):
			c.close_panel()
			continue
		var till=c.counter
		await create_timer(.24).timeout
		check(till.items==Rules.goods(c.public,station) and till.shelf.pieces.size()==till.items.size(),"whole shelf")
		check(till.size==Till.TRAY and c.panel_body.size.x>=Till.TRAY.x and c.panel_body.get_parent().get_v_scroll_bar().max_value<=c.panel_body.get_parent().size.y+1,"no scroll "+str(till.size))
		await floor_test.shot(station)
		var item={"shop":"water","diner_service":"pizza","hospital_pharmacy":"bandage","gas_service":"battery"}[station]
		var goal=till.items.find(item)
		if station=="diner_service":
			await tap(KEY_S)
			check(till.items[till.selected]=="sandwich","five-column shelf moves down one row")
			await tap(KEY_A)
		else:await click(till.shelf.buttons[goal])
		await create_timer(.25).timeout
		if not check(till.selected==goal,"input picks "+item):
			c.close_panel(); continue
		var balance=int(account.cents)
		var fact=Rules.Civic.Ticket.NAME+station
		check(not c.public.evidence.has(fact),"no invented receipt before flipping")
		if station=="shop":await click(till.get_node("TurnReceipt"))
		else:await tap(KEY_R)
		await create_timer(.42).timeout
		check(till.reverse and till.stored and c.public.evidence.has(fact),"witness print filed without charge")
		await floor_test.shot(station+"-copy")
		await tap(KEY_E)
		await create_timer(.35).timeout
		check(not till.reverse and balance==int(account.cents),"pay key on the print only turns it over")
		var qty=int(c.campaign_inventory.contents().get(item,0))
		var cap=int(c.public.supplies.get(item,0))
		var price=Rules.Catalog.DEFINITIONS[item].price
		var marker=account.serial
		check(till.balance==balance and till.in_bag==qty and not till.pay.disabled,"personal cents and stack")
		if station=="shop":
			await click(till.pay); await tap(KEY_E)
		else:await tap(KEY_E)
		await create_timer(.32).timeout
		check(till.mark=="已收款" and till.waiting.is_empty(),"only an acknowledged trade prints")
		check(till.balance==balance-price*100 and int(account.cents)==till.balance and account.serial==marker+1,"exactly one debit including fractional change")
		check(int(c.public.supplies.get(item,0))==cap+1 and int(c.campaign_inventory.contents().get(item,0))==qty+1 and till.in_bag==qty+1,"one "+item+" in actual custody")
		await floor_test.shot(station+"-paid")
		if station=="shop":
			var loaded=c.State.new()
			loaded.save_path=c.model.save_path
			check(loaded.load_game() and int(loaded.data.physical_items.bags[token][item])==qty+1 and int(loaded.data.personal_wallets[token].cents)==till.balance,"leave right after paying, stack and wallet agree on disk")
		if station=="gas_service":
			c.model.data.day=5
			var live=int(account.cents)
			c.perform(1,"civic_buy","battery",station)
			c.perform(1,"buy","food","shop")
			check(live==int(account.cents) and c.model.data.supplies.battery==cap+1,"host rejects both late purchase paths")
			c.model.data.day=1
		await tap(KEY_ESCAPE)
		check(not game.ui_block and not c.panel.visible and c.counter==null,"return control without keeping a live shelf")
		await create_timer(.25).timeout
		if station=="diner_service":
			await tap(MOUSE_BUTTON_LEFT)
			if check(c.actions.talking==station and c.actions.options.size()==1,"return to witness"):
				check(c.actions.options[0].text==Rules.Civic.Ticket.STAFF[station][4],"new question about the other seat")
				await tap(KEY_1)
				await create_timer(.5).timeout
				check(c.public.dialogue_log.back().text==Rules.Civic.Ticket.STAFF[station][5],"answer matches found image")
				await floor_test.shot("opposite")
				await tap(KEY_ESCAPE)
			c.actions.finish()
	await tap(KEY_B)
	await create_timer(.25).timeout
	check(c.modal_key=="handbook" and c.handbook.page=="inventory","backpack works immediately after the counter")
	await floor_test.shot("packed")
	c.close_panel()
	c.handbook.phone.apps.record_target="fact:carbon:diner_service"
	c.handbook.phone.open("evidence",false)
	await create_timer(.36).timeout
	var media=c.panel_body.find_child("RecordMedia",true,false)
	check(media and media.still is AtlasTexture and media.item.fact=="carbon:diner_service","phone shows the same thermal print")
	check(not c.services.photos.has("carbon:diner_service"),"no spurious camera shot for a print")
	await floor_test.shot("filed")
	await tap(KEY_F); await create_timer(.3).timeout
	var desk=c.panel_body.find_child("RecordDesk",true,false)
	check(desk and desk.zoom=="fact:carbon:diner_service","enlarge the print, not the till")
	await floor_test.shot("enlarged")
	c.close_panel()
