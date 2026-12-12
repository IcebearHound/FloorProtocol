shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Two physical glass faces share this material. No screen readback/refraction.
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float smudge(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float grazing = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 5.0);
	float dust = smoothstep(0.45, 0.9, smudge(UV * vec2(13.0, 9.0)));
	ALBEDO = mix(vec3(0.66, 0.79, 0.80), vec3(0.79, 0.77, 0.68), dust * 0.06);
	// Soften near-lamp highlights without whitening the transparent pane.
	ROUGHNESS = 0.28 + dust * 0.035;
	SPECULAR = 0.45;
	METALLIC = 0.0;
	ALPHA = 0.11 + grazing * 0.25 + dust * 0.006;
}
