extends RefCounted
## Presentation-only presets. Keep gameplay, camera feeds and UI resolution intact.
const NAMES = ["低", "中", "高"]
const DESCRIPTIONS = ["优先流畅 · 精简远景城市，保留手电阴影", "均衡表现 · 原生清晰度与柔和接触阴影", "细腻光影 · 更平滑的边缘与间接光层次"]
const DIELECTRICS = ["Dark_Wood", "Medium_Wood", "Fabric_3", "Fabric_5", "Fabric_6"]
const STREET_AIR_PRIORITY = -80

static func first_tier() -> int:
	if RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return 0
	return 1

# Forward+ precompiles pipelines for the project's sample count. A second
# sample count can force the first live CCTV frame to compile the whole
# street synchronously. Use the sensors' single sample on every 3D pass.
# Only the spatial resolution and screen filter change between tiers.
static func viewport(view: Viewport, level: int):
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	view.scaling_3d_scale = [.8, 1., 1.125][level] if forward else (.8 if level == 0 else 1.)
	view.msaa_3d = Viewport.MSAA_DISABLED if forward else [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	var edge_filter := Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_SMAA
	view.screen_space_aa = edge_filter if forward else Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X][level]
	view.positional_shadow_atlas_size = [1024, 2048, 4096][level]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)
	var shadow_filter = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level]
	RenderingServer.directional_soft_shadow_filter_set_quality(shadow_filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(shadow_filter)

# Close-ups have an independent transparent or composited image. Keep
# their silhouette clean without changing sample count or scaling 2D text.
static func closeup(view: SubViewport, samples: Viewport.MSAA, live_hands: bool = false):
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		view.msaa_3d = samples
		return
	view.msaa_3d = Viewport.MSAA_DISABLED
	if live_hands:
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	else:
		view.scaling_3d_scale = 1.5 if samples == Viewport.MSAA_4X else 1.25

static func environment(env: Environment, level: int):
	if not env: return
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	if not env.has_meta("quality_volumetric_source"):
		env.set_meta("quality_volumetric_source", env.volumetric_fog_enabled)
	env.ssao_enabled = forward and level > 0
	env.ssao_radius = .45 if level == 1 else .60
	env.ssao_intensity = .85 if level == 1 else 1.1
	env.ssao_light_affect = .08
	env.ssao_detail = .5
	env.ssil_enabled = forward and level == 2
	env.ssil_radius = 2.0
	env.ssil_intensity = .45
	env.ssil_sharpness = .8
	env.glow_enabled = forward and level > 0
	env.glow_intensity = .22 if level == 1 else .35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.6
	env.volumetric_fog_enabled = forward and level == 2 and bool(env.get_meta("quality_volumetric_source"))
	if env.get_meta("district_lighting",false):
		# Keep short creases under feet, chair legs and countertop objects
		# even on a directly lit surface. Avoid a broad dark halo on walls.
		env.ssao_radius = .35 if level == 1 else .44
		env.ssao_intensity = 1.32 if level == 1 else 1.48
		env.ssao_detail = .78
		env.ssao_light_affect = .32
	if env.get_meta("menu_lighting",false):
		# Small props need tight contact shading; broad AO muddies the wall joints.
		env.ssao_radius = .30 if level == 1 else .42
		env.ssao_intensity = .75 if level == 1 else .95
		env.ssao_light_affect = .02
		env.ssil_radius = 1.2
		env.ssil_intensity = .28
		env.glow_intensity = .18 if level == 1 else .24
		env.glow_hdr_threshold = 1.8

static func material(mat: Material, level: int, seen: Dictionary):
	if not mat or seen.has(mat): return
	seen[mat] = true
	if mat is StandardMaterial3D:
		# These imported leaf cards are opaque cutouts. Alpha prepass used to
		# draw their dark fringes over the atmospheric perspective a second time.
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			if (mat.resource_name.begins_with("Tree") or mat.resource_name in ["Branches", "fence"]) and mat.albedo_texture and mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = .38
			elif mat.resource_name in ["MI_Glass", "MI_StreetDecals"] and mat.next_pass:
				# These belong to the distant city, behind street air, unlike
				# the transparent doors and windows in the playable district.
				mat.render_priority = STREET_AIR_PRIORITY - 1
		# Correct known wood/fabric imports, preserving actual metal and pixel art.
		if mat.resource_name in DIELECTRICS:
			mat.metallic = 0.0
			mat.roughness = .82 if "Wood" in mat.resource_name else .94
		if mat.albedo_texture and mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/"):
			if mat.resource_name.begins_with("Tree") or mat.resource_name in ["Branches", "Grass"]:
				mat.metallic = 0.
				mat.metallic_specular = .14
				if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		if not mat.has_meta("quality_source_filter"):
			mat.set_meta("quality_source_filter", mat.texture_filter)
		var original: int = mat.get_meta("quality_source_filter")
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if level > 0 and original == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS else original
	material(mat.next_pass, level, seen)

static func scene(owner: Node, level: int):
	var seen := {}
	for node in owner.find_children("*", "WorldEnvironment", true, false): environment(node.environment, level)
	for node in owner.find_children("*", "Camera3D", true, false): environment(node.environment, level)
	for node in owner.find_children("*", "GeometryInstance3D", true, false):
		material(node.material_override, level, seen)
		material(node.material_overlay, level, seen)
		if node is MeshInstance3D and node.mesh:
			for surface in node.mesh.get_surface_count(): material(node.get_active_material(surface), level, seen)
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			for surface in node.multimesh.mesh.get_surface_count(): material(node.multimesh.mesh.surface_get_material(surface), level, seen)
