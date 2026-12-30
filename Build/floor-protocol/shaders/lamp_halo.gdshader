shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// One batch, viewed from every lens. Keep depth testing: a lamp behind a
// wall must never leave a floating flare on the player's side of it.
uniform float strength;
varying float fade;
void vertex() {
	vec3 center = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	float d = length(center);
	float size = length(MODEL_MATRIX[0].xyz);
	fade = smoothstep(0.55, 1.75, d) * (1.0 - smoothstep(48.0, 105.0, d));
	center.z += min(0.24, d * 0.05);
	POSITION = PROJECTION_MATRIX * vec4(center + VERTEX * size, 1.0);
	if (fade <= 0.0) POSITION = vec4(-2.0, -2.0, 0.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float light = (exp(-r * 4.1) - 0.017) + 1.65 * exp(-r * 15.0);
	ALBEDO = vec3(1.0, 0.52, 0.19);
	// Compatibility blends into the LDR target, without Forward+ glow.
	ALPHA = max(0.0, light) * fade * strength * (OUTPUT_IS_SRGB ? 1.65 : 1.0);
}
