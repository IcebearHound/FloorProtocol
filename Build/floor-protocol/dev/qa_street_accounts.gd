extends SceneTree
const Spoken=preload("res://scripts/dialogue/qwen_voice.gd")
const Bank=preload("res://scripts/campaign/neighborhood_bank.gd")
const Cash=Bank.Cash
const Market=Bank.Market
const Round=Bank.Fleet
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Training=preload("res://scripts/campaign/progression.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Delivery=preload("res://scripts/campaign/five_day_delivery.gd")
var failures=[]
var checks=0

class Room:
	var game={"players":{1:{},2:{},3:{}}}
	var model
	var member_tokens={}
	func send_message(_id,_message): pass

class Party:
	var c=Room.new()
	func token(id): return c.member_tokens[id]
	func player_name(id): return "P"+str(id)

class Resident:
	var downed=false
	var captured=false

class LocalPeer:
	func get_unique_id(): return 1

class Phone:
	var blocked=false
	func custody_hint(_id): return "手机不在手边" if blocked else ""
	func online(_id): return true

class PaymentRoom extends Room:
	var enabled=true
	var active=true
	var paused=false
	var failure=false
	var boot_generation=1
	var public={"total_time":5,"seed":4193}
	var phone_power=Phone.new()
	func _init():
		game={"authority":true,"phase":"playing","players":{1:Resident.new(),2:Resident.new()},"multiplayer":LocalPeer.new(),"roster":{1:{"name":"同名"},2:{"name":"同名"}}}
		member_tokens={1:"1".repeat(64),2:"2".repeat(64)}
		model=State.new(); model.begin(4193)

class Desk extends "res://scripts/campaign/phone_social.gd":
	# Exercise the real QR, payment and approval handlers without a network or a save.
	func commit(): publish()
	func publish(): sync_payment_seats()

func expect(value: bool,name: String):
	checks+=1
	if not value: failures.append(name); push_error(name)

func switched_payment_party(changed: int,mode: String):
	var desk=Desk.new(); var room=PaymentRoom.new(); desk.c=room
	desk.publish()
	var old=desk.payment_pair(1,2); var group=desk.payment_pair(1,0)
	desk.views[2]={"kind":"pay","pose":"pay","nonce":"123abc123abc"}
	desk.stowed_items[2]="flashlight"
	var code=desk.payload(2)
	desk.request("collect",code+"|750"); desk.request("collect",code+"|750")
	expect(desk.requests.size()==1 and desk.requests.has(1),"one pending collection")
	var key=4 if mode=="moved" else changed
	if mode=="moved":
		room.member_tokens[key]=room.member_tokens[changed]; room.member_tokens.erase(changed)
		room.game.players.erase(changed)
	elif mode=="reused":
		room.member_tokens[key]="3".repeat(64)
	room.game.players[key]=Resident.new()
	var sender=key if changed==1 else 1
	var target=key if changed==2 else 2
	var label=mode+" peer "+str(changed)
	desk.perform(target,"approve","1",true)
	expect(desk.requests.is_empty() and desk.payment_pair(sender,target)!=old,"old collection expires on "+label)
	if changed==2:
		expect(desk.verify_code(code,"pay")==0 and not desk.stowed_items.has(2),"reused phone cannot inherit a QR or stowed gear: "+label)
	var transfer="%d|175|1234567890abcdef00000000|"%target
	desk.perform(sender,"transfer",transfer+old,true)
	desk.perform(sender,"packet",transfer+old,true)
	desk.perform(sender,"packet","0|175|1234567890abcdef00000000|"+group,true)
	var data=room.model.data
	expect(not data.has("gifts") and data.personal_wallets.values().all(func(a): return a.cents==Cash.INITIAL_CENTS and a.ledger.is_empty()),"neither account moves money from a stale form: "+label)
	var current=transfer+desk.payment_pair(sender,target)
	room.phone_power.blocked=true
	desk.perform(sender,"transfer",current,true)
	expect(desk.account(sender).cents==Cash.INITIAL_CENTS,"an up-to-date form still requires the phone")
	room.phone_power.blocked=false
	desk.account(target).serial=9223372036854775808.0
	desk.perform(sender,"transfer",current,true)
	expect(desk.account(sender).cents==Cash.INITIAL_CENTS and desk.account(target).ledger.is_empty(),"a failed deposit never debits the sender")
	desk.account(target).serial=0
	desk.perform(sender,"transfer",current,true); desk.perform(sender,"transfer",current,true)
	expect(desk.account(sender).cents==Cash.INITIAL_CENTS-175 and desk.account(target).cents==Cash.INITIAL_CENTS+175,"a new transfer settles exactly once: "+label)
	desk.free()

func inspection_receipts():
	var robot=preload("res://scripts/campaign/spiderbot_rules.gd")
	var model=State.new()
	model.begin(4193)
	var data=model.data
	var actor="9".repeat(64)
	var account=Cash.ensure(data,actor)
	var s=data.spiderbot
	s.owned=true; s.paired=true; s.packed=false; s.checked=["duct_relay"]
	const Shift=State.Civic.Archive.Shift
	Shift.reconcile({"game":{"authority":true},"model":model,"member_tokens":{1:"1".repeat(64),9:actor}},1)
	model._checkpoint()
	var stock=data.supplies.parts
	var mine=int(Shift.owned(data,9).get("parts",0))
	model.begin_wallet(actor)
	expect(not robot.settle_report(model,9,true).is_empty(),"incomplete inspection cannot pay")
	s.checked.append("landing_relay")
	expect(not robot.settle_report(model,9,false).is_empty(),"a distant report is not payable")
	model.end_wallet()
	account.cents=Cash.MAX_CENTS-15999
	model.begin_wallet(actor)
	expect(not robot.settle_report(model,9,true).is_empty() and not s.paid and data.supplies.parts==stock,"one cent over capacity leaves the report claimable")
	model.end_wallet()
	account.cents=Cash.INITIAL_CENTS
	model.begin_wallet(actor)
	account.serial=Cash.MAX_SERIAL
	expect(not robot.settle_report(model,9,true).is_empty() and not s.paid and account.ledger.is_empty(),"no serial available cannot consume the report")
	account.serial=0
	expect(robot.settle_report(model,9,true).is_empty() and not robot.settle_report(model,9,true).is_empty(),"only the first complete report pays")
	model.end_wallet()
	expect(account.cents==Cash.INITIAL_CENTS+16000 and account.ledger.size()==1 and account.ledger.front().delta==16000,"inspection pays the operator 160 yuan")
	expect(data.wallet_log.size()==1 and data.wallet_log.back().delta==160 and data.supplies.parts==stock+1,"the communal receipt uses yuan, not cents or the former tariff")
	expect(data.evidence.spiderbot_report.text.contains("¥160") and account.ledger.front().title==data.wallet_log.back().title,"the phone receipt agrees with the repair slip")

	expect(Shift.owned(data,9).get("parts",0)==mine+1,"the operator receives the part before the next inventory pass")
	model.mirror_payments()
	model.mirror_payments()
	if not model.restore_checkpoint(): expect(false,"paid report retry: "+model.error); return
	var retry=model.data
	expect(retry.spiderbot.paid and retry.spiderbot.checked.size()==2 and model.has_fact("spiderbot_report"),"the paid report and the two relays outlive a payment checkpoint")
	expect(Cash.ensure(retry,actor).cents==Cash.INITIAL_CENTS+16000 and Shift.owned(retry,9).get("parts",0)==mine+1 and retry.supplies.parts==stock+1,"report credit and personal parts survive exactly once")
	expect(not robot.settle_report(model,9,true).is_empty(),"retry cannot reopen a paid inspection")

func earnings_and_training():
	inspection_receipts()
	var model=State.new()
	model.begin_five_day(4193)
	var d=model.data
	var actor="1".repeat(64)
	var other=Cash.ensure(d,"2".repeat(64))
	var a=Cash.ensure(d,actor)
	Rules.enter(model,"D1-02")
	d.five_day.done={"sms":true,"parcel":true}
	for i in 100: Cash.record_yuan(d,1,"old "+str(i),true)
	var who={"id":1,"station":"phone"}
	model.begin_wallet(actor)
	expect(Rules.act(model,"D1-02","private_call",who).ok,"original number verifies caller")
	expect(not Rules.act(model,"D1-02","private_call",who).ok,"no repeat bounty")
	model.end_wallet()
	expect(a.cents==398000 and a.ledger.front().delta==18000 and other.cents==380000,"bounty to investigator")
	expect(d.wallet_log.size()==100 and d.wallet_log.front().id==2 and d.wallet_log.back().delta==180,"a full log can still accept a bounty")
	expect(a.ledger.front().title==d.wallet_log.back().title and model.valid(d),"the latest bounty survives save validation")
	for tier in 3:
		var offer="speed:"+str(tier)
		for attempt in 2:
			model.begin_wallet(actor)
			Training.buy(model,offer)
			model.end_wallet()
	expect(a.cents==250000 and a.ledger.size()==4 and is_equal_approx(Training.speed(d),1.15),"one charge per tier, team speed raised")
	d.five_day.order={"status":"paid"}
	var mark=Market.quote(d,"612")
	Market.trade(d,actor,("市价买|612|%d|0"%((a.cents-10100)/mark)).split("|"))
	var balance=a.cents
	model.begin_wallet(actor)
	Delivery.add(model,"powerbank")
	expect(Delivery.total({"powerbank":1})==101 and balance>=10100 and balance<14000,"affordable charger but no room for a lamp")
	Delivery.checkout(model,"1")
	model.end_wallet()
	expect(Delivery.state(d).orders.is_empty() and a.cents==balance,"night lamp reserve wins at host")

func mutual_aid():
	guest_receipt(false)
	guest_receipt(true)
	var model=State.new()
	model.begin(4193)
	var d=model.data
	d.erase("five_day") # Original neighbourhood and community job boards.
	d.home_tasks.parcel_done=true
	for key in State.Jobs.ORDER:
		var job=State.Jobs.JOBS[key]
		var before=d.funds
		var count=d.supplies.get(job.item,0)
		var offer=State.Jobs.visit(model,key)
		expect(Spoken.spoken_text(offer)==job.brief and "合计 ¥%d"%job.reward in offer,"neighbour keeps the recorded offer and subsidy: "+key)
		var first=State.Jobs.label(d,key)
		if key=="feeding":
			for i in 2:
				d.neighbor_jobs[key].completed=[i]
				expect(("清水" if i==0 else "犬粮") in State.Jobs.label(d,key),"only the empty bowl remains")
		if key=="laundry":
			d.neighbor_jobs[key].completed=[0,1]
			d.neighbor_jobs[key].ready_at=d.total_time+1
			expect("1 秒" in State.Jobs.label(d,key),"wash countdown")
			d.neighbor_jobs[key].ready_at=d.total_time
			expect("取回" in State.Jobs.label(d,key),"wash ready")
		d.neighbor_jobs[key].completed=range(job.steps)
		expect(first!=State.Jobs.label(d,key) and State.Jobs.NOTES[key][0] in State.Jobs.label(d,key),"named handoff: "+key)
		State.Jobs.visit(model,key)
		State.Jobs.visit(model,key)
		expect(job.reward>=60 and d.funds==before+job.reward and d.supplies[job.item]==count+1,"one neighbour payout: "+key)
	for key in State.Civic.JOBS:
		var job=State.Civic.JOBS[key]
		var before=d.funds
		var count=d.supplies.get(job.item,0)
		var actor={"id":1,"job_room_valid":true}
		var offer=State.Civic.act(model,"civic_visit",key,actor)
		expect(Spoken.spoken_text(offer)==Spoken.spoken_text(job.brief) and "合计 ¥%d"%job.reward in offer,"community voice and reward: "+key)
		var first=State.Civic.label(d,key)
		var next=State.Civic.act(model,"civic_work",State.Civic.target(key,0),actor)
		expect(first!=State.Civic.label(d,key) and State.Civic.label(d,key) in next and "完成" not in next,"first stop points to the actual second action: "+key)
		if job.mode=="carry":
			State.Household.act(model,"home_drop","",actor)
			expect(State.Civic.destination(d,key)=="errand_cargo" and "按 E 接手" in State.Civic.label(d,key),"grounded cargo takes priority: "+key)
			State.Household.act(model,"home_pickup","",actor)
		var finish=State.Civic.act(model,"civic_work",State.Civic.target(key,1),actor)
		expect(job.speaker in finish and State.Civic.destination(d,key)==job.giver,"name the giver after both stops: "+key)
		State.Civic.act(model,"civic_visit",key,{})
		State.Civic.act(model,"civic_visit",key,{})
		expect(job.reward>=60 and d.funds==before+job.reward and d.supplies[job.item]==count+1,"one community payout: "+key)
	Round.starter(d,3)
	expect(Round.payout(d,"board")==240 and Round.payout(d,"motorcycle")==480 and Round.CLEAN_BONUS==80,"patrol rates")
	d.watch_round.board.advance=1
	expect(Round.payout(d,"board")==239,"legacy advance is not paid twice")

func guest_receipt(legacy: bool):
	const Shift=State.Civic.Archive.Shift
	var model=State.new()
	model.begin(4193)
	var d=model.data
	if legacy:
		d.erase("five_day")
		d.home_tasks.parcel_done=true
	var host="a".repeat(64); var guest="b".repeat(64)
	var room={"game":{"authority":true},"model":model,"member_tokens":{1:host,7:guest}}
	Shift.reconcile(room,1)
	var jobs=State.Jobs if legacy else State.Civic
	var key="sorting" if legacy else "park"
	var spec=jobs.JOBS[key]
	var visit="job_visit" if legacy else "civic_visit"
	var worker={"id":1,"token":host,"station":spec.giver,"job_room_valid":true}
	var collector={"id":7,"token":guest,"station":spec.giver}
	var before=Cash.ensure(d,guest).cents
	var team=int(d.supplies.get(spec.item,0))
	var mine=int(Shift.owned(d,7).get(spec.item,0))
	var theirs=int(Shift.owned(d,1).get(spec.item,0))
	model.begin_wallet(host)
	model.act(visit,key,worker)
	for step in int(spec.get("steps",2)):
		var work=worker.duplicate()
		work.station=jobs.target(key,step)
		model.act("job_work" if legacy else "civic_work",work.station,work)
	model.end_wallet()
	if not legacy: model._checkpoint()
	var account=Cash.ensure(d,guest)
	var fact=("job_" if legacy else "civic_")+key
	account.cents=Cash.MAX_CENTS-spec.reward*100+1
	model.begin_wallet(guest)
	var refused=model.act(visit,key,collector)
	model.end_wallet()
	expect("钱包" in refused and not jobs.state(d,key).paid and not model.has_fact(fact),"one cent short of room keeps the receipt open: "+key)
	expect(account.ledger.is_empty() and d.supplies[spec.item]==team and Shift.owned(d,7).get(spec.item,0)==mine,"no partial reward or personal item on refusal: "+key)
	account.cents=before
	model.begin_wallet(guest)
	model.act(visit,key,collector)
	var first=model.public_view() # First save, before any end-of-action reconciliation.
	expect(first.supplies[spec.item]==team+1 and Shift.owned(first,7).get(spec.item,0)==mine+1 and Cash.ensure(d,guest).cents==before+100*spec.reward,"both rewards reach the guest before sync: "+key)
	model.end_wallet()
	model.data=model.normalize_json(JSON.parse_string(JSON.stringify(d)))
	room.member_tokens={1:host,17:guest}
	Shift.reconcile(room,1)
	model.begin_wallet(host)
	model.act(visit,key,worker)
	model.end_wallet()
	var restored=model.data
	expect(Shift.owned(restored,1).get(spec.item,0)==theirs and Shift.owned(restored,17).get(spec.item,0)==mine+1 and restored.supplies[spec.item]==team+1,"reconnect never redirects the guest item: "+key)
	expect(Cash.ensure(restored,guest).cents==before+100*spec.reward and Cash.ensure(restored,host).cents==Cash.INITIAL_CENTS,"no second claim by the worker: "+key)

	if legacy: return
	expect(not model.public_view().has("field_payees") and model.valid(restored),"only the save remembers the receipt owner")
	model.mirror_payments()
	model.mirror_payments()
	if not model.restore_checkpoint(): expect(false,"paid commission retry: "+model.error); return
	Shift.reconcile(room,1)
	model.begin_wallet(host)
	model.act(visit,key,worker)
	model.end_wallet()
	var retry=model.data
	expect(jobs.state(retry,key).paid and model.has_fact(fact),"mirroring another purchase keeps the completed commission")
	expect(Cash.ensure(retry,guest).cents==before+100*spec.reward and Cash.ensure(retry,host).cents==Cash.INITIAL_CENTS,"the worker cannot collect again after retry")
	expect(Shift.owned(retry,17).get(spec.item,0)==mine+1 and Shift.owned(retry,1).get(spec.item,0)==theirs and retry.supplies[spec.item]==team+1,"mirroring twice keeps a single guest item across a seat change")

func _initialize():
	for changed in [1,2]:
		for mode in ["moved","reused","rejoined"]: switched_payment_party(changed,mode)
	earnings_and_training()
	mutual_aid()
	for count in range(1,9):
		var initial={}
		Round.starter(initial,count)
		var keys=initial.watch_round.keys()
		expect(keys==(["board"] if count<3 else ["board","motorcycle"] if count<5 else ["motorcycle","motorcycle_2"]),"fleet "+str(count))
		Round.starter(initial,1)
		expect(initial.watch_round.keys()==keys and Round.valid(initial),"no respawn or rebalancing on resume")
	var model=State.new()
	model.begin_five_day(4193)
	var d=model.data
	Round.starter(d,3)
	var hosts=Party.new()
	hosts.c.model=model
	var a="a".repeat(64); var b="b".repeat(64); var z="c".repeat(64)
	hosts.c.member_tokens={1:a,2:b,3:z}
	var sender=Cash.ensure(d,a); var one=Cash.ensure(d,b); var two=Cash.ensure(d,z)
	expect(sender.cents==380000,"savings")
	for test in ["0.009","3.-1","-1","0.+9","1.1.2","e10"]:
		expect(Bank.amount(test)==0,"reject "+test)
	expect(Bank.amount("12.30")==1230,"exact fen")
	var left=sender.cents
	Bank.send(hosts,1,1,400)
	expect(sender.cents==left,"no self-gifts")
	Bank.send(hosts,1,2,1230)
	expect(sender.cents==left-1230 and d.gifts[0].shares.keys()==[b],"private gift debited to escrow")
	expect(not model.public_view().has("gifts"),"no private recipients in public projection")
	Bank.unpack(d,z,"1")
	Bank.unpack(d,b,"1")
	Bank.unpack(d,b,"1")
	expect(one.cents==381230 and two.cents==380000,"recipient only and no repeat claim")
	var hidden=two.duplicate(true)
	Bank.view(hosts,3,hidden)
	expect(hidden.packets.is_empty(),"nonrecipient never sees private gift")
	Bank.send(hosts,1,0,520)
	var gift=d.gifts[1]
	var share=gift.shares[b]
	expect(share>0 and gift.shares[z]>0 and gift.shares[z]+share==520,"positive exact split")
	Bank.unpack(d,b,"2")
	d.total_time=301
	Bank.expire(d); Bank.expire(d)
	expect(sender.cents==left-1230-share and one.cents==381230+share,"expiry returns only unclaimed shares once")
	Bank.send(hosts,1,2,125)
	d.total_time=0
	Bank.loan(d,a,"borrow","board"); Bank.loan(d,b,"borrow","board")
	expect(one.loans.is_empty() and sender.loans.board==50000,"shared asset cannot be pledged twice")
	Bank.loan(d,a,"borrow","credit")
	Bank.loan(d,a,"borrow","home")
	var before=sender.cents
	Bank.charge_entry(d,a)
	expect(sender.cents==before-5000,"one charge across liens")
	for asset in ["board","home"]: Bank.loan(d,a,"repay",asset)
	before=sender.cents
	Bank.charge_entry(d,a)
	expect(sender.cents==before,"unsecured loan never charges at door")
	Bank.loan(d,a,"repay","credit")
	Bank.loan(d,b,"borrow","board"); one.cents=50
	Bank.charge_entry(d,b)
	expect(one.cents==0 and one.loans.board==54950,"unpaid entry balance is owed")
	before=sender.cents
	var mark=Market.quote(d,"612")
	Market.trade(d,a,"市价买|612|10|0".split("|"))
	expect(sender.cents==before-mark*10 and Market.shares(sender,"612")==10,"market fill")
	Market.trade(d,a,"市价卖|612|11|0".split("|"))
	expect(Market.shares(sender,"612")==10,"cannot short")
	Market.trade(d,a,"限价买|612|1|1".split("|"))
	Market.trade(d,a,"突破买|612|1|99999".split("|"))
	expect(sender.orders.size()==2,"two pending orders")
	Market.trade(d,a,"撤单|1".split("|"))
	expect(sender.orders.size()==1,"cancel only one")
	Market.trade(d,a,"清仓|612|0|0".split("|"))
	expect(sender.cents==before and sender.stocks.is_empty() and sender.realized==0,"round trip exact")
	Market.trade(d,a,"一键买|612|0|0".split("|"))
	var qty=Market.shares(sender,"612")
	var side="止损卖" if Market.price(d.seed,"612",1)<mark else "限价卖"
	var trigger=Market.price(d.seed,"612",1)
	Market.trade(d,a,("%s|612|%d|%d"%[side,qty,trigger]).split("|"))
	d.total_time=5
	Market.match_orders(d,a); Market.match_orders(d,a)
	expect(sender.cents==before+(trigger-mark)*qty and sender.stocks.is_empty(),"automatic cross closes exactly once")
	d.five_day.order={"status":"paid"}
	d.day=2; d.five_day.event="D2-02"
	model._checkpoint()
	model.begin_wallet(a)
	Delivery.add(model,"sandwich")
	Delivery.checkout(model,"1",true)
	Delivery.checkout(model,"1",true)
	model.end_wallet()
	var ledger=Delivery.state(d)
	expect(ledger.orders.size()==1 and ledger.orders[0].paid==101 and ledger.orders[0].delivery_day==2,"rush replaces station shipping once")
	expect(Delivery.valid(ledger) and Delivery.first_express(ledger).is_empty(),"no carton before landing")
	var t=ledger.orders[0].flight_at
	Delivery.claim(model,ledger.orders[0])
	expect(ledger.orders[0].status=="airborne","early claim refused")
	expect(not Delivery.Route.advance(ledger.orders,t+11.99),"no early settlement")
	expect(Delivery.Route.advance(ledger.orders,t+12.) and not Delivery.Route.advance(ledger.orders,t+15.),"one touchdown")
	var mat=Vector3(4,1,-8)
	var dock=Vector3(66,2,72)
	var high=Delivery.Route.route(dock,mat,7.8)
	expect(high.distance_to(mat)<16. and high.y>13. and Delivery.Route.route(dock,mat,8.5).y<high.y,"overhead by 7.8 seconds then descending")
	expect(model.valid(JSON.parse_string(JSON.stringify(d))),"market, gifts and debt round trip")
	model.restore_checkpoint()
	expect(Delivery.state(model.data).orders[0].status=="airborne" and model.data.personal_wallets[a].cents==sender.cents,"restore keeps shipment and payment")
	var legacy=ledger.duplicate(true)
	var row=legacy.orders[0]
	row.erase("flight_at"); row.tariff=2; row.paid=63; row.status="express"
	expect(Delivery.valid(legacy),"honour a previous 50-yuan express charge")
	row.erase("tariff"); row.erase("express"); row.goods={"spiderbot":1}; row.paid=14; row.delivery_day=3; row.status="station"
	expect(Delivery.valid(legacy) and Delivery.unit_price(row,"spiderbot")==12,"honor original device tariffs")
	print("STREET_ACCOUNTS ",checks," checks, failures ",failures)
	quit(0 if failures.is_empty() else 1)
