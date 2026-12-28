extends "res://dev/qa_bedside_relay.gd"
## Check the untouched starting bags, then leave one bottle for the guest
## to finish through the real connected players' UI.
const Stock=preload("res://scripts/campaign/physical_items.gd")

func expected_event(): return "D1-01"

func owner_route():
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"real client joined"): return
	await game.campaign_loading.begin(false)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"both players in a new game",180.): return
	await play_scene()

func play_scene():
	if not await wait_for(func():return game.players.size()==2,"two residents",15.): return
	p=game.local_player
	var other=game.players.keys().filter(func(id): return id!=1)[0]
	var inv=c.campaign_inventory
	var phone=c.handbook.phone
	var receipt=c.survival.supply_gain
	var arrival=inv.contents()
	check(arrival.get("water",0)==(8 if host else 2) and arrival.get("food",0)==(7 if host else 2),"own starting rations visible before any transfers")
	if not await join_at("arrival"): return
	if host:
		var data=c.model.data
		var water=int(data.supplies.water)
		if not check(water>=2,"enough initial water to split"): return
		Stock.bag(data,c.member_tokens[1]).water=water-1
		Stock.bag(data,c.member_tokens[other]).water=1
		data.nutrition[str(other)].hydration=30.
		data.revision+=1
		c.sync_state()
	if not await wait_for(func():return Stock.owned(c.public,other).get("water",0)==1 and c.public.nutrition[str(other)].hydration<31,"initial allocation replicated",12.): return
	var owner_stock=Stock.owned(c.public,1).get("water",0)
	if not check(inv.contents().water==(owner_stock if host else 1),"only local stock in the bag"): return
	await take(KEY_B)
	if not check(c.panel.visible and c.handbook.page=="inventory","opened own bag"): return
	var slots=inv.bag_buttons.filter(func(b):return b.item=="water")
	if not check(slots.size()==1,"own water has one stack"): return
	if not await opening_click(slots[0],"water"): return
	if not check(phone.selected_item=="water" and phone.inventory_inspection.current=="water","bottle on the mat"): return
	if not host:
		await take(KEY_5)
		if not check(inv.quick[4]=="water" and phone.field_benefit.rows[0][3]==45,"guest can bind and preview a full drink"): return
	await shot("selected")
	if not await join_at("inspect"): return
	if not host:
		if not await opening_click(phone.inventory_use,"drink the selected ration"): return
		if not await wait_for(func():return receipt.visible and not c.panel.visible and not inv.contents().has("water"),"spent last water; receipt replaces guest bag",6.): return
		check(receipt.gain=="水分 +45" and inv.quick[4].is_empty(),"guest got only its real benefit; last bottle left its pocket")
		write("drank")
	else:
		if not await wait_for(func():return marked("drank"),"guest has finished the request",12.): return
		check(not receipt.visible and receipt.title.is_empty() and c.panel.visible and phone.inventory_view.is_visible_in_tree(),"remote drinking never dismisses the host bag or gives it a receipt")
		check(inv.contents().water==owner_stock and inv.quick[4].is_empty(),"host count and bindings untouched")
		check(int(c.model.data.supplies.water)==owner_stock and c.model.data.nutrition[str(other)].hydration>70. and c.model.data.nutrition["1"].hydration>90.,"spent one guest bottle and restored only that resident")
	await shot("result")
	await join_at("done")
