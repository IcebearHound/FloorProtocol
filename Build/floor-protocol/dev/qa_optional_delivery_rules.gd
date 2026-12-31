extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Delivery=preload("res://scripts/campaign/five_day_delivery.gd")
var checks=0
var failures=[]
class LocalDelivery extends "res://scripts/campaign/five_day_delivery.gd":
	func reachable(_id: int,_key: String) -> bool: return true
	func can_collect(_id: int,_key: String) -> bool: return true
	func phone_allowed(_id: int) -> bool: return true
	func seeing_label(_id: int,key: String,_face: Label3D) -> bool: return key==PICKUP
class CounterPen extends "res://scripts/campaign/signature_work.gd":
	func in_place(c,id: int) -> bool:
		return c.member_tokens.get(id,"")==jobs[id].token and c.module.reachable(id,jobs[id].station)
class Host extends RefCounted:
	var active=false
	var model
	var game={"players":{1:RefCounted.new()},"authority":true}
	var panel={"visible":false}
	var public={}
	var notices=[]
	var member_tokens={}
	var signatures=CounterPen.new()
	var paused=false
	var failure=false
	var module
	func perform(id: int,action: String,value: String,station: String):
		if action=="five_delivery": module.request(id,value,station)
	func write(parcel,id: int,station: String):
		module=parcel
		for pulse in 23:
			if not signatures.jobs.has(id): break
			signatures.jobs[id].pending+=.1
			signatures.sample(self,id,"down",station)
		module=null
	func send_message(_id: int,text: String,_kind: String=""): notices.append(text)
class World extends RefCounted:
	var c
	var commits=0
	var opened=0
	func spawn_actor(key: String,_skin: int,_at: Vector3,phase: String):
		c.model.data.five_day.world.actors[key]={"phase":phase,"chasing":false,"target":0,"until":0}
	func set_door(_key: String,_open: bool,_id: int): opened+=1
	func commit(): commits+=1; c.public=c.model.public_view()
	func isolated() -> bool: return false
class Layout extends RefCounted:
	static func home_point(_c,_key: String) -> Vector3: return Vector3.ZERO
class Context extends Host:
	var Layout=load("res://dev/qa_optional_delivery_rules.gd").Layout
	var ORIGIN=Vector3.ZERO
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1; print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func model():
	var m=State.new(); m.begin_five_day(26141002); m.data.five_day["order"]={"status":"received"}; m.data.five_day.world={"actors":{}}
	m.data.five_day.event="D2-02"; m.data.day=2; m._checkpoint(); return m
