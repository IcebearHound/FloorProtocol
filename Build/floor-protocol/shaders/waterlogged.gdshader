shader_type spatial;
render_mode cull_back;

// Small knots, pinched joints and wet lenticels on the underside of a hand.
// Local distances in metres; the model may sit on either wall of the block.
uniform float length_m=.052;
varying vec3 local;

float speck(vec2 v) {
	vec3 n=fract(v.xyx*vec3(.1031,.103,.0973));
	n+=dot(n,n.yzx+31.32);
	return fract((n.x+n.y)*n.z);
}
float marble(vec2 p) {
	vec2 i=floor(p),b=smoothstep(vec2(.0),vec2(1.),fract(p));
	return mix(mix(speck(i),speck(i+vec2(1.,0.)),b.x),
		mix(speck(i+vec2(0.,1.)),speck(i+vec2(1.,1.)),b.x),b.y);
}
void vertex() {
	local=VERTEX;
}
void fragment() {
	vec3 p=local*1000.;
	float t=p.y+length_m*1000.;
	vec2 uv=vec2(p.x,t+p.z*.45);
	float skin=marble(uv*.28)-.5;
	float pore=speck(floor(uv*2.4))-.5;
	float veins=marble(uv*vec2(.24,.072)+skin*.23);
	float fold=t+sin(p.x*1.4)*.18+p.x*.13-p.x*p.x*.026+skin*.39;
	float knee=exp(-.10*abs(fold-18.));
	float lines=pow(.5+.5*sin(fold*3.67),7.)*knee*knee;
	float tip=1.-smoothstep(-4.,25.,t);
	vec3 c=mix(vec3(.39,.355,.271),vec3(.114,.076,.082),.61*tip+.45*knee);
	c*=mix(.19,1.,smoothstep(25.,72.,p.z));
	c*=1.+.38*skin+.13*pore-.58*lines;
	c=mix(c,vec3(.021,.078,.076),.48*smoothstep(.68,.87,veins));
	float plate=1.-COLOR.r;
	if(plate>.0) {
		float halfmoon=smoothstep(9.,13.,t+.13*p.x*p.x);
		float dirt=1.-smoothstep(-2.,2.,t+skin*2.);
		float edge=smoothstep(2.4,5.,abs(p.x));
		vec3 shell=mix(vec3(.125,.078,.071),vec3(.255,.202,.14),halfmoon);
		shell*=1.+.7*skin+.18*pore+.08*sin(p.x*7.1)-.44*edge;
		shell=mix(shell,vec3(.032,.019,.014),dirt);
		c=mix(c,shell,plate);
	}
	ALBEDO=c;
	// Reflected light from the cream paper keeps wet knuckles readable
	// against the black mouth of the slot with the torch off.
	EMISSION=c*vec3(.052,.067,.072)*(1.-.84*plate)*smoothstep(28.,76.,p.z);
	ROUGHNESS=clamp(.48+.26*skin-.15*plate+.1*lines,.24,.74);
	SPECULAR=.34+.16*plate;
}
