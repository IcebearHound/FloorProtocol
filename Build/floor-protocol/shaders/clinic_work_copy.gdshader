shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D forms : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool prescription;

void fragment() {
	// Quad +Z faces the queue. Read left to right from the other
	// side; only a faint reversed impression shows through the stock.
	vec4 crop = prescription ? vec4(.505, .445, .491, .55) : vec4(.004, .005, .991, .429);
	vec2 at = crop.xy + vec2(1. - UV.x, UV.y) * crop.zw;
	vec3 ink = texture(forms, at).rgb;
	vec3 fibre = prescription ? vec3(.93, .685, .67) : vec3(.72, .84, .91);
	if (!OUTPUT_IS_SRGB) fibre *= fibre;
	ALBEDO = FRONT_FACING ? mix(fibre, ink, .18) : ink;
	ROUGHNESS = .87;
}
