extends RefCounted
## Presentation-only presets. Keep gameplay, camera feeds and UI resolution intact.
const NAMES = ["低", "中", "高"]
const DESCRIPTIONS = ["优先流畅 · 精简远景城市，保留手电阴影", "均衡表现 · 原生清晰度与柔和接触阴影", "细腻光影 · 更平滑的边缘与间接光层次"]
const DIELECTRICS = ["Dark_Wood", "Medium_Wood", "Fabric_3", "Fabric_5", "Fabric_6"]
const STREET_AIR_PRIORITY = -80
const THERMAL_PROXIES = &"phone_thermal_proxies"

# The temporal reconstruction choice is independent of scene quality. Keep
# it even on a Compatibility launch, without touching that renderer's scale.
class Fsr2:
	const MODES = ["原生分辨率", "FSR 2.2 原生抗锯齿", "FSR 2.2 质量", "FSR 2.2 平衡", "FSR 2.2 性能"]
	const SCALES = [1., 1., 1. / 1.5, 1. / 1.7, .5]
	const QUALITY = 2
	var mode := QUALITY
	var sharpness := .5

	func read(config: ConfigFile):
		var saved = config.get_value("graphics", "fsr2_mode", QUALITY)
		mode = saved if saved is int and saved >= 0 and saved < MODES.size() else QUALITY
		var strength = config.get_value("graphics", "fsr2_sharpness", .5)
		sharpness = clampf(strength, 0., 1.) if (strength is float or strength is int) and is_finite(strength) else .5

	func write(config: ConfigFile):
		config.set_value("graphics", "fsr2_mode", mode)
		config.set_value("graphics", "fsr2_sharpness", sharpness)

	func apply_sharpness(view: Viewport):
		# Godot converts this back to 1 - sharpness / 2 for FSR2's RCAS.
		view.fsr_sharpness = 2. * (1. - sharpness)

	static func warm_up(parent: Node):
		if RenderingServer.get_current_rendering_method() != "forward_plus" or not RenderingServer.get_rendering_device() or not RenderingServer.render_loop_enabled:
			return
		# The first temporal draw enables motion-vector variants for every
		# loaded material. Request them before the room and street arrive,
		# even if the player's main viewport starts in native mode.
		var view := SubViewport.new()
		view.size = Vector2i(192, 120)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		view.scaling_3d_scale = SCALES[QUALITY]
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		var camera := Camera3D.new()
		camera.cull_mask = 0
		# Even a low preset can later enable SSAO. Request the extra depth
		# format here, not on the first medium frame after the street is built.
		camera.environment = Environment.new()
		camera.environment.ssao_enabled = true
		view.add_child(camera)
		parent.add_child(view)
		RenderingServer.frame_post_draw.connect(view.queue_free, CONNECT_ONE_SHOT)

static func first_tier() -> int:
	if RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return 0
	return 1

# Only store departures from a preset. Separate AA keys keep a fallback
# launch from overwriting the player's Forward+ preference.
const SCALES = [60., 67., 75., 80., 85., 90., 95., 100., 105., 110., 112.5, 115., 120., 125., 150.]
const PRESETS = {
	"scale": [80., 100., 112.5], "gl_scale": [80., 100., 100.],
	"upscale": [0, 0, 0], "aa": [1, 2, 2], "msaa": [0, 1, 2], "filter": [0, 2, 3],
	"lod": [1, 1, 1], "atlas": [0, 1, 2], "softness": [0, 1, 2],
	"ao": [0, 1, 2], "indirect": [0, 0, 1], "glow": [0, 1, 2], "fog": [0, 0, 1]
}
const COUNTS = {"upscale":4, "aa":3, "msaa":3, "filter":5, "lod":3, "atlas":3, "softness":4,
	"ao":3, "indirect":2, "glow":3, "fog":2}

static func value(level: int, edits: Dictionary, key: String):
	return edits.get(key, PRESETS[key][level])

static func edit(level: int, edits: Dictionary, key: String, setting):
	var original = PRESETS[key][level]
	if key in COUNTS:
		if not setting is int or setting < 0 or setting >= COUNTS[key]: return
	elif not (setting is float or setting is int) or not SCALES.has(float(setting)):
		return
	if original == setting: edits.erase(key)
	else: edits[key] = setting

static func read(config: ConfigFile, level: int) -> Dictionary:
	var edits := {}
	for key in PRESETS:
		if config.has_section_key("detail", key):
			edit(level, edits, key, config.get_value("detail", key))
	return edits

# Shadow filters are global. A second viewport only needs its own atlas;
# the Forward+ renderer retains pipelines for genuine kernel changes.
static var forward_shadow_filter := -1