func run():
	var m=model(); var s=Delivery.state(m.data); var old=m.data.funds
	Delivery.add(m,"battery"); Delivery.add(m,"camera")
	var rev=str(s.revision); Delivery.checkout(m,rev)
	check(s.orders.size()==1 and m.data.funds==old-179,"cart charges exact goods plus one shipping fee")
	Delivery.checkout(m,rev); check(s.orders.size()==1 and m.data.funds==old-179,"stale and repeated checkout cannot charge twice")
	check(s.orders[0].status=="ordered" and s.orders[0].delivery_day==3,"extra order is next-day station pickup, separate from fixed order")
	Delivery.arrive(m); check(s.orders[0].status=="ordered","no early ordinary arrival")
	m.data.day=3; Delivery.arrive(m); check(s.orders[0].status=="station","ordinary shipment arrives on next event day")
	var before=m.data.supplies.battery; Delivery.claim(m,s.orders[0]); Delivery.claim(m,s.orders[0])
	check(m.data.supplies.battery==before+1 and s.orders[0].status=="claimed","actual goods handed off once")
	m.restore_checkpoint(); check(m.data.five_day.delivery.orders[0].status=="claimed" and m.data.funds==old-179 and m.data.supplies.battery==before+1,"story retry conserves paid ledger, money and one delivery")
	check(m.data.wallet_log[-1].delta==-179,"story retry retains the payment receipt")
	m=model(); m.data.funds=6; m.data.day=1; m.data.supplies.flashlight=0
	Delivery.add(m,"water"); Delivery.checkout(m,str(Delivery.state(m.data).revision))
	check(m.data.funds==6 and Delivery.state(m.data).orders.is_empty(),"optional checkout reserves first-night torch money even with explicit zero torch")
	m=model(); m.data.supplies.battery=12; m._checkpoint(); m.data.supplies.battery=10
	Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision)); m.data.day=3; Delivery.arrive(m)
	Delivery.claim(m,Delivery.state(m.data).orders[0])
	check(m.data.supplies.battery==10 and Delivery.state(m.data).orders[0].status=="station","checkpoint capacity cannot turn 12 restored stock into 13 through retry")
	m=model(); m.data.funds=2982; m._checkpoint() # ¥2980 device + ¥2 freight.
	Delivery.add(m,"spiderbot"); Delivery.checkout(m,str(Delivery.state(m.data).revision)); m.data.day=3; Delivery.arrive(m)
	check(Delivery.state(m.data).orders.size()==1 and m.data.funds==0,"paid for one device and freight before the community grant")
	m.data.spiderbot.owned=true; m.data.spiderbot.paired=true; m.data.spiderbot.packed=false
	old=m.data.funds; Delivery.claim(m,Delivery.state(m.data).orders[0]); Delivery.claim(m,Delivery.state(m.data).orders[0])
	check(m.data.funds==old+2980 and m.data.spiderbot.paired and not m.data.spiderbot.packed,"community device acquired before old paid delivery receives one equipment credit without resetting device")
	check(m.valid(m.data),"equipment credit and private optional ledger validate")
	m=model(); Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision)); m.data.day=3; Delivery.arrive(m)
	var host=Context.new(); host.model=m; var world=World.new(); world.c=host
	var module=LocalDelivery.new(); module.w=world; module.c=host
	m.data.five_day.world.actors["aunt"]={"phase":"leaving","chasing":false}
	m.data.day=1; module.tick(.1)
	check(m.data.five_day.world.actors.aunt.phase=="leaving","same-day departure remains on its actual route")
	m.data.day=3
	check(module.safe_window(m.data),"completed D1 departure does not permanently block later-day delivery")
	module.tick(.1)
	check(m.data.five_day.world.actors.aunt.phase=="left","past-day departure retires without changing its position or main task")
	m.data.five_day.world.actors.aunt={"phase":"leaving","chasing":true}; module.tick(.1)
	check(m.data.five_day.world.actors.aunt.chasing and m.data.five_day.world.actors.aunt.phase=="leaving" and not module.safe_window(m.data),"historical cleanup never cancels or hides an active chase")
	m.data.five_day.world.actors.aunt={"phase":"left","chasing":false}
	m.data.five_day.world.actors["group_0"]={"phase":"leaving","chasing":false}
	module.dispatch(m,1); check(Delivery.state(m.data).orders[0].status=="queued" and Delivery.state(m.data).visit.is_empty(),"main visitors still leaving queue optional visitor without overlap")
	m.data.five_day.world.actors.group_0.phase="left"; module.tick(.1)
	check(not Delivery.state(m.data).visit.is_empty(),"queued appointment starts after actual main visitor leaves")
	s=Delivery.state(m.data); s.visit.mimic=false; s.visit.checked=true; s.visit.examined=true
	s.orders[0].status="door"; m.data.five_day.world.actors[Delivery.ACTOR].phase="waiting"
	check(not m.public_view().five_day.delivery.visit.has("mimic"),"public snapshot contains no hidden visitor identity")
	before=m.data.supplies.battery; module.request(1,"pickup:1",Delivery.PICKUP)
	check(m.data.supplies.battery==before,"station request cannot steal door shipment before its verification")
	var claim_id=Delivery.visit_id(s.orders[0],"door_claim")
	var reject_id=Delivery.visit_id(s.orders[0],"reject")
	module.request(1,claim_id,"visitor")
	check(m.data.supplies.battery==before and s.orders[0].status=="door","a conversation is not physical collection")
	host.member_tokens[1]="a".repeat(64)
	module.request(1,claim_id,Delivery.PACKAGE)
	check(m.data.supplies.battery==before and host.signatures.jobs.has(1),"the checked parcel remains outside until signed")
	host.write(module,1,Delivery.PACKAGE)
	check(m.data.dialogue_log.back().kind=="activity" and m.data.dialogue_log.back().speaker.contains(s.orders[0].number),"one order receipt, not an NPC line")
	module.request(1,claim_id,Delivery.PACKAGE); module.request(1,reject_id,"visitor"); module.request(1,"pickup:1",Delivery.PICKUP)
	check(m.data.supplies.battery==before+1 and s.orders[0].status=="claimed","request-level claim/reject/pickup replay cannot reopen terminal order")
	s.orders[0].status="reserved"; s.visit.mimic=true; m.data.five_day.world.actors[Delivery.ACTOR].phase="waiting"; m.data.five_day.world.actors[Delivery.ACTOR].chasing=true
	module.request(1,reject_id,"visitor"); check(m.data.five_day.world.actors[Delivery.ACTOR].chasing,"fake pursuit cannot be cancelled with a reject button")
	s.visit.event="D3-02"; module.request(1,Delivery.visit_id(s.orders[0],"admit"),"visitor"); check(world.opened==0,"stale visit panel cannot open a later story event door")
	s.orders[0].status="station"; s.visit={}; m.data.five_day.world.actors[Delivery.ACTOR].phase="left"; m.data.five_day.world.actors[Delivery.ACTOR].chasing=false
	old=m.data.funds; m.data.day=5; module.tick(.1); module.tick(.1)
	check(s.orders[0].status=="refunded" and m.data.funds==old+int(s.orders[0].paid),"Day5 stop returns the entire remaining payment exactly once")
	check(not Delivery.selling(m.data) and not Delivery.operating(m.data),"Day5 forbids buying, dispatch and collection")
	check(not module.safe_window(m.data),"Day5 cannot spawn an optional visitor")
	var saved=JSON.parse_string(JSON.stringify(m.data)); check(m.valid(saved),"optional ledger serializes into a valid real campaign schema")
	Delivery.state(m.data).orders[0].goods.battery=-1; check(not m.valid(m.data),"negative or malformed optional inventory cannot load")
	refund_to_absent_buyer()
	field_purchase_retry()
	counter_retry()
	recipient_retry()
	rebook()
	var directory=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if directory.is_empty(): directory="res://qa"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	FileAccess.open(directory.path_join("optional-delivery-20261002-rules.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"scope":"rule and request guards; explicit event, visitor identity, reach and inventory fixtures, not a campaign walk"},"\t"))
	print("OPTIONAL_DELIVERY_RULES ",checks," checks ",failures.size()," failures"); quit(0 if failures.is_empty() else 1)

func field_purchase_retry():
	var buyer="7".repeat(64); var payer="1".repeat(64)
	for torch in [true,false]:
		for keep in [false,true]:
			var m=model()
			State.FiveDay.enter(m,"D1-05" if torch else "D4-02")
			m.data.five_day.order={"status":"paid" if torch else "received","number":m.data.five_day.codes.order}
			if torch: m.data.five_day.done.map=true
			else: m.data.five_day.done.route=true
			var balance=5037 if torch else 537
			var spent=3900 if torch else 500
			var wallet=Delivery.Accounts.ensure(m.data,buyer); wallet.cents=balance
			Delivery.Accounts.ensure(m.data,payer)
			m._checkpoint()
			m.begin_wallet(buyer)
			if torch:
				check(State.FiveDay.act(m,"D1-05","flashlight",{"id":7,"station":"shop"}).ok,"pay for the first torch")
			else:
				check(not State.FiveDay.Run.checkout(m,"food",1,7).is_empty() and m.data.five_day.shopping_credit==13,"only five yuan of an eighteen yuan provision run are cash")
			m.end_wallet()
			if keep: m._checkpoint()
			m.begin_wallet(payer)
			Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision))
			Delivery.mirror_checkpoint(m)
			m.end_wallet()
			check(wallet.cents==balance-spent and Delivery.state(m.data).orders.size()==1,"repeated mirrors do not issue a live refund")
			for _attempt in 2:
				if not m.restore_checkpoint(): check(false,"field retry must load: "+m.error); return
				var saved=m.data.personal_wallets[buyer]
				var count=int(m.data.supplies.get("flashlight" if torch else "bread",0))
				check(saved.cents==balance-(spent if keep else 0) and saved.ledger.size()==(1 if keep else 2) and count==((1 if torch else 2) if keep else 0),"retry retains either the goods or exactly the paid amount, including fen")
				check(m.data.personal_wallets[payer].cents==Delivery.Accounts.INITIAL_CENTS-1000 and Delivery.state(m.data).orders.size()==1,"another buyer keeps the battery order and one shipping fee")
	var blocked=model()
	Delivery.Accounts.ensure(blocked.data,payer).serial=Delivery.Accounts.MAX_SERIAL
	blocked.begin_wallet(payer)
	Delivery.add(blocked,"battery")
	var basket=Delivery.state(blocked.data)
	Delivery.checkout(blocked,str(basket.revision)); blocked.end_wallet()
	check(basket.orders.is_empty() and basket.cart.get("battery")==1 and basket.serial==0,"a rejected debit cannot issue an undebited shipment")

