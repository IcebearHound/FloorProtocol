shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moquette : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 old = texture(stock,UV).rgb;
	// The right side of the source atlas is the original steel plinth.
	float pad = 1. - smoothstep(.674,.686,fract(UV.x));
	vec3 fibre = texture(moquette, vec2(UV.y,-UV.x)*1.46).rgb;
	vec3 dye = fibre * (OUTPUT_IS_SRGB ? 1.57 : 2.77);
	ALBEDO = mix(old,dye,pad);
	ROUGHNESS = mix(.58,.92,pad);
	SPECULAR = mix(.4,.24,pad);
}
