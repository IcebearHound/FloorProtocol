shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float ripple = sin(UV.x * 39.0 + TIME * .7) * sin(UV.y * 43.0 - TIME * .45);
	float shape = 1.0 - smoothstep(.53, 1.0, length(edge) + sin(UV.y * 33.0) * .08 + sin(UV.x * 41.0) * .06);
	ALBEDO = vec3(.052, .059, .046) + ripple * .004;
	ROUGHNESS = .19;
	METALLIC = .42;
	NORMAL_MAP = vec3(.5 + ripple * .016, .5 + sin(UV.x * 65.0 + TIME) * .012, 1.0);
	ALPHA = shape * .69;
}
