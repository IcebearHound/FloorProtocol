shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// A derived next pass preserves the indexed mesh and its original PBR material.
uniform float daylight = 1.0;
uniform vec4 air_horizon : source_color = vec4(0.0);
uniform bool windows_only = false;
uniform float lit_fraction = 0.0;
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
varying vec3 block_position;
void vertex() {
	world_position = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	block_position = VERTEX * vec3(1.0, 0.25, 1.0) + floor(MODEL_MATRIX[3].xyz);
}

// Both urban flat atlases place the glazing in these two rectangles.
// Each 1 m bay has a stable key in the building's own 4 m storey grid.
float window_light(vec2 uv, float d, out vec3 tint) {
	vec2 u = abs(uv.xx - vec2(0.154, 0.420));
	float x = min(u.x, u.y);
	float trim = 1.0 - smoothstep(0.020, 0.023, x);
	trim *= 1.0 - smoothstep(0.042, 0.047, abs(uv.y - 0.185));
	trim *= smoothstep(0.001, 0.004, abs(uv.y - 0.164));
	if (u.y < u.x) { trim *= smoothstep(0.001, 0.003, x); }
	vec3 h = fract(floor(block_position + 0.01) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	vec2 r = fract((h.xx + h.yz) * h.zy);
	tint = r.y < 0.16 ? vec3(0.48, 0.71, 0.87) : vec3(1.0, 0.61, 0.30);
	float lit = step(r.x, lit_fraction) * trim * (0.21 + r.y * 0.35);
	return lit * (1.0 - smoothstep(28.0, 240.0, d));
}
void fragment() {
	if (cutout && texture(alpha_texture,UV*uv_scale.xy+uv_offset.xy).a<0.5) discard;
	float d = length(world_position.xz-CAMERA_POSITION_WORLD.xz);
	float haze = smoothstep(85.0,850.0,d);
	haze = max(haze,smoothstep(650.0,1040.0,length(world_position.xz-map_origin.xz)));
	if (windows_only) { haze = 0.0; }
	// Match the current clear-sky shader below its horizon, including aerial views.
	float elevation = normalize(world_position-CAMERA_POSITION_WORLD).y;
	vec3 horizon = mix(horizon_sunset.rgb,horizon_day.rgb,0.529919);
	vec3 sky = mix(sky_sunset.rgb,sky_day.rgb,0.529919);
	vec3 day_horizon = mix(sky*0.5,horizon,clamp(elevation+1.0,0.0,1.0));
	vec3 night_horizon = vec3(0.012,0.018,0.032);
	ALBEDO = mix(mix(night_horizon,day_horizon,daylight),air_horizon.rgb,air_horizon.a);
	ALPHA = haze;
	if (lit_fraction > 0.0 && d < 240.0) {
		vec3 tint;
		float light = window_light(UV, d, tint);
		ALPHA = mix(haze, 1.0, light);
		ALBEDO = mix(ALBEDO, tint, light / max(0.0001, ALPHA));
	}
}
