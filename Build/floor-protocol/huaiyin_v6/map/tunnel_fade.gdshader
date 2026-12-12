shader_type spatial;
uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float entry_world_x;
uniform vec3 map_origin = vec3(0.0);
varying float distance_from_entry;
void vertex() {
	distance_from_entry = abs((MODEL_MATRIX*vec4(VERTEX,1.0)).x-map_origin.x-entry_world_x);
}
void fragment() {
	float fade = 1.0-smoothstep(8.0,80.0,distance_from_entry);
	ALBEDO = texture(source_texture,UV).rgb*fade;
	ROUGHNESS = 0.95;
}
