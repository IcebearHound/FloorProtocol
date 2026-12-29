extends RefCounted
## Release persistent GPU resources while RenderingServer is still alive.
## Gameplay/menu transitions keep these caches; only the owning game exits.
# A desk-only session may never touch the phone or street. Preloading those
# scripts here would compile the whole graph on the very first close event.
static func release():
	for path in ["campaign/offline_preparation","campaign/thermal_preparation","prepared_interactions"]:
		var prepared=ResourceLoader.get_cached_ref("res://scripts/"+path+".gd")
		if prepared:
			prepared.data=null; prepared.checked=false
	var cabinets=ResourceLoader.get_cached_ref("res://scripts/campaign/apartment_cabinet_cache.gd")
	if cabinets:
		cabinets.cache=null; cabinets.checked=false
	var cuts=ResourceLoader.get_cached_ref("res://scripts/campaign/vent_geometry_cut.gd")
	if cuts:
		cuts.cache=null; cuts.mesh_data.clear(); cuts.cache_checked=false
	var phone=ResourceLoader.get_cached_ref("res://scripts/campaign/phone_ui.gd")
	if phone: phone.backpack_preview_scene=null
	var medical=ResourceLoader.get_cached_ref("res://scripts/campaign/five_day_medical_card.gd")
	if medical: medical.diagram_texture=null
	var portrait=ResourceLoader.get_cached_ref("res://scripts/campaign/person_portrait.gd")
	if portrait: portrait.portraits=null
	for path in COLLECTIONS:
		var resident=ResourceLoader.get_cached_ref("res://scripts/"+path+".gd")
		if resident:
			for key in COLLECTIONS[path]: resident.get(key).clear()

const COLLECTIONS={
	"story_document_model":["textures"],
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
