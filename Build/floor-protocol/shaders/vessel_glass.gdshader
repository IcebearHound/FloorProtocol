shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;

// Clear pitchers need a readable edge under a moving torch, not an opaque
// white cylinder. No screen copy, refraction or self-illumination.
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float lip = edge * edge;
	ALBEDO = vec3(0.12, 0.20, 0.21);
	ROUGHNESS = 0.21;
	SPECULAR = 0.47;
	ALPHA = (FRONT_FACING ? 0.16 : 0.06) + lip * 0.61;
}
