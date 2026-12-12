shader_type spatial;
uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float meters_per_repeat = 3.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float variation = 0.0;
uniform float saturation = 1.0;
uniform vec3 map_origin = vec3(0.0);
varying vec2 world_uv;
void vertex() {
	world_uv = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz-map_origin.xz;
}
void fragment() {
	vec3 base = texture(source_texture,world_uv/meters_per_repeat).rgb;
	base = mix(vec3(dot(base,vec3(0.2126,0.7152,0.0722))),base,saturation);
	float broad = sin(world_uv.x*0.047+sin(world_uv.y*0.063))*sin(world_uv.y*0.039);
	ALBEDO = base*tint.rgb*(1.0+variation*broad);
	ROUGHNESS = 0.94;
}
