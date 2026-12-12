shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = vec3(0.82, 0.65, 0.33);
	ALPHA = 0.025 + rim * 0.26;
}
