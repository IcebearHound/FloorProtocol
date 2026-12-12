shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// A derived next pass preserves the indexed mesh and its original PBR material.
uniform float daylight = 1.0;
uniform vec3 map_origin = vec3(0.0);
uniform sampler2D alpha_texture : source_color, filter_linear_mipmap_anisotropic;
uniform bool cutout = false;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform vec4 horizon_day : source_color = vec4(0.60,0.71,0.79,1.0);
uniform vec4 horizon_sunset : source_color = vec4(0.43,0.52,0.63,1.0);
uniform vec4 sky_day : source_color = vec4(0.19,0.38,0.60,1.0);
uniform vec4 sky_sunset : source_color = vec4(0.13,0.24,0.40,1.0);
varying vec3 world_position;
void vertex() { world_position = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	if (cutout && texture(alpha_texture,UV*uv_scale.xy+uv_offset.xy).a<0.5) discard;
	float d = length(world_position.xz-CAMERA_POSITION_WORLD.xz);
	float haze = smoothstep(85.0,850.0,d);
	haze = max(haze,smoothstep(650.0,1040.0,length(world_position.xz-map_origin.xz)));
	// Match the current clear-sky shader below its horizon, including aerial views.
	float elevation = normalize(world_position-CAMERA_POSITION_WORLD).y;
	vec3 horizon = mix(horizon_sunset.rgb,horizon_day.rgb,0.529919);
	vec3 sky = mix(sky_sunset.rgb,sky_day.rgb,0.529919);
	vec3 day_horizon = mix(sky*0.5,horizon,clamp(elevation+1.0,0.0,1.0));
	vec3 night_horizon = vec3(0.012,0.018,0.032);
	ALBEDO = mix(night_horizon,day_horizon,daylight);
	ALPHA = haze;
}
