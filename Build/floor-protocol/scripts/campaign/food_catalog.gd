extends RefCounted
## One source for nutrition, prices and the licensed 96px sprite-sheet frames.
## Keep food/bread keys so existing saves and story rewards retain their stock.
const CANS=["energy_drink","electrolyte","red_bean_milk"]
const SNACKS=["energy_bar","chocolate","compressed_biscuit"]
const PACKAGED=CANS+SNACKS
const DRINKS=["water"]+CANS
const ITEMS=["food","bread","dumplings","noodle_soup","pizza","sandwich","muffin","curry"]+DRINKS+SNACKS
const RECOVERY_BONUS=50
const DEFINITIONS={
	"food":{"name":"炖肉蔬菜汤","sprite":"Hearty_Stew_Bowl","price":22,"hunger":38.0,"hydration":20.0},
	"bread":{"name":"乡村面包","sprite":"Crusty_Bread_Loaf","price":9,"hunger":50.0,"hydration":0.0},
	"dumplings":{"name":"蒸饺","sprite":"Steamer_Dumplings","price":15,"hunger":42.0,"hydration":8.0},
	"noodle_soup":{"name":"汤面","sprite":"Noodle_Soup_Bowl","price":14,"hunger":30.0,"hydration":35.0},
	"pizza":{"name":"香肠披萨","sprite":"Pepperoni_Pizza_Slice","price":18,"hunger":45.0,"hydration":0.0},
	"sandwich":{"name":"可颂三明治","sprite":"Croissant_Sandwich","price":13,"hunger":40.0,"hydration":5.0},
	"muffin":{"name":"蓝莓麦芬","sprite":"Blueberry_Muffin","price":8,"hunger":25.0,"hydration":0.0},
	"curry":{"name":"咖喱饭","sprite":"Red_Curry_Rice_Bowl","price":24,"hunger":55.0,"hydration":8.0},
	"water":{"name":"饮水","icon":"water","price":2,"hunger":0.0,"hydration":45.0},
	"energy_drink":{"name":"能量饮料","price":7,"hunger":0.0,"hydration":15.0,"boost":45},
	"electrolyte":{"name":"电解质水","price":5,"hunger":0.0,"hydration":60.0},
	"red_bean_milk":{"name":"红豆牛奶","price":6,"hunger":18.0,"hydration":20.0},
	"energy_bar":{"name":"能量棒","price":8,"hunger":32.0,"hydration":0.0,"boost":25},
	"chocolate":{"name":"巧克力","price":3,"hunger":16.0,"hydration":0.0},
	"compressed_biscuit":{"name":"压缩饼干","price":12,"hunger":65.0,"hydration":0.0}
}
static func verb(key: String) -> StringName:
	return &"drink" if key in DRINKS else &"soup" if key=="food" else &"eat"

static func benefit(key: String) -> String:
	if not DEFINITIONS.has(key): return ""
	var info=DEFINITIONS[key]
	var effects=[]
	if info.hunger>0: effects.append("饱食 +%d"%info.hunger)
	if info.hydration>0: effects.append("解渴 +%d"%info.hydration)
	if info.has("boost"): effects.append("回体加速 %d秒"%info.boost)
	return "  ".join(effects)
static func icon(key: String) -> Texture2D:
	if not DEFINITIONS.get(key,{}).has("sprite"): return null
	var atlas=AtlasTexture.new()
	atlas.atlas=load("res://assets/food/"+DEFINITIONS[key].sprite+".png")
	atlas.region=Rect2(0,0,96,96)
	return atlas
