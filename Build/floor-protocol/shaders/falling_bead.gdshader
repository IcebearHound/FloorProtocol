shader_type spatial;
render_mode blend_mix, depth_draw_never;

// A small bead in the kitchen light. No screen texture: no extra copy
// of the whole city just for this highlight on the curved surface.
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = 1.0 - max(0.0, dot(n, VIEW));
	float window_light = smoothstep(0.7, 0.99, dot(n, normalize(vec3(-0.56, 0.45, 0.63))));
	float pool = smoothstep(0.69, 1.0, dot(n, normalize(vec3(0.31, -0.76, 0.57))));
	float gleam = pow(window_light, 4.0) + pool * pool * 0.8;
	ALBEDO = vec3(0.075, 0.162, 0.203);
	ROUGHNESS = 0.09;
	SPECULAR = 0.68;
	EMISSION = vec3(0.52, 0.81, 0.94) * (gleam + 0.21 * rim);
	ALPHA = clamp(0.21 + 0.65 * rim + gleam, 0.0, 1.0);
}
