shader_type spatial;
// Water damage spreads from the same wall junctions; no loose paint.
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 ceiling_position;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { ceiling_position=VERTEX.xz+vec2(0.0,-1.0); }
void fragment() {
	vec2 p=ceiling_position;
	float patches=noise(p*.68+4.0)*.65+noise(p*1.71+17.0)*.35;
	float edge=min(abs(p.x+3.71),abs(p.x-3.31));
	if(p.x<1.08) edge=min(edge,abs(p.y+2.006));
	if(p.y<-2.006) edge=min(edge,min(abs(p.x-1.08),abs(p.y+6.9)));
	float wet=noise(p*1.42+4.0)*.65+noise(p*3.17+17.0)*.35;
	float spread=1.0-smoothstep(.10,.75+wet*.85,edge);
	float mould=smoothstep(.40,.67,wet)*spread;
	float seep=noise(p*.72+2.0)*.60+noise(p*1.43+33.0)*.40;
	mould=max(mould,smoothstep(.56,.72,seep)*.53);
	float speckle=smoothstep(.58,.77,noise(p*34.0+noise(p*7.0)))*mould;
	float junction=(1.0-smoothstep(0.0,.38,edge))*(.18+.12*wet);
	vec3 color=vec3(.130,.151,.128)*(.82+.28*patches)*(1.0-junction);
	color=mix(color,vec3(.022,.028,.020),mould*.77+speckle*.18);
	ALBEDO=OUTPUT_IS_SRGB ? 1.055*pow(color,vec3(1.0/2.4))-.055 : color;
	NORMAL_MAP=texture(concrete_normal,p*1.5).rgb;
	NORMAL_MAP_DEPTH=.15;
	ROUGHNESS=mix(1.0,.90,mould); SPECULAR=.08;
}
