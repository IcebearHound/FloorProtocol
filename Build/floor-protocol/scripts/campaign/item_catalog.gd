extends RefCounted
const Icons=preload("res://scripts/item_icons.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Food=preload("res://scripts/campaign/food_catalog.gd")
static var icon_cache: Dictionary={}
const STORY_ICONS=["portable_power","tester","strap","alley_module","repair_stock","evac_toolbox","window_boards","well_bypass","well_toolbox","hatch_brace","hatch_bar","contaminated_parcel","cloth","paper_map","wedge","medical_kit","medical_card","medical_record","blueprint","plate_rubbing","replacement_glass","fixed_alarm","care_kit","care_dressing","care_water","dirty_canvas"]
static func survival_icon(key: String) -> Texture2D:
	return Icons.survival_texture(key)
const SHOP_ITEMS=["flashlight","food","water","bread","sandwich","muffin","battery","bandage","powerbank"]+Food.PACKAGED
const DEFINITIONS={
	"phone":{"name":"手机","icon":"phone"},
	"brass_seal":{"name":"铜签","icon":"brass_seal"},
	"powerbank":{"name":"充电宝 · 两次满充","icon":"powerbank","price":99},
	"flashlight":{"name":"手电筒","icon":"flashlight","price":39,"vendor":"shop"},
	"medicine":{"name":"生命恢复药","icon":"aid","price":36,"heal":55,"vendor":"pharmacy"},
	"defibrillator":{"name":"便携起搏器","icon":"aid","price":4980,"vendor":"pharmacy"},
	"drone":{"name":"飞行无人机","icon":"drone","price":2699},
	"drone_cell":{"name":"无人机备用电池","icon":"drone_cell","price":199},
	"spiderbot":{"name":"SpiderBot 检修机器狗","icon":"spiderbot","price":2980},
	"food":Food.DEFINITIONS.food,
	"water":Food.DEFINITIONS.water,
	"energy_drink":Food.DEFINITIONS.energy_drink,
	"electrolyte":Food.DEFINITIONS.electrolyte,
	"red_bean_milk":Food.DEFINITIONS.red_bean_milk,
	"energy_bar":Food.DEFINITIONS.energy_bar,
	"chocolate":Food.DEFINITIONS.chocolate,
	"compressed_biscuit":Food.DEFINITIONS.compressed_biscuit,
	"rattle":{"name":"响瓶","icon":"rattle"},
	"parts":{"name":"维修材料","icon":"parts","price":28},
	"battery":{"name":"电池","icon":"battery","price":8},
	"aid":{"name":"急救用品","icon":"aid","price":25,"heal":35},
	"camera":{"name":"摄像头","icon":"terminal","price":169},
	"bread":Food.DEFINITIONS.bread,
	"dumplings":Food.DEFINITIONS.dumplings,
	"noodle_soup":Food.DEFINITIONS.noodle_soup,
	"pizza":Food.DEFINITIONS.pizza,
	"sandwich":Food.DEFINITIONS.sandwich,
	"muffin":Food.DEFINITIONS.muffin,
	"curry":Food.DEFINITIONS.curry,
	"bandage":{"name":"绷带","icon":"aid","price":6,"heal":22},
	"radio":{"name":"电池收音机","icon":"radio"},
	"dirty_laundry":{"name":"202 待洗衣物","icon":"dirty_laundry"},
	"clean_laundry":{"name":"202 洗净衣物","icon":"clean_laundry"},
	"parcel":{"name":"待送包裹","icon":"parcel"},
	"water_cargo":{"name":"搬运饮水箱","icon":"water"}
}
# Original door IDs survive in saves; use the apartment numbers on the
# current door plaques and in the neighbours' handoff dialogue.
const UNITS={"npc_302":101,"npc_303":102,"npc_a_401":103,"npc_a_201":201,"npc_a_402":202,"npc_b_301":203}
static func unit(key: String) -> String:
	var door=key.trim_suffix("_key")
	if door=="resident": return ""
	return str(UNITS.get(door,door.trim_prefix("npc_").to_upper()))

static func title(key: String) -> String:
	if Physical.TITLES.has(key): return Physical.TITLES[key]
	if key.ends_with("_key"): return unit(key)+" 房门钥匙" if key!="resident_key" else "房门钥匙"
	return DEFINITIONS.get(key,{}).get("name",key)
static func _shared_contents(view: Dictionary) -> Dictionary:
	var out={}
	if view.get("spiderbot",{}).get("owned",true) and view.get("spiderbot",{}).get("packed",false): out.spiderbot=1
	for key in view.get("supplies",{}):
		if view.supplies[key]>0: out[key]=int(view.supplies[key])
	var flags=view.get("flags",{})
	var laundry=view.get("neighbor_jobs",{}).get("laundry",{})
	if not laundry.get("paid",false):
		var steps=laundry.get("completed",[]).size()
		if steps==1: out.dirty_laundry=1
		elif steps==3: out.clean_laundry=1
	if flags.get("radio_location","")=="packed": out.radio=1
	for house in view.get("house_flags",{}).values():
		if house.get("radio_location","")=="packed": out.radio=int(out.get("radio",0))+1
	for key in flags:
		if key.begins_with("npc_") and key.ends_with("_key") and flags[key]: out[key]=1
	return out

static func contents(view: Dictionary,peer: int=1) -> Dictionary:
	# Physical saves already assign supplies, keys and laundry to individual
	# bags. Don't project the shared stocks only to erase them every frame.
	var physical=view.has("physical_items")
	var out={} if physical else _shared_contents(view)
	var cargo=view.get("cargo",{})
	if int(cargo.get("holder",0))==peer and not cargo.is_empty():
		var item="parcel" if cargo.get("item")=="parcel" or str(cargo.get("item","")).begins_with("civic:") else "water_cargo"
		# A supply with the same name is reserved for its actual bag owner.
		if not physical or not view.get("supplies",{}).has(item): out[item]=1
	var owned=Physical.owned(view,peer)
	for key in owned:
		var quantity=int(owned[key])
		if quantity>0: out[key]=quantity
		else: out.erase(key)
	return out

static func amount(view: Dictionary,peer: int,key: String) -> int:
	# The rig checks its equipped key every tick, even empty hands ("none").
	# No story rule adds these keys outside the bag. Read the live ledger:
	# ownership may change between two queries in the same frame.
	if view.has("physical_items") and key in ["none","flashlight","repair_pliers"]:
		var ledger=view.physical_items
		var token=str(ledger.get("members",{}).get(str(peer),""))
		return maxi(0,int(ledger.get("bags",{}).get(token,{}).get(key,0)))
	return int(contents(view,peer).get(key,0))
# The existing icon also feeds world billboards and held-prop prints.
# Keep that contract; only explicitly 2D item consumers opt into the new art.
static func ui_icon(key: String) -> Texture2D:
	var field=Icons.field_texture(key)
	return field if field!=null else icon(key)

static func icon(key: String) -> Texture2D:
	if key=="drone": return preload("res://scripts/campaign/airlift_icon.gd").texture()
	if key=="drone_cell": return preload("res://scripts/campaign/airlift_icon.gd").cell()
	if key=="sealed_file": return preload("res://scripts/campaign/sealed_file.gd").icon()
	if key=="brass_seal" or key in Food.PACKAGED: return Icons.field_texture(key)
	if key=="rattle": return preload("res://scripts/campaign/rattle_bottle.gd").stamp_icon()
	if key in STORY_ICONS:
		var story="story_prop:"+key
		if not icon_cache.has(story): icon_cache[story]=load("res://assets/phone/icons/five_"+key+".res")
		return icon_cache[story]
	if Food.DEFINITIONS.get(key,{}).has("sprite"):
		if not icon_cache.has("dish:"+key): icon_cache["dish:"+key]=Food.icon(key)
		return icon_cache["dish:"+key]
	var survival=survival_icon(key)
	if survival!=null: return survival
	if key=="upgrades": key="parts"
	var name="key" if key.ends_with("_key") else {"dirty_sheet":"dirty_laundry","returned_coat":"dirty_laundry","laundry_ticket":"tasks","clinic_crate":"parcel"}.get(key,DEFINITIONS.get(key,{}).get("icon",key))
	if icon_cache.has(name): return icon_cache[name]
	if name=="food":
		var atlas=AtlasTexture.new(); atlas.atlas=load("res://assets/phone/food_sheet.png"); atlas.region=Rect2(0,0,48,48); icon_cache[name]=atlas; return atlas
	var path="res://assets/phone/icons/"+name+".png"
	if not ResourceLoader.exists(path): path="res://assets/phone/icons/"+name+".svg"
	icon_cache[name]=load(path) if ResourceLoader.exists(path) else load("res://assets/phone/icons/inventory.png")
	return icon_cache[name]
