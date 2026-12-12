extends OmniLight3D
## GL-only approximation of the current shadowless outdoor directional Sun.
## Owns this one positional light; never owns/material-converts any receiver.
const DISTANCE=100000.0
const RANGE_SCALE=16.0
const NAME="GlExteriorSunProxy"
var sun_ref: WeakRef
var map_ref: WeakRef
var interior_layer=0
var previous_sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY

static func install(map: Node3D,layer: int):
	if RenderingServer.get_current_rendering_method()!="gl_compatibility": return
	var sun=map.get_node_or_null("Sun") as DirectionalLight3D
	if not sun:
		push_error("GL exterior Sun proxy requires the real DirectionalLight3D Sun")
		return
	if sun.has_node(NAME): return
	if ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false) or sun.sky_mode!=DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY:
		push_error("GL exterior Sun proxy only supports this map's nonphysical Sun with Light and Sky mode")
		return
	var proxy=load("res://scripts/campaign/gl_exterior_sun_proxy.gd").new()
	proxy.name=NAME; proxy.light_energy=0.0
	proxy.sun_ref=weakref(sun); proxy.map_ref=weakref(map)
	proxy.interior_layer=layer; proxy.previous_sky_mode=sun.sky_mode
	sun.add_child(proxy)

func _enter_tree():
	sync_before_draw()
	RenderingServer.frame_pre_draw.connect(sync_before_draw)

func _exit_tree():
	if RenderingServer.frame_pre_draw.is_connected(sync_before_draw): RenderingServer.frame_pre_draw.disconnect(sync_before_draw)
	var sun=sun_ref.get_ref() if sun_ref else null
	if is_instance_valid(sun) and sun.sky_mode==DirectionalLight3D.SKY_MODE_SKY_ONLY: sun.sky_mode=previous_sky_mode

func sync_before_draw():
	var sun=sun_ref.get_ref() if sun_ref else null
	var map=map_ref.get_ref() if map_ref else null
	if not is_instance_valid(sun) or not is_instance_valid(map):
		hide(); return
	# Shadow quality belongs to game.apply_neighborhood_graphics. Never force
	# the real Sun shadowless: native directional light owns shadowed draws.
	if sun.shadow_enabled or ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false):
		hide()
		if sun.sky_mode==DirectionalLight3D.SKY_MODE_SKY_ONLY: sun.sky_mode=previous_sky_mode
		return
	# frame_pre_draw also runs before force_draw. This covers the existing QA's
	# direct Sun energy/rotation/color writes even when chapter processing stops.
	if sun.sky_mode!=DirectionalLight3D.SKY_MODE_SKY_ONLY: sun.sky_mode=DirectionalLight3D.SKY_MODE_SKY_ONLY
	var next_position=map.global_position+sun.global_basis.z.normalized()*DISTANCE
	if global_position!=next_position: global_position=next_position
	var next_mask=sun.light_cull_mask & ~interior_layer
	if light_cull_mask!=next_mask: light_cull_mask=next_mask
	# Native GLES3 uses (1-(d/r)^4)^2 * d^-decay. Preserve irradiance at
	# the map anchor with decay=0; residual spatial variation is disclosed.
	var anchor_falloff=pow(1.0-pow(1.0/RANGE_SCALE,4.0),2.0)
	var next_energy=sun.light_energy/anchor_falloff
	if light_energy!=next_energy: light_energy=next_energy
	if light_color!=sun.light_color: light_color=sun.light_color
	if light_negative!=sun.light_negative: light_negative=sun.light_negative
	if light_indirect_energy!=sun.light_indirect_energy: light_indirect_energy=sun.light_indirect_energy
	# GLES3 scales Omni specular by 2, while directional specular is unscaled.
	var next_specular=sun.light_specular*.5
	if light_specular!=next_specular: light_specular=next_specular
	# Match native directional size_A=1-cos(angle) at the anchor using the
	# Omni formula 1-1/sqrt(1+(size/distance)^2).
	var next_size=DISTANCE*tan(deg_to_rad(sun.light_angular_distance))
	if light_size!=next_size: light_size=next_size
	if omni_range!=DISTANCE*RANGE_SCALE: omni_range=DISTANCE*RANGE_SCALE
	if omni_attenuation!=0.0: omni_attenuation=0.0
	if shadow_enabled: shadow_enabled=false
	if distance_fade_enabled: distance_fade_enabled=false
	if light_bake_mode!=Light3D.BAKE_DISABLED: light_bake_mode=Light3D.BAKE_DISABLED
	if light_volumetric_fog_energy!=0.0: light_volumetric_fog_energy=0.0
	var next_visible=sun.is_visible_in_tree() and not is_zero_approx(sun.light_energy)
	if visible!=next_visible: visible=next_visible
