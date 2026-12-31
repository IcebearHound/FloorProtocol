extends RefCounted
const Food=preload("res://scripts/campaign/food_catalog.gd")
const SURVIVAL_ITEMS={"repair_pliers":"tool","flashlight":"flashlight","battery":"battery","aid":"aid","bandage":"bandage","medicine":"medicine","water":"water","water_cargo":"water","food":"food","parts":"parts","upgrades":"parts","tool":"tool"}

static var textures={}

# Studio-lit equipment illustrations. Exact item IDs only: parts and upgrades
# still have separate identities even though their legacy icon used one filename.
const FIELD_ART = "res://assets/ui/items/field/"
const FIELD_SCANS = {
	"aid": "res://assets/fieldwork/aid.png",
	"brass_seal": "res://assets/fieldwork/brass_seal.png",
	"battery": "res://assets/fieldwork/battery.png",
	"flashlight": "res://assets/fieldwork/torch.png",
	"repair_stock": "res://assets/fieldwork/bracket.png",
	"portable_power": "res://assets/fieldwork/power_station.png",
}
const FIELD_IDS = [
	"aid", "alley_module", "badge", "bandage", "battery", "blueprint", "brass_seal", "bread",
	"camera", "care_dressing", "case", "clean_laundry", "clinic_crate", "cloth", "contaminated_parcel",
	"curry", "defibrillator", "detector", "dirty_canvas", "dirty_laundry", "dirty_sheet", "dumplings",
	"fixed_alarm", "flashlight", "food", "fuse", "hatch_bar", "hatch_brace", "laundry_ticket",
	"lure", "medical_card", "medical_kit", "medical_record", "medicine", "muffin", "noodle_soup",
	"paper_map", "parcel", "parts", "phone", "pizza", "plate_rubbing", "portable_power",
	"powerbank", "radio", "repair_pliers", "repair_stock", "replacement_glass", "resident_key", "sandwich",
	"spiderbot", "strap", "tapes", "terminal", "tester", "tool", "water",
	"water_cargo", "wedge", "well_bypass", "well_toolbox", "window_boards",
]
const FIELD_ART_ALIASES = {"returned_coat": "dirty_sheet", "care_water": "water", "care_kit": "medical_kit", "evac_toolbox": "well_toolbox"}

# Slots follow the painted sheets, left to right. AtlasTexture keeps the
# cutouts on a shared GPU page. All non-UI (3D printed) assets stay separate.
const SHEETS={
	"provisions":["food","bread","dumplings","noodle_soup","pizza","sandwich","muffin","curry","water"],
	"everyday":["phone","bandage","repair_pliers","paper_map","medical_kit","radio","medical_card","medical_record","powerbank"],
	"laundry":["parcel","dirty_sheet","laundry_ticket","clean_laundry","cloth","dirty_laundry","clinic_crate","contaminated_parcel","dirty_canvas"],
	"service":["tester","alley_module","well_bypass","wedge","strap","parts","well_toolbox","fixed_alarm","window_boards"],
	"refuge":["blueprint","plate_rubbing","replacement_glass","hatch_brace","hatch_bar","water_cargo","defibrillator","care_dressing","medicine"],
	"watch":["badge","case","detector","fuse","lure","resident_key","tapes","terminal","tool"],
	"optics":["camera","spiderbot"],
}

static func artwork(asset: String) -> Texture2D:
	if FIELD_SCANS.has(asset): return load(FIELD_SCANS[asset])
	for page in SHEETS:
		var index=SHEETS[page].find(asset)
		if index<0: continue
		var cut=AtlasTexture.new()
		cut.atlas=load("res://assets/fieldwork/"+page+".png")
		var columns=2 if page=="optics" else 3
		var width=cut.atlas.get_width()/columns
		var row=floori(float(index)/columns)
		var start=Vector2((index%columns)*width,row*width)
		# Fit the actual transparent gutters, particularly the clipboard
		# clip and rolled canvas, rather than cutting the top off a prop.
		if page=="everyday": start.y=[0,409,819][row]
		if asset=="dirty_canvas": start.x-=14
		if asset=="strap": start.x-=8
		if asset=="case": start.x+=8
		if asset=="noodle_soup": start.x+=4
		# Mips sample both sides of the atlas boundary. Leave the empty
		# part of a close neighbour's cell transparent, not in the sample.
		var left=24 if asset=="detector" else 0
		var right=28 if asset=="contaminated_parcel" else 0
		cut.region=Rect2(start+Vector2(left,0),Vector2(width-left-right,width))
		cut.margin=Rect2(left,0,left+right,0)
		cut.filter_clip=true
		return cut
	return load(FIELD_ART+asset+".svg")

static func field_asset_id(key: String) -> String:
	if key.begins_with("npc_") and key.ends_with("_key"): return "resident_key"
	if key in FIELD_IDS: return key
	return FIELD_ART_ALIASES.get(key,"")

static func field_texture(key: String) -> Texture2D:
	if key in Food.PACKAGED:
		if not textures.has(key):
			var art=preload("res://scripts/campaign/drink_can.gd") if key in Food.CANS else preload("res://scripts/campaign/pocket_snack.gd")
			textures[key]=art.icon(key)
		return textures[key]
	var asset=field_asset_id(key)
	if asset.is_empty(): return null
	var name="field:"+asset
	if not textures.has(name): textures[name]=artwork(asset)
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
