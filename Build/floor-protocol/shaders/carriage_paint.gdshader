shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D marks : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dust : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 finish : source_color = vec4(.47,.52,.56,1.);
varying vec3 p;
varying vec3 axis;
void vertex(){
	p=VERTEX;
	axis=abs(NORMAL);
}
void fragment(){
	vec3 w=axis*axis;
	vec3 r=p*.691;
	vec3 z=texture(marks,r.zy).rgb*w.x+texture(marks,r.xz).rgb*w.y+texture(marks,r.xy).rgb*w.z;
	vec3 splash=texture(dust,vec2(p.z+p.x,p.y)*1.37).rgb;
	vec3 enamel=finish.rgb;
	if(OUTPUT_IS_SRGB){ enamel*=enamel; splash*=splash; z*=z; }
	float rim=length(vec2(min(abs(p.z-1.193),abs(p.z+1.246)),p.y-.264));
	float low=1.-smoothstep(.16,.58,p.y-.17*splash.r);
	float grit=(1.-smoothstep(.27,.4,rim))*smoothstep(.58,.72,abs(p.x));
	float mud=clamp(low*.68+grit*.7,0.,1.);
	float shine=smoothstep(.08,.61,z.g);
	vec3 result=mix(enamel*(.64+shine*.48),vec3(.09,.062,.042)*(.34+splash.g*1.5),mud);
	result*=.51+.49*smoothstep(.133,.351,p.y);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(result) : result;
	METALLIC=mix(.31,.04,mud);
	ROUGHNESS=clamp(.405+.32*mud-.16*shine,.21,.88);
	SPECULAR=.53;
}
