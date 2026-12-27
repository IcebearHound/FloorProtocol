shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Single sheet: COLOR.r stores the crease shadow, .g the exposed reverse.
// The tissue catches the overhead light even when seen from underneath.
uniform sampler2D stock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 print_side = texture(stock, UV).rgb;
	vec3 back = vec3(1.0, .79, .52) * (.82 + .18 * print_side.r);
	vec3 paper = mix(print_side, back, COLOR.g) * COLOR.r;
	ALBEDO = paper;
	ROUGHNESS = .87;
	SPECULAR = .2;
	EMISSION = paper * .19;
}
