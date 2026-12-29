shader_type spatial;
render_mode unshaded, cull_back;

uniform float clock;
uniform float contact = 0.;
uniform float dimmer = 1.;

float bump(float x,float w) {
	float f=x/w;
	return exp(-f*f);
}

void fragment() {
	// Two pens driven from the same contact, separated in time.
	float lower=step(.5,UV.y);
	float head=fract(clock*.412);
	float tail=fract(head-UV.x);
	float phase=fract(2.65*UV.x - floor(clock*.412-UV.x)*2.65 - lower*.115);
	float impulse=.053*bump(phase-.144,.055)-.076*bump(phase-.294,.026)
		+.381*bump(phase-.33,.024)-.143*bump(phase-.367,.032)+.117*bump(phase-.57,.089);
	float wave=mix(impulse,.141*sin(phase*6.283185-.87),lower)*contact;
	float dy=fract(UV.y*2.)-.5+wave;
	float edge=clamp(.65*fwidth(dy),.005,.176);
	float trace=(1.-smoothstep(.013,.018+edge,abs(dy)))*(.31+.69*exp(-tail*3.));
	vec2 grid=abs(fract(UV*vec2(8.,6.)+.5)-.5);
	vec3 base=vec3(.006,.014,.024)+vec3(.012,.023,.031)*(1.-step(.031,min(grid.x,grid.y)));
	ALBEDO=base+dimmer*mix(vec3(.65,1.63,2.4),vec3(2.2,.54,.078),lower)*trace;
}
