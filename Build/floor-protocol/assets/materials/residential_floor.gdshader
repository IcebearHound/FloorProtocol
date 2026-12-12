shader_type spatial;
uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p=world.xz;
	float row=floor(p.x/.19);
	p.y+=mod(row,3.0)*.47;
	vec2 cell=floor(p/vec2(.19,1.41));
	vec2 local=fract(p/vec2(.19,1.41));
	float seed=hash(cell);
	vec2 uv=vec2(local.x*.17+seed,local.y*.75+seed*2.7);
	vec3 timber=texture(wood_color,uv).rgb;
	vec2 edge=min(local,1.0-local)*vec2(.19,1.41);
	float seam=smoothstep(.0007,.0025,min(edge.x,edge.y));
	ALBEDO=(timber*mix(.83,1.14,seed)+vec3(.014,.01,.007))*mix(.32,1.0,seam);
	ROUGHNESS=clamp(texture(wood_roughness,uv).r*.45+.37,.52,.88);
}
