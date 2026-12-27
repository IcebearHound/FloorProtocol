shader_type spatial;
render_mode cull_back, specular_disabled, diffuse_lambert;
// Black carbon is much darker than the milky coating on the backing.
// Bias only the writing surface, not the brass or its normal maps.
uniform sampler2D page : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
void fragment(){
	vec3 printed=texture(page,UV,-0.67).rgb;
	vec3 pigment=pow(max(printed,vec3(0.0)),vec3(1.44));
	ALBEDO=pigment*0.57;
	ROUGHNESS=0.96;
	EMISSION=pigment*0.38;
}
