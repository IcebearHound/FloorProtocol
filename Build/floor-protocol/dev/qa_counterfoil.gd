extends SceneTree
## Price and settlement fixtures. qa_emergency_order covers the real calls,
## stamp, payment and handoff; these cases vary wallet ownership and cents.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=State.FiveDay
var failures=0
var checks=0
var completed=0
func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("COUNTERFOIL "+title)

func _initialize():
	check(State.Accounts.money(-1)=="¥ -0.01" and State.Accounts.money(-109)=="¥ -1.09" and State.Accounts.money(10)=="¥ 0.10","signed cents on receipts")
	for glass in [true,false]:
		for cents in [0,50,250,33799,33800,51799,51800,60000]:
			exercise(glass,cents)
	check(completed==16,"all cases reached settlement")
	print("COUNTERFOIL ",checks," checks; ",failures," failures")
	quit(1 if failures else 0)

func exercise(glass: bool,cents: int):
	var model=State.new()
	model.begin_five_day(70484)
	var data=model.data
	var f=data.five_day
	Rules.enter(model,"D1-04")
	f.branches.broken_window=glass
	f["world"]={}
	var person={"id":2,"online":[1,2],"station":"phone_shop"}
	var owner=model.Accounts.ensure(data,"a".repeat(64))
	var visitor=model.Accounts.ensure(data,"b".repeat(64))
	visitor.cents=cents
	var full=518 if glass else 338
	var available=int(cents/100)
	model.begin_wallet("b".repeat(64))
	check(not Rules.act(model,"D1-04","checkout",person).ok,"receipt does not bypass calls")
	person.station="phone"
	for step in ["incoming","callback"]:
		check(Rules.act(model,"D1-04",step,person).ok,"callback prerequisites")
	person.station="phone_shop"
	var quote=Rules.night_quote(data,"checkout",int(data.funds))
	check(quote.total==full and quote.cover==maxi(0,full-available),"vendor prices")
	person.counterfoil="HY-D1-0000:24:0"
	check(not Rules.act(model,"D1-04","checkout",person).ok and not f.has("order"),"foreign receipt")
	person.erase("counterfoil")
	if quote.cover:
		check(not Rules.act(model,"D1-04","checkout",person).ok and not f.done.has("checkout"),"no automatic endorsement")
		person.counterfoil=quote.claim
		data.funds+=1
		check(not Rules.act(model,"D1-04","checkout",person).ok and data.funds==available+1,"stale endorsement never raises actual debit")
		data.funds-=1
	else: check(quote.claim.is_empty(),"no subsidy offered at full price")
	check(Rules.act(model,"D1-04","checkout",person).ok and f.event=="D1-05" and f.order.glass==glass,"complete correct order")
	check(not Rules.act(model,"D1-04","checkout",person).ok,"order only once")
	model.end_wallet()
	check(visitor.cents==cents-mini(available,full)*100 and owner.cents==State.Accounts.INITIAL_CENTS,"buyer only, fen retained")
	check(visitor.ledger.size()==(1 if available else 0) and (not available or "驿站" in visitor.ledger[0].title),"no cash grant, ledger labelled")
	person.station="phone_map"
	check(Rules.act(model,"D1-05","map",person).ok,"map still required")
	model.begin_wallet("b".repeat(64))
	person.station="shop"
	check(Rules.act(model,"D1-05","flashlight",person).ok,"shop accepts the actual order")
	check(not Rules.act(model,"D1-05","flashlight",person).ok and data.supplies.flashlight==1,"no duplicate handoff")
	model.end_wallet()
	check(visitor.cents==cents-mini(available,full+39)*100 and owner.cents==State.Accounts.INITIAL_CENTS,"charged once; no overdraft")
	check(model.valid(data),"result can be saved")
	completed+=1
