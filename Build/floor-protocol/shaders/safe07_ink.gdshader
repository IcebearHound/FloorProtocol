shader_type spatial;
render_mode unshaded, shadows_disabled;

// The white part of each die is ink, not a white rectangle. Black paper,
// stamped cotton and bright glass all use the same punched numerals.
uniform sampler2D dies : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 ink : source_color = vec4(1.0);

void fragment() {
	float coverage = texture(dies, UV).r;
	ALBEDO = ink.rgb;
	ALPHA = smoothstep(0.045, 0.94, coverage) * ink.a;
}
