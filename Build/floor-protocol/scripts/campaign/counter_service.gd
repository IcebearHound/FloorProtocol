extends RefCounted
## The price rail and the host quote the same catalogue and reserve.
## Mandatory purchases still use the campaign's authored handoff.
const Delivery=preload("res://scripts/campaign/five_day_delivery.gd")
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Civic=preload("res://scripts/campaign/civic_jobs.gd")
const FiveDay=preload("res://scripts/campaign/five_day_rules.gd")
const Household=preload("res://scripts/campaign/household_tasks.gd")
const SHOPS={
	"shop":["六一二便利店","挑选补给",""],
	"diner_service":["邻里餐馆","点餐","问老板"],
	"hospital_pharmacy":["医院药房","选购药品","咨询药师"],
	"gas_service":["加油站","挑选备件","问值班员"]
}
const LABELS={"powerbank":"充电宝","medicine":"恢复药","defibrillator":"起搏器","food":"炖肉汤","sandwich":"可颂三明治","pizza":"香肠披萨"}

static func stocked(key: String) -> Array:
	return Catalog.SHOP_ITEMS if key=="shop" else Civic.SALES.get(key,[])

static func trading(data: Dictionary) -> bool:
	return Civic.open(data) and not (FiveDay.active(data) and int(data.day)>=5)

static func story(data: Dictionary,key: String) -> bool:
	if not FiveDay.active(data) or key not in ["shop","diner_service"]: return false
	var station="shop" if key=="shop" else "restaurant"
	for task in FiveDay.current(data).get("tasks",[]):
		if task.station==station and FiveDay.available(data,task): return true
	return false

static func interruption(data: Dictionary,key: String) -> bool:
	if not FiveDay.active(data): return false
	var f=data.five_day
	return key=="shop" and f.event=="D1-05" and f.done.has("flashlight") and not f.done.has("paper_map")

static func available(data: Dictionary,key: String) -> bool:
	return SHOPS.has(key) and trading(data) and not interruption(data,key) and not story(data,key)

static func reserve(data: Dictionary,solo: bool) -> int:
	var total=39 if Household.needs_flashlight(data) else 0
	if not solo or not FiveDay.active(data) or int(data.day)!=1: return total
	var f=data.five_day
	if f.event=="D1-05" or f.get("order",{}).get("status","")=="paid": return total
	# Before the visitor leaves we do not know whether the first order
	# includes a pane. Leave enough for either choice, even on an early trip.
	total+=FiveDay.first_order_total(data) if f.event=="D1-04" else 518
	if f.event=="D1-01" and not f.done.has("network"): total-=20
	return total

static func goods(data: Dictionary,key: String) -> Array:
	var items=stocked(key).duplicate()
	if key=="shop" and (int(data.supplies.get("flashlight",0))>0 or
			(int(data.day)==1 and (FiveDay.active(data) or not Household.evening(data)))):
		items.erase("flashlight")
	return items

# Balance is the actor's own wallet, including cents. Quantities share
# the campaign's existing storage limit, not just the visible player's bag.
static func refusal(data: Dictionary,key: String,item: String,cents: int,solo: bool) -> String:
	if not trading(data): return "已停业"
	if item not in stocked(key): return "这里不卖这件物品"
	if story(data,key) or interruption(data,key): return "先办完柜台上的事"
	if item=="flashlight":
		if int(data.supplies.get(item,0))>0: return "手电筒已购入"
		if int(data.day)==1 and (FiveDay.active(data) or not Household.evening(data)): return "等店长试灯"
	if int(data.supplies.get(item,0))>=12: return "库存已满"
	if FiveDay.active(data) and item in Delivery.GOODS:
		if data.five_day.has("delivery") and not Delivery.available(data,item):return "含待取货已满"
		if Delivery.total_owned(data,item)>=12:return "含储备已满"
	var cost=int(Catalog.DEFINITIONS[item].price)*100
	if cents<cost: return "零钱不足"
	var keep=0 if item=="flashlight" else reserve(data,solo)
	if cents-cost<keep*100: return "预留手电款 ¥39" if keep==39 else "预留必需款 ¥%d"%keep
	return ""

static func hint(data: Dictionary,key: String,prefix: String="") -> String:
	var line="[ E ] "+prefix+SHOPS[key][1]
	if key=="shop":return line
	var secondary=SHOPS[key][2]
	var job=Civic.state(data,"gas" if key=="gas_service" else "diner")
	if not FiveDay.active(data) and key!="hospital_pharmacy" and not job.is_empty() and int(job.step)==2 and not job.paid: secondary="领报酬"
	return line+"  [ 左键 ] "+secondary