func counter_retry():
	var buyer="7".repeat(64); var payer="1".repeat(64)
	for pet in [false,true]:
		var m=model()
		var wallet=Delivery.Accounts.ensure(m.data,buyer)
		var balance=wallet.cents
		var action="pet" if pet else "civic_buy"
		var value="buy:dog" if pet else "medicine"
		var who={"token":buyer,"id":7,"station":"pet_keeper" if pet else "hospital_pharmacy"}
		m._checkpoint()
		m.begin_wallet(buyer)
		wallet.serial=Delivery.Accounts.MAX_SERIAL
		m.act(action,value,who)
		check(m.data.get("companions",{}).is_empty() and m.data.supplies.get("medicine",0)==0 and m.data.funds==balance/100,"an unavailable debit cannot transfer an animal or a pharmacy item")
		wallet.serial=0
		m.act(action,value,who)
		m.end_wallet()
		check(wallet.cents==balance-(48000 if pet else 3600) and (not m.data.get("companions",{}).is_empty() if pet else m.data.supplies.get("medicine",0)==1),"one payment on a successful counter sale")
		m.begin_wallet(payer)
		Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision))
		m.end_wallet()
		if not m.restore_checkpoint(): check(false,"counter retry: "+m.error); return
		check(m.data.get("companions",{}).is_empty() and m.data.supplies.get("medicine",0)==0 and m.data.personal_wallets[buyer].cents==balance,"retry returns the counter fee together with the goods")
		check(m.data.personal_wallets[payer].cents==Delivery.Accounts.INITIAL_CENTS-1000 and Delivery.state(m.data).orders.size()==1,"the other resident keeps the paid order")

