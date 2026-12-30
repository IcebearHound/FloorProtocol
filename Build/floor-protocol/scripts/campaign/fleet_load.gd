extends RefCounted
## Small sealed goods only. Tools, quest bundles, charged devices and
## unique records never enter this hold. Quantities and limits use grams.
const GOODS=["water","food","bread","sandwich","muffin","pizza","dumplings","curry","noodle_soup","battery","drone_cell","parts","bandage","aid","medicine","defibrillator","camera"]+preload("res://scripts/campaign/food_catalog.gd").PACKAGED
const GRAMS={
	"energy_drink":275,"electrolyte":355,"red_bean_milk":265,
	"energy_bar":65,"chocolate":45,"compressed_biscuit":120,
	"water":550,"food":400,"bread":180,"sandwich":240,"muffin":120,
	"pizza":650,"dumplings":420,"curry":520,"noodle_soup":680,
	"battery":120,"drone_cell":360,"parts":800,"bandage":60,"aid":480,
	"medicine":90,"defibrillator":1800,"camera":320
}
# Mission handoffs stay aircraft-only, with their own custody rules.
const AIR_TASK={"sealed_file":1100,"cloth":830,"portable_power":2000,"alley_module":480,"wedge":210,"repair_stock":950,"fixed_alarm":650}
const CAPACITY={"drone":2000,"spiderbot":3000,"board":1500,"motorcycle":8000,"car":24000}
const SLOTS={"drone":1,"spiderbot":4,"board":2,"motorcycle":10,"car":24}
const BOT="spiderbot"

static func kind(key: String) -> String:
	var model=key.get_slice("_",0)
	return "car" if preload("res://scripts/campaign/road_models.gd").MODELS.has(model) else model

static func flight_grams(item: String) -> int:
	return GRAMS.get(item,AIR_TASK.get(item,0))

static func hold(data: Dictionary,key: String) -> Array:
	return data.get("physical_items",{}).get("freight",{}).get(key,[])

static func revision(data: Dictionary) -> int:
	return int(data.get("physical_items",{}).get("freight_revision",0))

static func changed(ledger: Dictionary):
	ledger["freight_revision"]=int(ledger.get("freight_revision",0))+1

static func kg(grams: int) -> String:
	return ("%.2f"%(grams*.001)).trim_suffix("0").trim_suffix("0").trim_suffix(".")

static func weight(rows: Array) -> int:
	var n=0
	for row in rows: n+=GRAMS[row.item]
	return n

static func ratio(data: Dictionary,key: String) -> float:
	return float(weight(hold(data,key)))/CAPACITY[kind(key)]

static func payload(key: String,grams: int) -> String:
	return "%s / %s kg"%[kg(grams),kg(CAPACITY[kind(key)])]

static func manifest(rows: Array) -> Dictionary:
	var counts={}
	for row in rows: counts[row.item]=int(counts.get(row.item,0))+1
	return counts

static func fits(key: String,rows: Array,item: String) -> bool:
	var model=kind(key)
	return GRAMS.has(item) and rows.size()<SLOTS[model] and weight(rows)+GRAMS[item]<=CAPACITY[model]

static func stock(data: Dictionary,item: String) -> int:
	if not GRAMS.has(item): return 0
	var count=0
	var ledger=data.get("physical_items",{})
	for rows in ledger.get("freight",{}).values():
		for entry in rows:
			if entry.item==item: count+=1
	for craft in ledger.get("airlift",{}).values():
		if craft.get("load")==item: count+=1
	for row in ledger.get("ground",{}).values():
		if row.get("region","home")=="home" and row.item==item: count+=1
	return count

static func reserved(data: Dictionary) -> bool:
	var f=data.get("five_day",{})
	return f.get("event","") in ["D4-02","D4-03","D4-04"] or f.get("world",{}).get("preparation",{}).get("cargo",false)

static func valid(data: Dictionary) -> bool:
	var ledger=data.physical_items
	var holds=ledger.get("freight",{})
	if not data.get("watch_round",{}) is Dictionary: return false
	var rev=ledger.get("freight_revision",0)
	if not holds is Dictionary or not (rev is int or rev is float) or not is_finite(rev) or rev<0 or rev!=floor(rev): return false
	for key in holds:
		if not key is String or key!=BOT and (kind(key) not in ["motorcycle","board","car"] or not data.get("watch_round",{}).has(key)): return false
		var rows=holds[key]
		if not rows is Array or rows.is_empty() or rows.size()>SLOTS[kind(key)]: return false
		for entry in rows:
			if not entry is Dictionary or not entry.get("item") is String or not GRAMS.has(entry.item): return false
			if not entry.get("owner") is String or not ledger.bags.has(entry.owner): return false
		if weight(rows)>CAPACITY[kind(key)]: return false
	return true

# The story cell has a dedicated handoff at the very same saddle, and the
# night mission can lose the robot permanently. Return ordinary consignments
# to their actual senders before either handoff, even for offline residents.
static func reconcile(data: Dictionary):
	var ledger=data.physical_items
	var holds=ledger.get("freight",{})
	if holds.is_empty(): return
	var dog=data.get(BOT,{})
	var away=int(data.get("day",1))>=5
	for key in holds.keys():
		if key==BOT:
			if not away and dog.get("owned",true) and not dog.get("destroyed",false) and not dog.get("packed",false) and not reserved(data): continue
		elif not away and data.get("watch_round",{}).has(key): continue
		for entry in holds[key]:
			var bag=ledger.bags[entry.owner]
			bag[entry.item]=int(bag.get(entry.item,0))+1
			if data.supplies.has(entry.item): data.supplies[entry.item]+=1
		holds.erase(key)
		changed(ledger)
