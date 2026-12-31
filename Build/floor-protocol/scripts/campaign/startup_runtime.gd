extends RefCounted
## Compile one ordered script graph on the loading thread.
# Office handoff: compile in dependency order only after the first desk draw.
# The validator and tray have no field-service dependency. Let a pressed
# book open as soon as this prefix has compiled, not after chapter_director.
const MODEL="res://scripts/campaign/campaign_state.gd"
const CATALOG=[
	"res://scripts/campaign/five_day_rules.gd", "res://scripts/campaign/household_tasks.gd",
	"res://scripts/campaign/five_day_experience.gd",
	"res://scripts/campaign/neighborhood_jobs.gd", "res://scripts/campaign/civic_jobs.gd",
	"res://scripts/campaign/nutrition_rules.gd",
	"res://scripts/campaign/five_day_delivery.gd", "res://scripts/campaign/domestic.gd",
	"res://scripts/campaign/safe07_intake.gd", MODEL, "res://scripts/shift_tray.gd"
]
# The source shell also uses the package base and staff avatar from SHARED.
# Compile the remaining attached scripts before its resource worker starts.
const PACKAGE_TYPES=[
	"res://scripts/world/neighborhood_navigation.gd",
	"res://scripts/world/manual_door_v090.gd",
	"res://scripts/campaign/shop_doors.gd",
]
const SHELL_TYPES=["res://scripts/campaign/startup_scene_data.gd","res://scripts/staff_avatar.gd"]+PACKAGE_TYPES
const SERVICES=CATALOG+SHELL_TYPES+[
	# The chapter constructs its drone screen; a book check needs only drone_link.valid.
	"res://scripts/campaign/drone_screen.gd",
	"res://scripts/campaign/carriage_ending.gd", "res://scripts/world.gd",
	"res://scripts/ground_items.gd", "res://scripts/storage.gd",
	"res://scripts/campaign/safe07_freight.gd", "res://scripts/campaign/ninth_shift.gd",
	"res://scripts/hud_layout.gd", "res://scripts/backpack_panel.gd",
	"res://scripts/interaction_indicator.gd", "res://scripts/interaction_feedback.gd",
	# The save validator inspects orders; only live couriers need arm IK.
	"res://scripts/campaign/linen_grip.gd",
	"res://scripts/campaign/pulse_ticket.gd", "res://scripts/watch_break.gd",
	"res://scripts/campaign/horror_presentation.gd",
	"res://scripts/speech.gd",
	"res://scripts/task_guidance.gd",
	"res://scripts/campaign/survival.gd",
	"res://scripts/campaign/nutrition_view.gd", "res://scripts/campaign/campaign_inventory.gd",
	"res://scripts/campaign/item_introduction.gd", "res://scripts/campaign/scene_actions.gd",
	"res://scripts/campaign/phone_facility.gd",
	"res://scripts/campaign/dialogue_audio.gd", "res://scripts/campaign/chapter_director.gd"
]
# The two packed rooms can be read once their attached types are ready.
# Departments are fitted later, never in either scene's parser. A home
# entry can compile these alongside the live five-day cast, but must join
# before binding a floor or handing off to a second round.
const DEPARTMENTS=[
	"res://scripts/ward_service.gd",
	"res://scripts/campaign/safe07_checkpoint.gd",
	"res://scripts/campaign/safe07_reprises.gd",
	"res://scripts/campaign/safe07_vertical.gd",
	"res://scripts/campaign/facility_story.gd",
]
const FACILITY_TYPES=[
	# Keep room scripts and coatings on this ordered reader, not
	# nested inside the scene worker during a cold floor load.
	"res://scripts/editable_floor.gd",
	"res://scripts/campaign/wall_terminal.gd",
	"res://scripts/facility_dossier.gd",
	"res://scripts/environment_dressing.gd",
	"res://scripts/shelter_fittings.gd",
	"res://scripts/campaign/safe07_dispatch_case.gd",
	"res://scripts/floor_plan.gd",
	"res://shaders/section_surface.gdshader",
	"res://shaders/checkpoint_glass.gdshader",
	"res://shaders/section_etch.gdshader",
	"res://scripts/horror_architecture.gd",
	"res://scripts/metro_platform.gd",
	"res://scripts/sealed_wing.gd",
	"res://shaders/standing_water.gdshader",
	"res://shaders/vessel_glass.gdshader",
]
# Keep the paged shell type (and its NeighborhoodPackage base class)
# first: only once both are resident can the loader stream street pages.
# editable_floor streams the survey; facility_story owns the transfer print,
# intake band and ward fittings. Their desk callers only need them in play.
# Only the menu's common reader and entry routes load these services.
const ROUND_SERVICES=[
	"res://scripts/expedition.gd",
	"res://scripts/night_director.gd",
	"res://scripts/work_orders.gd",
	"res://scripts/encounters.gd",
	"res://scripts/locker_pressure.gd",
	"res://scripts/monitor_system.gd",
	"res://scripts/subway.gd",
	"res://scripts/field_devices.gd",
	"res://scripts/reception_dialogue.gd",
	"res://scripts/facility_tasks.gd",
	"res://scripts/spectator.gd",
	"res://scripts/monitor_panel.gd",
	"res://scripts/surveillance.gd",
]
const SHARED=["res://scripts/campaign/startup_scene_data.gd"]+FACILITY_TYPES+ROUND_SERVICES+[
	"res://scripts/campaign/incremental_scene.gd",
	"res://scripts/campaign/startup_scene_cache.gd",
	"res://scripts/menu_resource_indicator.gd",
	"res://scripts/staff_avatar.gd",
	# These dynamic loads otherwise compile in the one synchronous frame
	# that binds equipment and swaps from the desk to the live chapter.
	"res://scripts/player.gd",
	"res://scripts/actor_equipment.gd",
	"res://scripts/campaign/shift_fittings.gd",
	"res://scripts/horror_typography.gd",
	"res://scripts/campaign/optical_archive.gd",
	"res://scripts/campaign/residential_life.gd",
	"res://scripts/campaign/household_view.gd",
	"res://scripts/campaign/context_icons.gd",
	"res://scripts/interaction_indicator.gd",
	"res://scripts/campaign/phone_power.gd",
	"res://scripts/campaign/phone_services.gd",
	"res://scripts/campaign/phone_social.gd",
	"res://scripts/campaign/loading_trace.gd",
	"res://scripts/campaign/static_shadow_batches.gd",
	"res://scripts/asset_library.gd",
	"res://scripts/campaign/startup_assets.gd",
	"res://scripts/campaign/five_day_assets.gd",
	"res://scripts/carried_backpack.gd",
	"res://scripts/campaign/thermal_preparation.gd",
	"res://scripts/campaign/offline_preparation.gd",
]
# A shift restored at the facility needs the same roster, chapter and
# inventory code, but none of the street construction or layout passes.
const NEIGHBORHOOD=PACKAGE_TYPES+[
	"res://scripts/campaign/city_detail_batches.gd",
	"res://scripts/campaign/compound_gate_collision.gd",
	"res://scripts/campaign/vent_geometry_cut.gd",
	"res://scripts/campaign/apartment_cabinet_cache.gd",
	"res://scripts/campaign/huaiyin_hospital.gd",
	"res://scripts/campaign/huaiyin_courtyard.gd",
	"res://scripts/campaign/huaiyin_sewer_layout.gd",
	"res://scripts/campaign/huaiyin_render_budget.gd",
	"res://scripts/campaign/residential_cast.gd",
	"res://scripts/actor_motion.gd",
	"res://scripts/cast.gd",
	"res://scripts/campaign/geometry_cut_cache.gd",
	"res://scripts/campaign/campaign_space.gd",
	"res://scripts/campaign/huaiyin_water_facilities.gd",
	"res://scripts/campaign/huaiyin_parcel_layout.gd",
	"res://scripts/campaign/huaiyin_pond.gd",
	"res://scripts/campaign/huaiyin_landscape.gd",
	"res://scripts/campaign/huaiyin_bus_stop.gd",
	"res://scripts/campaign/huaiyin_pizza_layout.gd",
	"res://scripts/campaign/huaiyin_metro_layout.gd",
	"res://scripts/campaign/huaiyin_apartment.gd",
	"res://scripts/menu_stage.gd",
	"res://scripts/campaign/community_scene.gd",
	"res://scripts/campaign/shared_home.gd",
	"res://scripts/campaign/native_cabinet_layout.gd",
	"res://scripts/campaign/interior_surface_stability.gd",
	"res://scripts/campaign/huaiyin_manhole_paint.gd",
	"res://scripts/campaign/neighborhood_preparation.gd",
	"res://scripts/campaign/preparation_state.gd",
	"res://scripts/campaign/animal_actor.gd",
]
# Resolve the big subgraphs individually so progress advances and the
# compiler can be stopped between them before it reaches five_day_world.
const STORY=[
	"res://scripts/campaign/home_lighting.gd",
	"res://scripts/campaign/five_day_phone.gd",
	"res://scripts/campaign/five_day_visitors.gd",
	"res://scripts/campaign/five_day_delivery.gd",
	"res://scripts/campaign/five_day_fuel.gd",
	"res://scripts/campaign/five_day_clinic.gd",
	"res://scripts/campaign/five_day_camp.gd",
	"res://scripts/campaign/five_day_group.gd",
	"res://scripts/campaign/five_day_preparation.gd",
	"res://scripts/campaign/five_day_lure.gd",
	"res://scripts/campaign/five_day_tv.gd",
	"res://scripts/campaign/five_day_underground.gd",
	"res://scripts/campaign/five_day_refuge_radio.gd",
	"res://scripts/campaign/five_day_medical_care.gd",
	"res://scripts/campaign/five_day_evacuation.gd",
	"res://scripts/campaign/five_day_invitation.gd",
	"res://scripts/campaign/five_day_reinforcement.gd",
	"res://scripts/campaign/five_day_night.gd",
	"res://scripts/campaign/five_day_intrusion.gd",
	"res://scripts/campaign/five_day_siege.gd",
	"res://scripts/campaign/five_day_false_platform.gd",
	"res://scripts/campaign/five_day_hatch_struggle.gd",
	"res://scripts/campaign/five_day_community_call.gd",
	"res://scripts/campaign/five_day_actor.gd",
	"res://scripts/campaign/five_day_phone_intro.gd",
	"res://scripts/campaign/five_day_alley.gd",
	"res://scripts/campaign/five_day_hospital.gd",
	"res://scripts/campaign/five_day_laundry.gd",
	"res://scripts/campaign/five_day_window.gd",
	"res://scripts/campaign/five_day_interaction.gd",
	"res://scripts/campaign/five_day_pizza.gd",
	"res://scripts/campaign/five_day_repair_tool.gd",
	"res://scripts/campaign/five_day_wound_visuals.gd",
	"res://scripts/campaign/five_day_story_feedback.gd",
	"res://scripts/campaign/five_day_skill_input.gd",
	"res://scripts/campaign/five_day_world.gd",
	"res://scripts/campaign/spiderbot.gd",
]
# The static map, player and phone can be mounted without constructing the
# live five-day world. Both activation and sensor handoff still join STORY.
const HANDSET=[
	"res://scripts/campaign/phone_apps.gd",
	"res://scripts/campaign/phone_camera.gd",
	"res://scripts/campaign/handbook.gd",
]
const FIELD=HANDSET+["res://scripts/campaign/neighborhood_environment.gd"]
# The phone warmup draws icons, not the gallery or marketplace. Likewise
# the lift mirrors and the dinner table are first used by the live chapter.
# Compile these during the home fit and join before reading display cars.
const GALLERY="res://scripts/campaign/arc_gallery.gd"
const SHOWROOM="res://scripts/campaign/arc_showroom.gd"
const HANDSET_PAGES=[GALLERY,"res://scripts/campaign/market_shelf.gd"]
const STREET_ONLY=[
	SHOWROOM,"res://scripts/campaign/return_feast.gd",
	"res://scripts/campaign/lift_silver.gd", "res://scripts/campaign/seventh_landing.gd",
]
const STREET_FINISH=HANDSET_PAGES+STREET_ONLY
# Restoring equipment and clearing abandoned holds do not require the
# neighborhood, its light rigs or its five-day scene controllers.
const FACILITY=SHARED+DEPARTMENTS+HANDSET+[
	GALLERY,
	"res://scripts/campaign/five_day_repair_tool.gd",
	"res://scripts/campaign/five_day_emergency_boards.gd",
	"res://scripts/campaign/spiderbot.gd",
]
# These scripts are attached to the tiny authored scenes in the prop
# batch. A cold script lookup on the media thread waits on the compiler
# lock for the entire current story dependency tree (notably lighting).
# Pin them on the ordered compiler before letting the two jobs overlap.
const MEDIA_TYPES=[
	"res://scripts/campaign/five_day_care_motion_preview.gd",
	"res://scripts/campaign/alarm_beacon.gd",
	"res://scripts/campaign/five_day_face_motion.gd",
	"res://scripts/campaign/five_day_chicken_motion.gd",
]
const ENTRY=SHARED+NEIGHBORHOOD+FIELD+["res://scripts/actor_weapon.gd"]+MEDIA_TYPES
# Reception still binds the chapter and the handset, but never installs
# the residential lift, dining table or physical dealership.
const INTAKE=ENTRY+STORY+DEPARTMENTS+HANDSET_PAGES
const DEPENDENCIES=INTAKE+STREET_ONLY