func recipient_retry():
	var payer="b".repeat(64); var signer="c".repeat(64)
	for late in [false,true]:
		var m=model(); var host=Context.new(); host.model=m
		host.game.authority=true; host.member_tokens[1]=payer
		if not late: host.member_tokens[7]=signer
		var wallet=Delivery.Accounts.ensure(m.data,payer); wallet.cents=800000
		Delivery.Physical.reconcile(host,1); m._checkpoint()
		host.member_tokens[7]=signer; host.game.players[7]={}
		Delivery.Physical.reconcile(host,7)
		var before=int(Delivery.Physical.owned(m.data,7).water)
		var host_stock=int(Delivery.Physical.owned(m.data,1).get("battery",0))
		m.begin_wallet(payer)
		for item in ["spiderbot","drone","battery"]: Delivery.add(m,item)
		Delivery.checkout(m,str(Delivery.state(m.data).revision)); m.end_wallet()
		var orders=Delivery.state(m.data).orders
		if orders.size()!=1: check(false,"paid mixed shipment"); return
		var row=orders[0]; var balance=int(wallet.cents)
		m.data.day=3; Delivery.arrive(m); row.station_examined=true
		m.data.supplies.water+=1; Delivery.Physical.reconcile(host,7)
		var world=World.new(); world.c=host
		var module=LocalDelivery.new(); module.w=world; module.c=host
		m.begin_wallet(signer)
		module.request(7,"pickup:1",Delivery.PICKUP)
		host.write(module,7,Delivery.PICKUP)
		module.request(7,"pickup:1",Delivery.PICKUP)
		m.end_wallet()
		check(row.status=="claimed" and Delivery.Physical.owned(m.data,7).get("battery")==1,"the actual signer receives the parcel exactly once")
		if not m.restore_checkpoint(): check(false,"paid airframe and signer must form a valid retry: "+m.error); return
		host.member_tokens.erase(7); host.member_tokens[13]=signer
		Delivery.Physical.reclaim_story_items(host)
		var kit=Delivery.Physical.owned(m.data,13)
		check(kit.get("battery")==1 and kit.get("spiderbot")==1 and kit.get("drone")==1 and Delivery.Physical.AirPower.packed(m.data.physical_items,signer).size()==1,"retry binds mixed shipment to the signer, not their old peer number")
		check(kit.water==before and Delivery.Physical.owned(m.data,1).get("battery",0)==host_stock,"starter stock once, no unrelated water copied across retry")
		check(m.data.personal_wallets[payer].cents==balance and m.data.personal_wallets[signer].cents==Delivery.Accounts.INITIAL_CENTS and Delivery.state(m.data).orders[0].status=="claimed","payer and recipient stay distinct through retry")

	var m=model(); var original=int(m.data.supplies.battery)
	Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision))
	m.data.day=3; Delivery.arrive(m)
	var row=Delivery.state(m.data).orders[0]
	m.data.supplies.battery=11
	m.data.physical_items={"bags":{},"members":{},"ground":{"1":{"item":"battery","region":"home","at":[0,0,0]}}}
	Delivery.claim(m,row)
	check(row.status=="station" and m.data.supplies.battery==11,"a battery on the floor still occupies the last slot at pickup")
	m.data.supplies.battery=original
	Delivery.claim(m,row)
	check(row.status=="claimed" and m.data.supplies.battery==original+1,"the same paid shipment becomes collectible once there is space")

