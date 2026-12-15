extends RefCounted
const Food=preload("res://scripts/campaign/food_catalog.gd")
const SURVIVAL_ITEMS={"repair_pliers":"tool","flashlight":"flashlight","battery":"battery","aid":"aid","bandage":"bandage","medicine":"medicine","water":"water","water_cargo":"water","food":"food","parts":"parts","upgrades":"parts","tool":"tool"}

static var textures={}

# Studio-lit equipment illustrations. Exact item IDs only: parts and upgrades
# still have separate identities even though their legacy icon used one filename.
const FIELD_ART = "res://assets/ui/items/field/"
const FIELD_SCANS = {
	"aid": "res://assets/fieldwork/aid.png",
	"battery": "res://assets/fieldwork/battery.png",
}
const FIELD_IDS = [
	"aid", "alley_module", "badge", "bandage", "battery", "blueprint", "bread",
	"camera", "care_dressing", "case", "clean_laundry", "clinic_crate", "cloth", "contaminated_parcel",
	"curry", "defibrillator", "detector", "dirty_canvas", "dirty_laundry", "dirty_sheet", "dumplings",
	"fixed_alarm", "flashlight", "food", "fuse", "hatch_bar", "hatch_brace", "laundry_ticket",
	"lure", "medical_card", "medical_kit", "medical_record", "medicine", "muffin", "noodle_soup",
	"paper_map", "parcel", "parts", "phone", "pizza", "plate_rubbing", "portable_power",
	"powerbank", "radio", "repair_pliers", "repair_stock", "replacement_glass", "resident_key", "sandwich",
	"spiderbot", "strap", "tapes", "terminal", "tester", "tool", "water",
	"water_cargo", "wedge", "well_bypass", "well_toolbox", "window_boards",
]
const FIELD_ART_ALIASES = {"care_water": "water", "care_kit": "medical_kit", "evac_toolbox": "well_toolbox"}

static func field_asset_id(key: String) -> String:
	if key.begins_with("npc_") and key.ends_with("_key"): return "resident_key"
	if key in FIELD_IDS: return key
	return FIELD_ART_ALIASES.get(key,"")

static func field_texture(key: String) -> Texture2D:
	var asset=field_asset_id(key)
	if asset.is_empty(): return null
	var name="field:"+asset
	if not textures.has(name): textures[name]=load(FIELD_SCANS.get(asset,FIELD_ART+asset+".svg"))
	return textures[name]

static func survival_texture(key: String) -> Texture2D:
	if key=="aid":
		if not textures.has("moraazul:aid"): textures["moraazul:aid"]=load("res://assets/ui/health_pack_icons/BigHealPack.png")
		return textures["moraazul:aid"]
	if Food.DEFINITIONS.get(key,{}).has("sprite"): return null
	if not SURVIVAL_ITEMS.has(key): return null
	var name="survival:"+SURVIVAL_ITEMS[key]
	if not textures.has(name): textures[name]=load("res://assets/ui/survival_icons/"+SURVIVAL_ITEMS[key]+".png")
	return textures[name]

static func texture(key: String) -> Texture2D:
	var field=field_texture(key)
	if field!=null: return field
	var survival=survival_texture(key)
	if survival!=null: return survival
	if not textures.has(key): textures[key]=load("res://assets/ui/items/"+key+".png")
	return textures[key]

static func draw(canvas: Control,key: String,area: Rect2,available: bool=true):
	var icon=texture(key)
	if icon: canvas.draw_texture_rect(icon,area,false,Color.WHITE if available else Color(.52,.54,.50,.48))
