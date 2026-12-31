extends RefCounted
## Shared ordered layout work. A direct load passes no slicing owner.
static func layout_steps(map: Node3D,loading=null,ticket: int=0,retained_navigation: NavigationMesh=null) -> Array:
	return [
		preload("res://scripts/campaign/compound_gate_collision.gd").apply.bind(map),
		preload("res://scripts/campaign/community_scene.gd").apply.bind(map),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"shared_home_prepare",preload("res://scripts/campaign/shared_home.gd").prepare.bind(map)),
		preload("res://scripts/campaign/huaiyin_water_facilities.gd").apply.bind(map,retained_navigation),
		preload("res://scripts/campaign/huaiyin_parcel_scale.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_hospital.gd").apply.bind(map,loading,ticket),
		preload("res://scripts/campaign/huaiyin_hospital.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_parcel_layout.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_parcel_layout.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_sewer_layout.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_sewer_layout.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_pond.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_pond.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_landscape.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_landscape.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_bus_stop.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_bus_stop.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_pizza_layout.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_pizza_layout.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_metro_layout.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_metro_layout.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_apartment.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_apartment.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_doors.gd").apply.bind(map),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_device_fittings_apply",preload("res://scripts/campaign/huaiyin_device_fittings.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_home_furniture_apply",preload("res://scripts/campaign/huaiyin_home_furniture.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_home_props_apply",preload("res://scripts/campaign/huaiyin_home_props.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_shop_finish_apply",preload("res://scripts/campaign/huaiyin_shop_finish.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_grass_apply",preload("res://scripts/campaign/huaiyin_grass.gd").apply.bind(map)),
		preload("res://scripts/campaign/huaiyin_courtyard.gd").apply.bind(map,loading,ticket),
		preload("res://scripts/campaign/huaiyin_courtyard.gd").prepare_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_street_grades.gd").apply.bind(map),
		preload("res://scripts/campaign/bathroom_refinement.gd").apply.bind(map),
		preload("res://scripts/campaign/psx_case.gd").apply.bind(map),
		preload("res://scripts/campaign/door_interactions.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_sewer_layout.gd").connect_navigation.bind(map),
		preload("res://scripts/campaign/huaiyin_pizza_layout.gd").connect_navigation.bind(map),
		preload("res://scripts/campaign/security_booth_door.gd").connect_navigation.bind(map),
		preload("res://scripts/campaign/clinic_navigation.gd").connect_navigation.bind(map),
	]
static func apply_layout(map: Node3D):
	preload("res://scripts/campaign/psx_case.gd").refresh_typography(map)
	if map.has_meta("prepared_runtime_layout"):
		preload("res://scripts/campaign/huaiyin_manhole_paint.gd").apply(map)
		return
	if not map.has_node("Buildings/HouseA"):
		preload("res://scripts/campaign/door_interactions.gd").apply(map)
		map.set_meta("prepared_runtime_layout",true)
		return
	for step in layout_steps(map): step.call()
	preload("res://scripts/campaign/native_cabinet_layout.gd").apply(map)
	preload("res://scripts/campaign/huaiyin_manhole_paint.gd").apply(map)
	map.set_meta("prepared_runtime_layout",true)
static func render_steps(map: Node3D) -> Array:
	return [
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_passages_apply",preload("res://scripts/campaign/huaiyin_passages.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_windows_apply",preload("res://scripts/campaign/huaiyin_windows.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"interior_surface_stability_apply",preload("res://scripts/campaign/interior_surface_stability.gd").apply.bind(map)),
		preload("res://scripts/campaign/shared_home.gd").decorate_second_home.bind(map),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_streetlights_apply",preload("res://scripts/campaign/huaiyin_streetlights.gd").apply.bind(map)),
		preload("res://scripts/campaign/huaiyin_render_budget.gd").apply.bind(map),
		preload("res://scripts/campaign/huaiyin_render_budget.gd").retire_base_occluders.bind(map),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"huaiyin_render_budget_ground_occlusion",preload("res://scripts/campaign/huaiyin_render_budget.gd").ground_occlusion.bind(map)),
		preload("res://scripts/campaign/huaiyin_render_budget.gd").select_spatial_batches.bind(map),
		preload("res://scripts/campaign/huaiyin_render_budget.gd").apply_tree_lods.bind(map),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"foliage_stability_apply",preload("res://scripts/campaign/foliage_stability.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"apartment_render_batches_apply",preload("res://scripts/campaign/apartment_render_batches.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"current_geometry_occlusion_apply",preload("res://scripts/campaign/current_geometry_occlusion.gd").apply.bind(map)),
		preload("res://scripts/campaign/offline_preparation.gd").run.bind(map,"apartment_surface_batches_apply",preload("res://scripts/campaign/apartment_surface_batches.gd").apply.bind(map)),
		preload("res://scripts/campaign/huaiyin_render_budget.gd").preserve_tunnel_ends.bind(map),
		preload("res://scripts/campaign/huaiyin_material_space.gd").bind.bind(map),
		restore_fuel_monitor_glass.bind(map),
	]
static func restore_fuel_monitor_glass(map: Node3D):
	# Match only the hanging monitor. The outdoor price sign and the
	# disconnected intercom belong to different props.
	var display=map.get_node_or_null("Buildings/B02/Management_008") as MeshInstance3D
	if display==null or display.material_override!=null or display.mesh==null or display.mesh.get_surface_count()!=3: return
	var screen=display.get_active_material(2)
	var bezel=display.get_active_material(1) as BaseMaterial3D
	if screen==null or screen.resource_name!="Emissor_Verde" or bezel==null or bezel.albedo_texture==null: return
	if bezel.albedo_texture.resource_path!="res://huaiyin_v6/assets/gas/Management.png": return
	var glass=ShaderMaterial.new()
	glass.resource_name="B02 idle monitor glass"
	glass.shader=preload("res://shaders/fuel_counter_screen_glass.gdshader")
	glass.set_shader_parameter("management_atlas",bezel.albedo_texture)
	glass.set_shader_parameter("glass_roughness",bezel.roughness)
	display.set_surface_override_material(2,glass)

static func apply_render(map: Node3D):
	# Prepared packages already contain their lettering, not the live overlays.
	preload("res://scripts/campaign/courtyard_rail.gd").install(map)
	preload("res://scripts/campaign/scene_wayfinding.gd").street(map)
	if map.has_meta("prepared_runtime_render"): return
	for step in render_steps(map): step.call()
	map.set_meta("prepared_runtime_render",true)