func rebook():
	var m=model(); var host=Context.new(); host.model=m
	var world=World.new(); world.c=host
	var module=LocalDelivery.new(); module.w=world; module.c=host
	Delivery.add(m,"battery"); Delivery.checkout(m,str(Delivery.state(m.data).revision))
	m.data.day=3; Delivery.arrive(m)
	var s=Delivery.state(m.data); var row=s.orders[0]; var funds=m.data.funds
	host.member_tokens[1]="a".repeat(64)
	for i in 4: module.observe(.25)
	host.game.players[1]=RefCounted.new(); module.observe(.25)
	check(not row.get("station_examined",false),"a replacement body cannot inherit sight time between ticks, even for the same resident")
	for i in 3: module.observe(.25)
	host.game.players.erase(1); module.observe(.1)
	host.game.players[1]=RefCounted.new(); module.observe(.25)
	check(not row.get("station_examined",false),"a rejoin cannot finish an interrupted glimpse of the counter label")
	for i in 4: module.observe(.25)
	check(row.get("station_examined",false),"a continuous look after rejoining still examines the counter label")
	host.member_tokens.clear(); host.game.players[2]={}
	module.dispatch(m,1)
	var caller=m.data.five_day.world.actors[Delivery.ACTOR]
	caller.phase="waiting"; s.visit.mimic=false; row.status="door"
	var old=row.duplicate(true)
	module.request(1,Delivery.visit_id(old,"reject"),"visitor")
	module.dispatch(m,1)
	check(row.status=="queued" and caller.phase=="leaving","the household can rebook while the first courier is walking away")
	module.request(2,Delivery.visit_id(old,"reject"),Delivery.PACKAGE)
	check(row.status=="queued","a teammate's late rejection cannot erase a new reservation")
	m.data.five_day.delivery=JSON.parse_string(JSON.stringify(s)); s=Delivery.state(m.data); row=s.orders[0]
	caller.phase="left"; module.tick(.1)
	check(row.status=="reserved" and row.attempts==2 and m.data.funds==funds,"a saved rebooking dispatches once after departure without paying again")
	caller=m.data.five_day.world.actors[Delivery.ACTOR]
	caller.phase="backing"; row.status="door"; s.visit.examined=true; world.commit()
	check("按住 E" not in module.hint(Delivery.PACKAGE) and "回拨" in module.hint(Delivery.PACKAGE),"reading the waybill alone never promises E collection")
	module.request(2,Delivery.visit_id(old,"callback"),"phone")
	check(not s.visit.checked,"old phone action cannot verify the replacement visitor")
	module.request(1,Delivery.visit_id(row,"callback"),"phone")
	check(s.visit.checked and "退开" in module.hint(Delivery.PACKAGE),"station callback and actual retreat are independent")
	caller.phase="waiting"; world.commit()
	module.request(2,Delivery.visit_id(old,"door_claim"),Delivery.PACKAGE)
	module.request(2,Delivery.visit_id(old,"admit"),"visitor")
	module.request(2,Delivery.visit_id(old,"reject"),"visitor")
	check(row.status=="door" and world.opened==0 and "[ 按住 E ]" in module.hint(Delivery.PACKAGE),"old handoff actions cannot claim, admit or return today's package")
	m.data.five_day.event="D3-01"; module.tick(.1)
	module.request(2,Delivery.visit_id(row,"admit"),"visitor")
	check(not s.visit.is_empty() and row.status=="door" and caller.phase=="left" and world.opened==0,"retaining a real delivery does not bypass the hospital visitor's locked door")

