shader_type spatial;
uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 map_origin = vec3(0.0);
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz-map_origin;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	// Original DOWNTOWN sidewalk: the bottom atlas strip contains three 1 m tiles.
	vec2 p = world_position.xz;
	vec2 uv = vec2(fract(p.x / 3.0), mix(0.665663, 0.998990, fract(p.y)));
	if (abs(world_normal.y)<0.5) {
		uv = vec2(fract((p.x+p.y)/3.0), mix(0.565265,0.616699,clamp((0.15-world_position.y)/0.31,0.0,1.0)));
	}
	vec3 base = texture(source_texture, uv).rgb;
	// The atlas already contains joints. Screen derivatives must not widen them
	// into a black checkerboard when viewed from above or at a grazing angle.
	ALBEDO = base;
	ROUGHNESS = 0.88;
}