# Keep Forward+ on the single sample used by CCTV. Switching MSAA on
# the street can otherwise stall the first live camera frame.
static func resolution(view: Viewport, level: int, edits: Dictionary, fsr2: Fsr2):
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var temporal := forward and fsr2 != null and fsr2.mode > 0 and RenderingServer.get_rendering_device() != null
	view.msaa_3d = Viewport.MSAA_DISABLED if forward else [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][value(level, edits, "msaa")]
	view.use_taa = false
	# Leave supersampling before enabling FSR, and leave FSR before
	# restoring any scale above 100%. Both setters reconfigure the viewport.
	if temporal:
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		view.scaling_3d_scale = Fsr2.SCALES[fsr2.mode]
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		fsr2.apply_sharpness(view)
	else:
		var scale: float = value(level, edits, "scale" if forward else "gl_scale") * .01
		var upscale: int = value(level, edits, "upscale") if forward and scale < 1. else 0
		if not upscale: view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = scale
		if upscale:
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			view.fsr_sharpness = [0., 1.3, .6, .1][upscale]
		view.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA][value(level, edits, "aa")] if forward else Viewport.SCREEN_SPACE_AA_DISABLED

static func viewport(view: Viewport, level: int, edits: Dictionary = {}, fsr2: Fsr2 = null):
	resolution(view, level, edits, fsr2)
	view.mesh_lod_threshold = [2., 1., .5][value(level, edits, "lod")]
	view.anisotropic_filtering_level = value(level, edits, "filter")
	var atlas: int = [1024, 2048, 4096][value(level, edits, "atlas")]
	view.positional_shadow_atlas_size = atlas
	RenderingServer.directional_shadow_atlas_set_size(atlas, true)
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var shadow_filter = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][value(level, edits, "softness")]
	if not forward or forward_shadow_filter != shadow_filter:
		RenderingServer.directional_soft_shadow_filter_set_quality(shadow_filter)
		RenderingServer.positional_soft_shadow_filter_set_quality(shadow_filter)
		if forward: forward_shadow_filter = shadow_filter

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

static func environment(env: Environment, level: int, edits: Dictionary = {}):
	if not env: return
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	var ao: int = value(level, edits, "ao")
	var glow: int = value(level, edits, "glow")
	if not env.has_meta("quality_volumetric_source"):
		env.set_meta("quality_volumetric_source", env.volumetric_fog_enabled)
	# The Environment setters submit a whole block to the renderer, even
	# on identical values. Resolve the authored profile before setting it.
	var district := bool(env.get_meta("district_lighting", false))
	var menu := bool(env.get_meta("menu_lighting", false))
	var radius := .45 if ao == 1 else .60
	var intensity := .85 if ao == 1 else 1.1
	var affect := .08
	var detail := .5
	var bloom := .22 if glow == 1 else .35
	if district:
		# Short creases under feet and on worktops, no broad halo on walls.
		radius = .35 if ao == 1 else .44
		intensity = 1.32 if ao == 1 else 1.48
		detail = .78
		affect = .32
	if menu:
		# Small props need tighter contact shading around their edges.
		radius = .30 if ao == 1 else .42
		intensity = .75 if ao == 1 else .95
		affect = .02
		bloom = .18 if glow == 1 else .24
	var ssao := forward and ao > 0
	var ssil: bool = forward and value(level, edits, "indirect") == 1
	var glow_on := forward and glow > 0
	var fog: bool = forward and value(level, edits, "fog") == 1 and bool(env.get_meta("quality_volumetric_source"))
	var ssil_radius := 1.2 if menu else 2.
	var ssil_intensity := .28 if menu else .45
	var threshold := 1.8 if menu else 1.6
	if env.get_meta("passenger_view",false):
		# Reapplying a preset while paused must not add an indirect pass
		# on the full-screen second camera or change the authored grade.
		ssil = false
		radius = .49
		intensity = 1.17
		detail = .57
		affect = .18
		threshold = 1.76
		bloom = .24
	elif district or env.get_meta("service_lighting",false):
		# Glow extraction happens after exposure. Keep the cutoff in scene
		# units: a white wall must not start glowing under the AgX shoulder.
		threshold *= env.tonemap_exposure
		bloom /= env.tonemap_exposure
	if env.ssao_enabled != ssao: env.ssao_enabled = ssao
	if not is_equal_approx(env.ssao_radius, radius): env.ssao_radius = radius
	if not is_equal_approx(env.ssao_intensity, intensity): env.ssao_intensity = intensity
	if not is_equal_approx(env.ssao_light_affect, affect): env.ssao_light_affect = affect
	if not is_equal_approx(env.ssao_detail, detail): env.ssao_detail = detail
	if env.ssil_enabled != ssil: env.ssil_enabled = ssil
	if not is_equal_approx(env.ssil_radius, ssil_radius): env.ssil_radius = ssil_radius
	if not is_equal_approx(env.ssil_intensity, ssil_intensity): env.ssil_intensity = ssil_intensity
	if not is_equal_approx(env.ssil_sharpness, .8): env.ssil_sharpness = .8
	if env.glow_enabled != glow_on: env.glow_enabled = glow_on
	if not is_equal_approx(env.glow_intensity, bloom): env.glow_intensity = bloom
	if not is_zero_approx(env.glow_bloom): env.glow_bloom = 0.
	if not is_equal_approx(env.glow_hdr_threshold, threshold): env.glow_hdr_threshold = threshold
	if env.volumetric_fog_enabled != fog: env.volumetric_fog_enabled = fog

