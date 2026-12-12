shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 glass_tint : source_color = vec4(0.66, 0.78, 0.79, 1.0);
uniform float weathering : hint_range(0.0, 1.0) = 0.25;
uniform float opacity : hint_range(0.0, 1.0) = 0.145;
uniform bool single_surface = false;

// Existing pane geometry and UVs; no screen texture, refraction or extra camera.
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
	// Most imported panes already have opposing physical faces. Shade only
	// the visible face; hospital quads explicitly opt into both directions.
	if (!FRONT_FACING && !single_surface) discard;
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	float grazing = pow(1.0 - abs(dot(n, normalize(VIEW))), 5.0);
	float dust = smoothstep(0.40, 0.92, smudge(UV * 19.0));
	float streak = smoothstep(0.58, 0.88, smudge(UV * vec2(47.0, 3.0)));
	float dirt = weathering * (dust * 0.65 + streak * 0.35);
	ALBEDO = mix(glass_tint.rgb, vec3(0.52, 0.49, 0.40), dirt * 0.45);
	ROUGHNESS = 0.14 + dirt * 0.30;
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = opacity + grazing * 0.36 + dirt * 0.24;
}
