shader_type spatial;
render_mode unshaded, fog_disabled;
uniform int symbol = 0;
uniform vec4 glow : source_color = vec4(1.);
uniform float level = 1.;

float segment(vec2 p,vec2 a,vec2 b) {
	vec2 v=b-a;
	return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}
void fragment() {
	vec2 p=UV-.5;
	float line=abs(length(p)-.223);
	if (symbol==2) {
		line=min(abs(p.x-.114),abs(p.x+.114));
		line=max(line,abs(p.y)-.202);
	} else if (symbol==3) {
		vec2 q=vec2(abs(p.x),p.y);
		line=min(segment(q,vec2(0.,-.253),vec2(.247,.187)),segment(q,vec2(0.,.187),vec2(.247,.187)));
	}
	float aa=max(.004,fwidth(line));
	float face=(1.-smoothstep(.035-aa,.035+aa,line))*(symbol==0?0.:1.);
	float haze=exp(-line*14.)*(symbol==0?0.:1.);
	float lip=1.-smoothstep(.37,.52,max(abs(p.x),abs(p.y)));
	float reflection=1.-smoothstep(.0,.2,abs(p.y+.3*p.x+.32));
	float grid=mix(.92+.08*cos(UV.y*142.),1.,smoothstep(.003,.03,fwidth(p.y)));
	vec3 base=vec3(.017,.024,.024)+vec3(.042,.055,.052)*reflection;
	ALBEDO=lip*(base+glow.rgb*grid*(face+.36*haze)*level);
}
