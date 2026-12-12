shader_type spatial;
uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_tiling = vec2(1.0);
uniform float max_w_angle = 0.0;
void vertex() {
	// Max uses a bottom-left UV origin. Keep the model UVs unmodified.
	vec2 p = (vec2(UV.x, 1.0-UV.y)-vec2(0.5))*uv_tiling;
	float a = radians(max_w_angle);
	p = vec2(cos(a)*p.x-sin(a)*p.y, sin(a)*p.x+cos(a)*p.y)+vec2(0.5);
	UV = vec2(p.x,1.0-p.y);
}
void fragment() {
	ALBEDO = texture(source_texture,UV).rgb;
	ROUGHNESS = 0.8;
}
