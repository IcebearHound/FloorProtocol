extends RefCounted
## One quote in integer cents, shared by the physical placards, the advisor
## and the handset. An instalment is a payment, not a second bank loan.
const Round=preload("res://scripts/campaign/watch_round.gd")
const Cash=preload("res://scripts/campaign/phone_accounts.gd")
const Cars=preload("res://scripts/campaign/road_models.gd")
const STAFF="cast/psx/Character_37_Female"
const ADVISOR="林岚"
const DESK="arc_advisor"
const BAY="arc_bay_"
const APP="arcline"
const COUNTER="arc_order"
const ACTION="arc_sale"
const Corner=preload("res://scripts/campaign/arc_corner.gd")
const ADDRESS="槐荫里 · 东南十字路口"
const PLAZA=Corner.PLAZA
const RISE=5.62
const SITE={"id":"ArcMotors","title":"弧光 4S 店","bounds_min":[PLAZA.x-10.9,0,PLAZA.z-7.2],"bounds_size":[21.8,16.2,14.4]}
## A positive retail list, not the contents of the street vehicle folder.
## Service vehicles have neither a price, nor a plinth, nor an order path.
const PRICE={
	"elva":29800,"jade":29800,"motorcycle":Round.INFO.motorcycle.price,
	"bwcklomp":8880,"bwckoerier":10680,"bwcdiligence":12800,
	"bwc360":16980,"bwchoogland":18200,"bwccommissaris":21800,
	"frackhearth":13980,"frackhomestead":18600,"frackstampede":21980,
	"spagattialfresco":25900,"spagattivongola":32980,"spagattishu":36900
}
const FLOORS=[
	["elva","jade","motorcycle"],
	["bwcklomp","bwckoerier","bwcdiligence","bwc360","bwchoogland","bwccommissaris"],
	["frackhearth","frackhomestead","frackstampede","spagattialfresco","spagattivongola","spagattishu"]
]
const TERMS=[12,24,0]
static var local_stock=[]

static func model(sku: String) -> String:
	return "elva" if sku=="jade" else sku

static func available(sku: String) -> bool:
	if not PRICE.has(sku): return false
	return sku=="motorcycle" or Cars.saleable(model(sku))

static func installed() -> Array:
	# Private resources are fixed at game launch. A guest can have more
	# local files than the host, but must see the host's exact showroom.
	if local_stock.is_empty():
		local_stock=PRICE.keys().filter(available)
		local_stock.make_read_only()
	return local_stock

static func stock(floor_index: int,inventory: Array=[]) -> Array:
	var editions=installed() if inventory.is_empty() else inventory
	return FLOORS[floor_index].filter(func(sku): return sku in editions)

static func level(sku: String) -> int:
	for i in FLOORS.size():
		if sku in FLOORS[i]: return i
	return -1

static func title(sku: String) -> String:
	return Round.INFO.motorcycle.name if sku=="motorcycle" else Cars.name_for(model(sku))

static func trim(sku: String) -> String:
	return {"elva":"晨曦橙","jade":"松石青","motorcycle":"绯红"}.get(sku,"原厂配色")

static func paint(sku: String) -> Dictionary:
	return {"body":"23847b","finish":"metallic"} if sku=="jade" else {}

static func photo(sku: String) -> Texture2D:
	if sku in FLOORS[0]: return load("res://assets/dealership/"+sku+".webp")
	var file=Cars.icon_for(model(sku))
	return load(file) if not file.is_empty() else null

static func caption(sku: String) -> String:
	return title(sku)+(" · "+trim(sku) if sku in FLOORS[0] else "")

static func cost(sku: String) -> int:
	return int(PRICE[sku])*100

static func down(total: int,terms: int) -> int:
	return total if terms==0 else total/10

static func left(total: int,terms: int,completed: int) -> int:
	if terms==0 or completed==terms: return 0
	var financed=total-down(total,terms)
	return financed-(financed/terms)*completed

static func instalment(total: int,terms: int,completed: int) -> int:
	if terms==0 or completed==terms: return 0
	return left(total,terms,completed)-left(total,terms,completed+1)

static func money(cents: int) -> String:
	return "¥%d"%(cents/100) if cents%100==0 else "¥%d.%02d"%[cents/100,cents%100]

static func schedule(total: int,terms: int) -> String:
	if terms==0: return "一次付清"
	var first=instalment(total,terms,0)
	var last=instalment(total,terms,terms-1)
	if first==last: return "%d 期 × %s"%[terms,money(first)]
	return "前 %d 期各 %s，末期 %s"%[terms-1,money(first),money(last)]

static func due(order: Dictionary) -> int:
	return left(int(order.total),int(order.terms),int(order.completed))

static func owed(wallet: Dictionary,unit: String) -> bool:
	var order=wallet.get("auto_orders",{}).get(unit)
	return order!=null and due(order)>0

static func valid(wallet: Dictionary,fleet: Dictionary) -> bool:
	var orders=wallet.get("auto_orders",{})
	if not orders is Dictionary: return false
	for key in orders:
		var order=orders[key]
		if not key is String or not order is Dictionary or not PRICE.has(order.get("sku")): return false
		var ride=fleet.get(key)
		if not key in wallet.get("garage",[]) or not ride is Dictionary or ride.get("private")!=true: return false
		if Round.kind(key)!=model(order.sku): return false
		# Retain the signed amount when a later catalogue changes its price.
		if not Cash.integer(order.get("total")) or order.total<100 or order.total>100000000: return false
		if not Cash.integer(order.get("terms")) or int(order.terms) not in TERMS: return false
		if not Cash.integer(order.get("completed")) or order.completed<0 or order.completed>order.terms: return false
		if not Cash.integer(order.get("day")) or order.day<1 or order.day>4: return false
		if order.get("channel") not in ["desk","app"]: return false
		if not Round.Paint.valid(order.get("paint",{})): return false
		if order.has("after_sale") and (not Cash.integer(order.after_sale) or order.after_sale<0 or order.after_sale>100000000): return false
		if order.has("early") and (order.early!=true or order.terms==0 or order.completed!=order.terms): return false
	return true
