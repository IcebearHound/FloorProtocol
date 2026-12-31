extends SceneTree
const State=preload("res://scripts/campaign/campaign_state.gd")
const Till=preload("res://scripts/campaign/neighborhood_till.gd")
const Rules=Till.Rules
var total=0
var failed=0

func expect(ok: bool,label: String):
	total+=1
	if not ok: failed+=1; print("FAIL ",label)

func _initialize():
	var state=State.new(); state.begin(98761)
	var data=state.data
	var f=data.five_day
	expect(Rules.available(data,"shop") and "flashlight" not in Rules.goods(data,"shop"),"D1 no early flashlight")
	expect(not Rules.refusal(data,"shop","flashlight",3000,true).is_empty(),"stale sale cannot bypass test")
	expect(not Rules.refusal(data,"shop","bread",54599,true).is_empty(),"no rounding cents into the spare money")
	expect(Rules.refusal(data,"shop","bread",54600,true).is_empty(),"spare before repairs")
	expect(not Rules.refusal(data,"gas_service","food",50000,true).is_empty(),"station catalogue")
	f.event="D1-04"
	for broken in [true,false]:
		f.branches.broken_window=broken
		var exact=3900+100*Rules.FiveDay.first_order_total(data)
		expect(not Rules.refusal(data,"diner_service","food",exact+2199,true).is_empty(),"protect first order, broken window "+str(broken))
		expect(Rules.refusal(data,"diner_service","food",exact+2200,true).is_empty(),"allow surplus")
	f.event="D1-05"; f.done={"map":true}
	expect(not Rules.available(data,"shop"),"mission takes precedence")
	f.done.flashlight=true; data.supplies.flashlight=1
	expect(not Rules.available(data,"shop"),"shopper at window interrupts trade")
	data.day=3; f.event="D3-02"; f.done={}
	for key in Rules.SHOPS:
		expect(Rules.available(data,key),"free trade "+key)
		for item in Rules.goods(data,key):
			var price=int(Rules.Catalog.DEFINITIONS[item].price)*100
			expect(not Rules.refusal(data,key,item,price-1,true).is_empty(),"short one cent: "+item)
			expect(Rules.refusal(data,key,item,price,true).is_empty(),"exact: "+item)
			var original=int(data.supplies.get(item,0))
			data.supplies[item]=12
			expect(not Rules.refusal(data,key,item,price,true).is_empty(),"full "+item)
			data.supplies[item]=original
	data.five_day.erase("delivery")
	data.physical_items={"ground":{"1":{"region":"home","item":"water"},"2":{"region":"home","item":"powerbank"}}}
	for item in ["water","powerbank"]:
		data.supplies[item]=11
		expect(not Rules.refusal(data,"shop",item,100000,true).is_empty(),"dropped "+item+" counts even before the first online order")
		data.supplies[item]=0
	data.erase("physical_items")
	data.five_day.delivery={"cart":{"water":1},"orders":[{"status":"ordered","goods":{"water":2}}]}
	data.supplies.water=9
	expect(not Rules.refusal(data,"shop","water",500,true).is_empty(),"paid delivery and cart reserve their places")
	data.five_day.delivery.orders[0].status="claimed"
	expect(Rules.refusal(data,"shop","water",500,true).is_empty(),"claimed goods not counted twice")
	data.day=4; f.event="D4-02"; f.done={"route":true}
	for target in ["diner_service","shop"]:
		expect(not Rules.available(data,target),"route supplies have priority at "+target)
	data.day=5; f.event="D5-03"
	for key in Rules.SHOPS:
		var first=Rules.stocked(key)[0]
		expect(not Rules.available(data,key) and not Rules.refusal(data,key,first,100000,true).is_empty(),"no siege sale: "+key)
	data.erase("five_day")
	expect(Rules.available(data,"shop"),"pre-campaign shop schedule retained")
	print("COUNTER ",total," checks; ",failed," failures")
	quit(0 if not failed else 1)
