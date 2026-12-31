extends RefCounted
## Release persistent GPU resources while RenderingServer is still alive.
## Gameplay/menu transitions keep these caches; only the owning game exits.
# A desk-only session may never touch the phone or street. Preloading those
# scripts here would compile the whole graph on the very first close event.
static func initialized(resident: Script,keys: Array) -> bool:
	if not resident.can_instantiate(): return false
	for key in keys:
		if not resident.get(key) is Dictionary: return false
	return true

static func unready_path() -> String:
	for path in COLLECTIONS:
		var source="res://scripts/"+path+".gd"
		var resident=ResourceLoader.get_cached_ref(source)
		if resident is GDScript and not initialized(resident,COLLECTIONS[path]): return source
	return ""

static func release():
	for path in ["campaign/offline_preparation","campaign/thermal_preparation","prepared_interactions"]:
		var prepared=ResourceLoader.get_cached_ref("res://scripts/"+path+".gd")
		if prepared and prepared.can_instantiate():
			prepared.data=null; prepared.checked=false
	var cabinets=ResourceLoader.get_cached_ref("res://scripts/campaign/apartment_cabinet_cache.gd")
	if cabinets and cabinets.can_instantiate():
		cabinets.cache=null; cabinets.checked=false
	var cuts=ResourceLoader.get_cached_ref("res://scripts/campaign/vent_geometry_cut.gd")
	if cuts and cuts.can_instantiate():
		cuts.cache=null; cuts.cache_checked=false
	var phone=ResourceLoader.get_cached_ref("res://scripts/campaign/phone_ui.gd")
	if phone and phone.can_instantiate(): phone.backpack_preview_scene=null
	var medical=ResourceLoader.get_cached_ref("res://scripts/campaign/five_day_medical_card.gd")
	if medical and medical.can_instantiate(): medical.diagram_texture=null
	var portrait=ResourceLoader.get_cached_ref("res://scripts/campaign/person_portrait.gd")
	if portrait and portrait.can_instantiate(): portrait.portraits=null
	for path in COLLECTIONS:
		var resident=ResourceLoader.get_cached_ref("res://scripts/"+path+".gd")
		if resident and resident.can_instantiate():
			for key in COLLECTIONS[path]:
				var store=resident.get(key)
				if store is Dictionary: store.clear()

const COLLECTIONS={
	"story_document_model":["textures"],
	"campaign/vent_geometry_cut":["mesh_data"],
	"asset_library":["cache","material_cache"],
	"actor_motion":["library_cache"],
	"adwit_skin":["cache"],
	"bloodlines_skin":["textures","boxes"],
	"icon_ui":["textures"],
	"item_icons":["textures"],
	"campaign/phone_avatar":["player_views"],
	"campaign/phone_glass_theme":["themes","styles","textures"],
	"campaign/phone_juxin_icons":["cache"],
	"campaign/phone_qr":["textures"],
	"campaign/phone_settings_icons":["textures"]
}
