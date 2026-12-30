extends RefCounted
## Day four: the field list describes shortages, not mandatory shop visits.
## A prediction is read-only. Only the host's ordinary counter transaction
## spends the active customer's whole yuan, never the shared legacy balance.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const NAMES={"bread":"面包","water":"水","parts":"维修件"}
const Catalog=preload("res://scripts/campaign/item_catalog.gd")

# H03-17 comes back on the parcel desk, not as a remote inventory grant.
# Fix the kitchen's offer at reservation. A late arrival can still shop;
# an early purchase, a smaller team or a repaired save never adds surplus.
static func bread_gap(data: Dictionary,people: int) -> int:
	return maxi(0,people*2-Reserve.total(data,"bread"))

static func waiting(f: Dictionary) -> bool:
	var order=f.get("local_order",{})
	return order.get("status","")=="reserved" and order.has("loaves_reserved") and not order.has("loaves_received")

static func at_desk(data: Dictionary,people: int) -> int:
	var f=data.get("five_day",{})
	if f.get("event","")!="D4-02" or f.get("failed",false) or not f.get("done",{}).has("route"): return 0
	if not f.get("world",{}).get("hospital_visit",{}).get("donated",false): return 0
	var order=f.get("local_order",{})
	if order.is_empty(): return bread_gap(data,people)
	if not waiting(f): return 0
	return mini(bread_gap(data,people),int(order.loaves_reserved))

static func pickup_text(data: Dictionary,people: int) -> String:
	var f=data.five_day
	var cameras=int(f.world.preparation.get("supplement",0))
	if cameras>0: return "补领摄像头 ×%d"%cameras
	var count=at_desk(data,people)
	var ticket=str(f.local_order.number).trim_prefix("LOCAL-")
	if count>0: return "领设备包和面包 ×%d　%s"%[count,ticket]
	return "领设备包　"+ticket

static func covers_food(data: Dictionary,people: int) -> bool:
	var waiting=at_desk(data,people)
	return waiting>0 and waiting==bread_gap(data,people)

static func reserve_case(data: Dictionary,people: int) -> int:
	var count=at_desk(data,people)
	var order={"status":"reserved","fulfillment":"community_stock","day":4}
	if count>0: order.loaves_reserved=count
	data.five_day.local_order=order
	return count

static func collect_case(data: Dictionary,people: int):
	var f=data.five_day
	var order=f.local_order
	var count=at_desk(data,people)
	order.status="received"
	# Even when nothing was missing, close this particular offer. A camera
	# supplement can reopen the same local_order after somebody joins.
	if order.has("loaves_reserved") and not order.has("loaves_received"):
		order.loaves_received=count
	if count<=0: return
	data.supplies.bread=int(data.supplies.get("bread",0))+count
	if bread_gap(data,people)==0: f.done.food=true

static func parts_missing(data: Dictionary) -> int:
	var f=data.five_day
	var prep=f.world.get("preparation",{})
	# The first six sets are included, even if pickup precedes the food run.
	if not (f.done.has("pickup") or prep.get("repair_granted",false) or prep.get("stock_received",false)): return 0
	return maxi(0,6-Reserve.total(data,"parts"))

static func refresh(data: Dictionary,people: int):
	var f=data.five_day
	if people<=0 or f.event!="D4-02" or not f.done.has("route") or f.failed: return
	for task in ["food","water"]:
		var key="bread" if task=="food" else "water"
		if Reserve.total(data,key)<people*2 or (task=="water" and parts_missing(data)>0):
			f.done.erase(task)
		else:
			f.done[task]=true

static func quote(data: Dictionary,task: String,people: int,wallet: int) -> Dictionary:
	var key="bread" if task=="food" else "water"
	var needs={}
	# The dispatch desk can collect both vendors' orders in one visit.
	# Hospital loaves still arrive only on the separate, free E handoff.
	if task=="desk":
		needs.bread=maxi(0,bread_gap(data,people)-at_desk(data,people))
		needs.water=maxi(0,people*2-Reserve.total(data,"water"))
	else: needs[key]=bread_gap(data,people) if task=="food" else maxi(0,people*2-Reserve.total(data,key))
	if task=="water": needs.parts=parts_missing(data)
	var total=0
	var lines=[]
	var goods={}
	for item in needs:
		var amount=int(needs[item])
		if amount<=0: continue
		lines.append(NAMES[item]+" ×%d"%amount)
		goods[item]=amount
		total+=amount*int(Catalog.DEFINITIONS[item].price)
	var paid=clampi(wallet,0,total)
	var price="¥%d"%paid if paid>0 else ""
	if total>paid: price+=(" + " if paid else "")+"赊 ¥%d"%(total-paid)
	return {"goods":goods,"items":"、".join(lines),"price":price,"paid":paid,"credit":total-paid,"total":total}

static func checkout(model,task: String,people: int,buyer: int=0) -> String:
	var data=model.data
	var f=data.five_day
	var ticket=quote(data,task,people,int(data.funds))
	if ticket.goods.is_empty(): return ""
	if not f.has("purchases"): f.purchases={}
	if ticket.goods.has("water") and not f.has("cells_issued"):
		f.cells_issued=f.purchases.has("water")
	for item in ticket.goods:
		var amount=ticket.goods[item]
		var cost=amount*int(Catalog.DEFINITIONS[item].price)
		var paid=mini(int(data.funds),cost)
		data.funds-=paid
		data.supplies[item]=int(data.supplies.get(item,0))+amount
		f.purchases[item]={"quantity":amount,"paid":paid,"credit":cost-paid}
	f.shopping_credit=int(f.get("shopping_credit",0))+ticket.credit
	var receipt="water" if task=="desk" and ticket.goods.has("water") else "food" if task=="desk" else task
	f.counter_sale={"serial":int(f.get("counter_sale",{}).get("serial",0))+1,"task":receipt,"buyer":buyer,"text":ticket.items+"　"+ticket.price}
	if task=="desk":
		f.counter_sale["dispatch"]=true
		refresh(data,people)
	if ticket.paid>0:
		if not data.has("wallet_log"): data.wallet_log=[]
		var title=("驿站代取 · " if task=="desk" else "饭店 · " if task=="food" else "便利店 · ")+ticket.items
		if ticket.credit>0: title+="（另赊 ¥%d）"%ticket.credit
		data.wallet_log.append({"day":data.day,"delta":-ticket.paid,"balance":data.funds,"title":title})
		f.counter_sale["wallet_title"]=title
	return f.counter_sale.text

static func issue_cells(data: Dictionary):
	var f=data.five_day
	# Old store receipts (including zero-bottle checks) came with batteries.
	if not f.get("cells_issued",f.get("purchases",{}).has("water")):
		data.supplies.battery=int(data.supplies.get("battery",0))+maxi(0,4-Reserve.total(data,"battery"))
	f.cells_issued=true
