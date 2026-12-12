shader_type spatial;
uniform sampler2D detail_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_position;
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 tile=fract(world_position.xz/0.6);
	float edge=min(min(tile.x,1.0-tile.x),min(tile.y,1.0-tile.y));
	float joint=1.0-smoothstep(0.008,0.008+max(fwidth(edge),0.006),edge);
	vec3 base=texture(detail_map,world_position.xz*0.7).rgb*vec3(0.67,0.73,0.70);
	ALBEDO=base*mix(1.0,0.55,joint);
	ROUGHNESS=0.88;
}