# Count actual edits, not visits. A batch containing only shared or already
# prepared materials must not wake the offscreen surface camera.
static func material(mat: Material, level: int, seen: Dictionary) -> int:
	if not mat: return 0
	var id := mat.get_instance_id()
	if seen.has(id): return 0
	seen[id] = true
	var changed := 0
	if mat is StandardMaterial3D:
		# These imported leaf cards are opaque cutouts. Alpha prepass used to
		# draw their dark fringes over the atmospheric perspective a second time.
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			if (mat.resource_name.begins_with("Tree") or mat.resource_name in ["Branches", "fence"]) and mat.albedo_texture and mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = .38
				changed = 1
			elif mat.resource_name in ["MI_Glass", "MI_StreetDecals"] and mat.next_pass:
				# These belong to the distant city, behind street air, unlike
				# the transparent doors and windows in the playable district.
				if mat.render_priority != STREET_AIR_PRIORITY - 1:
					mat.render_priority = STREET_AIR_PRIORITY - 1
					changed = 1
		# Correct known wood/fabric imports, preserving actual metal and pixel art.
		if mat.resource_name in DIELECTRICS:
			var roughness := .82 if "Wood" in mat.resource_name else .94
			if mat.metallic != 0.0:
				mat.metallic = 0.0
				changed = 1
			if not is_equal_approx(mat.roughness, roughness):
				mat.roughness = roughness
				changed = 1
		if mat.albedo_texture and mat.albedo_texture.resource_path.begins_with("res://huaiyin_v6/assets/"):
			if mat.resource_name.begins_with("Tree") or mat.resource_name in ["Branches", "Grass"]:
				if mat.metallic != 0.:
					mat.metallic = 0.
					changed = 1
				if not is_equal_approx(mat.metallic_specular, .14):
					mat.metallic_specular = .14
					changed = 1
				if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and mat.diffuse_mode != BaseMaterial3D.DIFFUSE_LAMBERT_WRAP:
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
					changed = 1
		var original: int = mat.get_meta(&"quality_source_filter", -1)
		if original < 0:
			original = mat.texture_filter
			mat.set_meta(&"quality_source_filter", original)
		# Balanced and Quality normally select the same sampler. Setting it
		# even to itself queues a shader update on every StandardMaterial3D.
		var desired: int = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if level > 0 and original == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS else original
		if mat.texture_filter != desired:
			mat.texture_filter = desired
			changed = 1
	if mat.next_pass: changed += material(mat.next_pass, level, seen)
	return changed

static func geometry(node: GeometryInstance3D, filtering: int, seen: Dictionary) -> int:
	var changed := 0
	var replacement := node.material_override
	if replacement: changed += material(replacement, filtering, seen)
	if node.material_overlay: changed += material(node.material_overlay, filtering, seen)
	# MeshInstance3D.get_active_material returns the same override for
	# every surface. MultiMesh, in contrast, exposes the underlying mesh.
	if node is MeshInstance3D and not replacement and node.mesh:
		for surface in node.mesh.get_surface_count(): changed += material(node.get_active_material(surface), filtering, seen)
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		var mesh: Mesh = node.multimesh.mesh
		for surface in mesh.get_surface_count(): changed += material(mesh.surface_get_material(surface), filtering, seen)
	return changed

static func scene(owner: Node, level: int, edits: Dictionary = {}):
	var filtering: int = value(level, edits, "filter")
	var seen := {}
	# The live map includes objects added after the deferred pass. Take
	# one complete snapshot (including internal nodes) rather than three.
	for node in owner.find_children("*", "", true, false):
		if node is WorldEnvironment or node is Camera3D:
			environment(node.environment, level, edits)
		elif node is GeometryInstance3D:
			geometry(node, filtering, seen)
