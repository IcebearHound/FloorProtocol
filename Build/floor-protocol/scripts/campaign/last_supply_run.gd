extends RefCounted
## Day four: the field list describes shortages, not mandatory shop visits.
## A prediction is read-only. Only the host's ordinary counter transaction
## spends the active customer's whole yuan, never the shared legacy balance.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const NAMES={"bread":"面包","water":"水","parts":"维修件"}
const PRICES={"bread":3,"water":2,"parts":2}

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
	needs[key]=maxi(0,people*2-Reserve.total(data,key))
	if task=="water": needs.parts=parts_missing(data)
	var total=0
	var lines=[]
	var goods={}
	for item in needs:
		var amount=int(needs[item])
		if amount<=0: continue
		lines.append(NAMES[item]+" ×%d"%amount)
		goods[item]=amount
		total+=amount*PRICES[item]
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
	if task=="water" and not f.has("cells_issued"):
		f.cells_issued=f.purchases.has("water")
	for item in ticket.goods:
		var amount=ticket.goods[item]
		var cost=amount*PRICES[item]
		var paid=mini(int(data.funds),cost)
		data.funds-=paid
		data.supplies[item]=int(data.supplies.get(item,0))+amount
		f.purchases[item]={"quantity":amount,"paid":paid,"credit":cost-paid}
	f.shopping_credit=int(f.get("shopping_credit",0))+ticket.credit
	f.counter_sale={"serial":int(f.get("counter_sale",{}).get("serial",0))+1,"task":task,"buyer":buyer,"text":ticket.items+"　"+ticket.price}
	if ticket.paid>0:
		if not data.has("wallet_log"): data.wallet_log=[]
		var title=("饭店 · " if task=="food" else "便利店 · ")+ticket.items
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
