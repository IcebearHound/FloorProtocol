extends RefCounted
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const CAPACITY=12
static var ITEMS: Array=Catalog.Food.ITEMS+["aid","bandage","medicine","battery","parts"]
static func contents(flags: Dictionary) -> Dictionary:
	# Old saves already paid for one water and one aid; migrate without charging again.
	return flags.get("bath_storage",{"water":1,"aid":1} if flags.get("bath_cache",false) else {})
static func used(stock: Dictionary) -> int:
	var count=0
	for amount in stock.values(): count+=int(amount)
	return count
static func permitted(value: String) -> bool:
	var parts=value.split(":")
	return parts.size()==2 and parts[0] in ["store","take"] and parts[1] in ITEMS
static func valid(view: Dictionary) -> bool:
	var homes=[view.get("flags",{})]
	if view.get("house_flags",{}) is Dictionary: homes.append_array(view.get("house_flags",{}).values())
	for flags in homes:
		if not flags is Dictionary: return false
		if not flags.has("bath_storage"): continue
		if not flags.bath_storage is Dictionary: return false
		for key in flags.bath_storage:
			var n=flags.bath_storage[key]
			if key not in ITEMS or not (n is int or n is float): return false
			if not is_finite(float(n)) or n!=floor(n) or n<0 or n>CAPACITY: return false
		if used(flags.bath_storage)>CAPACITY: return false
	return true
static func act(s,value: String,flags: Dictionary) -> String:
	if not permitted(value): return "请选择一种物资，逐份存入或取出。"
	var parts=value.split(":"); var key=parts[1]
	var stock=contents(flags).duplicate(); var count=int(stock.get(key,0))
	if parts[0]=="store":
		if used(stock)>=CAPACITY: return "储备柜已满（12 / 12），请先取出物资。"
		if not s.spend(key): return "背包中没有"+Catalog.title(key)+"。"
		stock[key]=count+1
	else:
		if count<=0: return "柜内没有"+Catalog.title(key)+"。"
		if int(s.data.supplies.get(key,0))>=12: return "背包中该物资已达携带上限。"
		stock[key]=count-1; s.data.supplies[key]=int(s.data.supplies.get(key,0))+1
	flags.bath_storage=stock; flags.erase("bath_cache")
	return ("已存入" if parts[0]=="store" else "已取出")+Catalog.title(key)+" ×1。柜内 %s / %s。"%[used(stock),CAPACITY]
static func panel(c,station: String):
	var stock=contents(c.Domestic.flags(c.public,c.Layout.house_for_key(station)))
	preload("res://scripts/campaign/storage_ui.gd").build(c,station,"cache",stock,ITEMS,CAPACITY,"卫生间储备柜")
