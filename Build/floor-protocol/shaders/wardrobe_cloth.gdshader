shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 cloth_color : source_color = vec4(0.3, 0.4, 0.35, 1.0);
void fragment() {
	vec4 original = texture(atlas, UV) * base_color;
	float detail = dot(original.rgb, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(original.rgb, cloth_color.rgb * (0.45 + detail * 0.9), COLOR.r);
	ROUGHNESS = 0.8;
	SPECULAR = 0.24;
	RIM = 0.15;
	RIM_TINT = 0.72;
}
