shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// Keep the grain of a large surface. A small pool of reflected lamplight
// travels with the pointer; a keyboard selection still shows the full rim.
uniform vec2 cursor_uv = vec2(-1.0);

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - facing, 4.0);
	vec2 delta = (SCREEN_UV - cursor_uv) * VIEWPORT_SIZE / VIEWPORT_SIZE.y;
	float pool = cursor_uv.x < 0.0 ? 1.0 : exp(-dot(delta, delta) * 68.0);
	ALBEDO = vec3(0.86, 0.49, 0.22);
	ALPHA = pool * (0.011 + rim * 0.20);
}
