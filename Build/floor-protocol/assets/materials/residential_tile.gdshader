shader_type spatial;
uniform sampler2D detail_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tile_color : source_color = vec3(.56,.64,.58);
varying vec3 world;
varying vec3 axis;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; axis=abs(MODEL_NORMAL_MATRIX*NORMAL); }
void fragment() {
	vec2 p=axis.x>axis.z ? world.zy : world.xy;
	vec2 uv=p/vec2(.30,.15);
	uv.x+=mod(floor(uv.y),2.)*.5;
	vec2 e=min(fract(uv),1.-fract(uv))*vec2(.30,.15);
	float joint=smoothstep(.001,.003,min(e.x,e.y));
	float variation=fract(sin(dot(floor(uv),vec2(41.3,87.2)))*15432.1);
	vec3 detail=texture(detail_map,p*.35).rgb;
	ALBEDO=mix(vec3(.16,.20,.18),tile_color*(.92+variation*.12)*(detail*.13+.91),joint);
	ROUGHNESS=mix(.9,.35,joint);
}
