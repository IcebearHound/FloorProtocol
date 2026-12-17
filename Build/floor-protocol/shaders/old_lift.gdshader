shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform mat4 to_cabin;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tarnish : source_color, filter_linear_mipmap, repeat_enable;
uniform bool skirting=false;

varying vec2 section;
varying float height;
void vertex(){
	vec3 p=(to_cabin*vec4(VERTEX,1.)).xyz;
	vec3 axis=(to_cabin*vec4(NORMAL,0.)).xyz;
	section=vec2(abs(axis.x)>abs(axis.z)?p.z:p.x,p.y);
	height=p.y;
}
void fragment() {
	// A pair of book-matched sheets. Do not bake shaft height into the
	// grain: this cart crosses six floors without the material swimming.
	vec2 h=section*vec2(1.38,.57);
	float id=floor(h.x+.5);
	float u=abs(fract(.5*h.x+.25)*2.-1.);
	vec3 grain=texture(oak,vec2(h.y+.21*sin(2.*id),u)).rgb;
	float dust=texture(tarnish,section*vec2(.73,.51)+.24).r;
	float pores=smoothstep(.49,.50,abs(fract(h.x+.5)-.5));
	float low=.57+.43*smoothstep(0.,.65,height);
	float top=1.-.29*smoothstep(2.35,2.74,height);
	float varnish=(.85+dust*.36)*top*low*(1.-.55*pores);
	vec3 walnut=grain*grain*vec3(.746,.698,.681)+grain*vec3(.076,.12,.135);
	ALBEDO=(skirting?vec3(.025,.045,.038):walnut)*varnish;
	ROUGHNESS=clamp(.55+(.42-dust)*.54+pores*.23,.32,.85);
	SPECULAR=.31;
}
