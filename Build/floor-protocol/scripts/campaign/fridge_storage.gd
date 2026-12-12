extends RefCounted
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const ITEMS=Catalog.Food.ITEMS
const CAPACITY=6
static func contents(flags: Dictionary) -> Dictionary:
	return flags.get("fridge_storage",{"food":int(flags.get("fridge_food",0))})
static func used(stock: Dictionary) -> int:
	var count=0
	for n in stock.values(): count+=int(n)
	return count
static func permitted(value: String) -> bool:
	if value in ["open","close","store","take"]: return true
	var parts=value.split(":")
	return parts.size()==2 and parts[0] in ["store","take"] and parts[1] in ITEMS
static func valid(view: Dictionary) -> bool:
	var homes=[view.get("flags",{})]
	if view.get("house_flags",{}) is Dictionary: homes.append_array(view.get("house_flags",{}).values())
	for f in homes:
		if not f is Dictionary: return false
		if not f.has("fridge_storage"): continue
		if not f.fridge_storage is Dictionary: return false
		for key in f.fridge_storage:
			var n=f.fridge_storage[key]
			if key not in ITEMS or not (n is int or n is float): return false
			if not is_finite(float(n)) or n!=floor(n) or n<0 or n>CAPACITY: return false
		if used(f.fridge_storage)>CAPACITY: return false
	return true
static func act(s,value: String,f: Dictionary) -> String:
	if value in ["open","close"]:
		f.fridge_open=value=="open"; return "冰箱门已打开。" if f.fridge_open else "冰箱门已关闭。"
	if not permitted(value): return "无法存放这件物品。"
	if not f.get("fridge_open",false): return "请先打开冰箱门。"
	var parts=value.split(":"); var key=parts[1] if parts.size()==2 else "food"
	var stock=contents(f).duplicate(); var n=int(stock.get(key,0))
	if parts[0]=="store":
		if used(stock)>=CAPACITY: return "冰箱已满（6 / 6）。"
		if not s.spend(key): return "背包中没有"+Catalog.title(key)+"。"
		stock[key]=n+1
	else:
		if n<=0: return "冰箱内没有"+Catalog.title(key)+"。"
		if int(s.data.supplies.get(key,0))>=12: return "背包中该物资已达携带上限。"
		stock[key]=n-1; s.data.supplies[key]=int(s.data.supplies.get(key,0))+1
	f.fridge_storage=stock; f.erase("fridge_food")
	return ("已冷藏" if parts[0]=="store" else "已取出")+Catalog.title(key)+" ×1。"
static func panel(c,station: String):
	var stock=contents(c.Domestic.flags(c.public,c.Layout.house_for_key(station)))
	preload("res://scripts/campaign/storage_ui.gd").build(c,station,"fridge",stock,ITEMS,CAPACITY,"冰箱")
