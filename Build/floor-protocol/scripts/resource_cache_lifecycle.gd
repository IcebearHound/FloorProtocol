extends RefCounted
## Release persistent GPU resources while RenderingServer is still alive.
## Gameplay/menu transitions keep these caches; only the owning game exits.
static func release():
	preload("res://scripts/campaign/phone_ui.gd").backpack_preview_scene=null
	preload("res://scripts/story_document_model.gd").textures.clear()
	preload("res://scripts/campaign/five_day_medical_card.gd").diagram_texture=null
	preload("res://scripts/asset_library.gd").cache.clear()
	preload("res://scripts/asset_library.gd").material_cache.clear()
	preload("res://scripts/actor_motion.gd").library_cache.clear()
	preload("res://scripts/adwit_skin.gd").cache.clear()
	preload("res://scripts/bloodlines_skin.gd").textures.clear()
	preload("res://scripts/bloodlines_skin.gd").boxes.clear()
	preload("res://scripts/icon_ui.gd").textures.clear()
	preload("res://scripts/item_icons.gd").textures.clear()
	var offline=preload("res://scripts/campaign/offline_preparation.gd")
	offline.data=null; offline.checked=false
	var thermal=preload("res://scripts/campaign/thermal_preparation.gd")
	thermal.data=null; thermal.checked=false
	var cabinets=preload("res://scripts/campaign/apartment_cabinet_cache.gd")
	cabinets.cache=null; cabinets.checked=false
	var cuts=preload("res://scripts/campaign/vent_geometry_cut.gd")
	cuts.cache=null; cuts.mesh_data.clear(); cuts.cache_checked=false
	var interactions=preload("res://scripts/prepared_interactions.gd")
	interactions.data=null; interactions.checked=false
	preload("res://scripts/campaign/person_portrait.gd").portraits=null
	preload("res://scripts/campaign/phone_avatar.gd").player_views.clear()
	var glass=preload("res://scripts/campaign/phone_glass_theme.gd")
	glass.themes.clear(); glass.styles.clear(); glass.textures.clear()
	preload("res://scripts/campaign/phone_juxin_icons.gd").cache.clear()
	preload("res://scripts/campaign/phone_qr.gd").textures.clear()
	preload("res://scripts/campaign/phone_settings_icons.gd").textures.clear()
