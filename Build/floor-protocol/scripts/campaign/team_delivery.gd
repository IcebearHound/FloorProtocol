extends RefCounted
## Host-owned shared cart. Checkout compares the displayed cart revision.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const SHIPPING=2
static func available(d: Dictionary,item: String,extra: int=1) -> bool:
	var info=Catalog.DEFINITIONS.get(item,{})
	if not info.has("price") or info.has("vendor"): return false
	var count=int(d.supplies.get(item,0))+int(d.get("team_cart",{}).get(item,0))+extra
	for row in d.get("phone_orders",[]):
		if row.item==item and row.get("status","")!="claimed": count+=1
	if item=="spiderbot": return not d.spiderbot.get("owned",false) and count<=1
	return count<=12
static func order(model,item: String,_house: String) -> String:
	var d=model.data
	if d.stage!="home" or d.day>5: return "社区配送已停止。"
	if not available(d,item): return "商品无法网购、已拥有，或库存与待取件已满。"
	if not d.has("team_cart"): d.team_cart={}
	d.team_cart[item]=int(d.team_cart.get(item,0))+1
	d["cart_revision"]=int(d.get("cart_revision",0))+1
	return "已加入团队购物车。全队核对数量后，在购物车结账；此时尚未付款。"
static func remove(model,item: String) -> String:
	var d=model.data; var cart=d.get("team_cart",{})
	if not cart.has(item): return "购物车中没有这件商品。"
	cart[item]-=1
	if cart[item]<=0: cart.erase(item)
	d["cart_revision"]=int(d.get("cart_revision",0))+1
	return "已从团队购物车移除一件。"
static func checkout(model,version: String) -> String:
	var d=model.data; var cart=d.get("team_cart",{})
	if d.stage!="home" or d.day>5: return "社区配送已停止。"
	if not version.is_valid_int() or int(version)!=int(d.get("cart_revision",0)): return "队友已修改或结算购物车，请核对最新购物车后重试。"
	if cart.is_empty(): return "团队购物车为空。"
	var total=SHIPPING; var count=0
	for item in cart:
		if not available(d,item,0): return "库存或待取件数量已变化，请调整购物车。"
		total+=int(Catalog.DEFINITIONS[item].price)*int(cart[item]); count+=int(cart[item])
	if d.funds<total: return "余额不足，合计含运费 ¥%s。"%total
	if model.Household.needs_flashlight(d) and d.funds-total<39: return "请预留 ¥39 购买首日任务手电筒。"
	if not d.has("phone_orders"): d.phone_orders=[]
	var open_count=d.phone_orders.filter(func(row):return row.get("status","")!="claimed").size()
	if open_count+count>100: return "待取订单过多，请先签收。"
	while d.phone_orders.size()+count>100:
		for i in d.phone_orders.size():
			if d.phone_orders[i].get("status","")=="claimed": d.phone_orders.remove_at(i); break
	d.funds-=total
	d["checkout_serial"]=int(d.get("checkout_serial",0))+1
	for item in cart:
		for i in int(cart[item]):
			d["order_serial"]=int(d.get("order_serial",0))+1
			d.phone_orders.append({"id":d.order_serial,"batch":d.checkout_serial,"day":d.day,"delivery_day":int(d.day)+1,"item":item,"price":int(Catalog.DEFINITIONS[item].price),"shipping":SHIPPING if count==1 else 0,"status":"ordered","house":"HouseA"})
			count-=1
	d.team_cart={}; d.cart_revision+=1
	if not d.has("wallet_log"): d.wallet_log=[]
	d["wallet_serial"]=int(d.get("wallet_serial",0))+1
	d.wallet_log.append({"id":d.wallet_serial,"day":d.day,"delta":-total,"balance":d.funds,"title":"团队网购（含运费 ¥%s）"%SHIPPING})
	if d.wallet_log.size()>100: d.wallet_log.pop_front()
	return "团队订单已付款 ¥%s（含运费 ¥%s），第 %s 天到达驿站。"%[total,SHIPPING,int(d.day)+1]
static func dispatch(model,house: String) -> String:
	tick(model)
	var count=0
	for row in model.data.get("phone_orders",[]):
		if row.get("house","HouseA")==house and row.get("status","")=="station":
			row.status="transit"; row["arrives_at"]=float(model.data.total_time)+18; count+=1
	return "小方：收到，%s 件物资正在送往你家，约 18 秒后敲门。"%count if count>0 else "小方：暂时没有可派送物资，网购次日到达驿站。"
static func tick(model):
	var changed=false
	for row in model.data.get("phone_orders",[]):
		if row.get("status","")=="ordered" and int(model.data.day)>=int(row.get("delivery_day",int(row.day)+1)): row.status="station"; changed=true
		if row.get("status","")=="transit" and float(model.data.total_time)>=float(row.arrives_at): row.status="door"; changed=true
	if changed: model.data.revision=int(model.data.get("revision",0))+1
static func claim(model,house: String) -> String:
	var count=0
	for row in model.data.get("phone_orders",[]):
		if row.get("house","HouseA")!=house or row.get("status","")!="door": continue
		if row.item=="spiderbot": model.data.spiderbot.owned=true; model.data.spiderbot.packed=true
		else:
			if int(model.data.supplies.get(row.item,0))>=12: continue
			model.data.supplies[row.item]=int(model.data.supplies.get(row.item,0))+1
		row.status="claimed"; count+=1
	return "已签收 %s 件物资，放入共用背包；库存已满的物资保留在门口。"%count if count else "没有可签收物资，或共用背包已满。"
static func status(row: Dictionary) -> String:
	if row.get("status","")=="ordered": return "已付款 · 第 %s 天到达驿站"%row.get("delivery_day",int(row.get("day",1))+1)
	return {"station":"已到驿站 · 等待配送留言","transit":"小方配送中","door":"已送达房门 · 等待签收","claimed":"已签收"}.get(row.get("status","claimed"),"处理中")
