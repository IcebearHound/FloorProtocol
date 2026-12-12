shader_type spatial;
uniform sampler2D detail_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 grid=world.xz/.6;
	vec2 edge=min(fract(grid),1.-fract(grid))*.6;
	float joint=smoothstep(.001,.003,min(edge.x,edge.y));
	float variation=fract(sin(dot(floor(grid),vec2(41.3,87.2)))*15432.1);
	vec3 detail=texture(detail_map,world.xz*.45).rgb;
	ALBEDO=mix(vec3(.18,.21,.19),vec3(.58,.61,.55)*(.92+variation*.1)*(detail*.18+.9),joint);
	ROUGHNESS=mix(.9,.4,joint);
}