func refund_to_absent_buyer():
	var buyer="b".repeat(64); var collector="c".repeat(64)
	for device in [true,false]:
		var m=model(); m.local_wallet_token=collector
		var account=Delivery.Accounts.ensure(m.data,buyer); account.cents=300000
		Delivery.Accounts.ensure(m.data,collector); m._checkpoint()
		m.begin_wallet(buyer)
		Delivery.add(m,"spiderbot" if device else "battery")
		Delivery.checkout(m,str(Delivery.state(m.data).revision)); m.end_wallet()
		var ledger=Delivery.state(m.data)
		if ledger.orders.is_empty(): check(false,"paid co-op order"); return
		var row=ledger.orders[0]
		check(row.payer_wallet==buyer and not Delivery.public_ledger(ledger).orders[0].has("payer_wallet"),"receipt is bound to a private buyer identity")
		var view=m.public_view()
		check(view.five_day.delivery==Delivery.public_ledger(ledger) and view.wallet_log.is_empty(),"project only the public receipt, never the wallet log")
		view.five_day.delivery.orders.clear()
		check(ledger.orders.size()==1 and row.payer_wallet==buyer,"projected orders are detached from the private receipt")
		m.data.day=3; Delivery.arrive(m)
		if device:
			m.data.spiderbot.owned=true
			m.begin_wallet(collector)
			Delivery.claim(m,row); Delivery.claim(m,row); m.end_wallet()
		else:
			var host=Context.new(); host.model=m; var world=World.new(); world.c=host
			var module=LocalDelivery.new(); module.w=world; module.c=host
			m.data.day=5; module.tick(.1); module.tick(.1)
		var expected=299800 if device else 300000
		for state in [m.data,m.data.checkpoint]:
			var balances=state.personal_wallets
			check(balances[buyer].cents==expected and balances[buyer].ledger.size()==2 and balances[collector].cents==Delivery.Accounts.INITIAL_CENTS,"refund stays with the buyer in play and on retry; only freight retained for a claimed shipment")
