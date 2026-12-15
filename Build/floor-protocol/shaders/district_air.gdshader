shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

// One depth-only sample per optical pixel. Use the viewing camera, not
// player position: someone in the tunnel can still be watching the street.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 horizon : source_color;
uniform vec3 glow_direction;
uniform float density;
uniform float afterglow;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, z) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, z);
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 offset = mat3(INV_VIEW_MATRIX) * (view.xyz / max(view.w, 0.00001));
	float ground = min(CAMERA_POSITION_WORLD.y, CAMERA_POSITION_WORLD.y + offset.y);
	ALBEDO = horizon.rgb;
	ALPHA = 0.0;
	// Skip scattering on the sky, the first twelve metres and below grade.
	float d2 = dot(offset, offset);
	if (z > 0.0 && d2 > 144.0 && ground > -1.7) {
		float d = sqrt(d2);
		float depth = d - 12.0;
		float haze = (1.0 - exp(-depth * density)) * smoothstep(0.0, 26.0, depth);
		float toward = max(dot(offset / d, glow_direction), 0.0);
		ALBEDO += afterglow * vec3(0.86, 0.27, 0.10) * pow(toward, 4.0);
		ALPHA = min(haze, 0.88) * smoothstep(-1.7, 0.0, ground);
	}
}
