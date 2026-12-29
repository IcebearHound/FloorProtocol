shader_type spatial;
render_mode unshaded;

// One enormous human iris behind the existing slats. Coordinates in
// metres so a second observer at the far end sees the same aperture.
uniform vec4 state;   // time, openness, horizontal displacement, dilation
uniform vec2 gaze;
uniform vec2 span;
varying vec2 pane;

void vertex() {
	pane=VERTEX.xy;
}

float seed(vec2 a) {
	vec3 v=fract(a.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float value_noise(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(seed(i),seed(i+vec2(1.,0.)),f.x),
	           mix(seed(i+vec2(0.,1.)),seed(i+vec2(1.)),f.x),f.y);
}

float ellipse(vec2 p, vec2 r) {
	return 1.-smoothstep(.77,1.,length(p/r));
}

float vessel(vec2 p,float t) {
	vec2 v=vec2(p.x,p.y+.011*sin(p.x*22.+t*.6)+.006*sin(63.*p.x+3.*t));
	float h=value_noise(v*vec2(58.,21.)+234.)*.007;
	float d=fract((v.y+h)*41.);
	return 1.-smoothstep(.0,.057,abs(d-.5));
}

void fragment() {
	float t=state.x;
	float dust=seed(floor(pane*1341.));
	vec2 v=pane-vec2(state.z,0.);
	float x=v.x;
	vec2 at=v-vec2(.06*gaze.x,.029*gaze.y);
	float wave=.016*sin(x*6.+1.2);
	float h=.139*state.y*(1.-smoothstep(.0,.427,abs(x)));
	float y=abs(v.y+wave);
	float outline=abs(y-h);
	float flesh=value_noise(v*vec2(67.,123.));
	float ridge=value_noise(v*vec2(31.,16.));
	float wetline=sin(x*47.+sin(x*55.)+outline*423.);
	vec3 lid=mix(vec3(.082,.028,.031),vec3(.37,.16,.121),.32*flesh+.46*ridge+.15*wetline+.27*dust);
	lid*=1.-.86*smoothstep(.2,.49,abs(x));
	lid+=vec3(.19,.11,.061)*exp(-75.*outline);
	lid+=vec3(.66,.411,.22)*smoothstep(.847,.985,wetline)*(1.-smoothstep(.0,.006,outline));
	lid*=mix(1.,.19,smoothstep(.79,.94,value_noise(vec2(320.*x+v.y*29.,v.y*17.))));
	float gloss=ellipse(at-vec2(-.055,.028),vec2(.026,.022));
	float retro=ellipse(at-vec2(-.026,.014),vec2(.008,.009));
	float radius=.137;
	float r=length(at)/radius;
	float a=atan(at.y,at.x);
	float line=value_noise(vec2(a*119.,r*2.4));
	float dapple=value_noise(vec2(a*37.,r*9.4));
	float nerve=vessel(v,t)+.55*vessel(v*vec2(1.,-1.)+.51,t+.6);
	vec3 white=mix(vec3(.74,.633,.48),vec3(.22,.071,.073),smoothstep(.084,.41,abs(x)));
	white=mix(white,vec3(.39,.041,.026),nerve*smoothstep(1.04,2.31,r));
	white*=.83+.16*dust+.11*ridge;
	vec3 amber=mix(vec3(.112,.061,.035),vec3(.81,.54,.21),line*.46+dapple*.56);
	amber=mix(amber,vec3(.22,.494,.45),max(0.,r-.43)*.93);
	amber*=.303+.9*(1.-smoothstep(.55,.99,r));
	amber*=1.-.83*smoothstep(.87,.966,r);
	float opening=.34+.19*state.w+.021*sin(t*2.34);
	amber=mix(vec3(.014,.009,.008),amber,smoothstep(opening-.018,opening+.031,r+.046*dapple));
	vec3 eye=mix(amber,white,smoothstep(.992,1.022,r));
	eye*=.36+.73*smoothstep(.0,.07,h-y);
	// Four silhouettes in one pupil. There were only three visitors.
	float people=0.;
	for (int j=0;j<4;j++) {
		float k=float(j);
		vec2 p=at-vec2(.018*(k-1.5),-.021+.005*sin(3.8*k));
		float body=ellipse(p,vec2(.009,.037));
		float head=ellipse(p-vec2(.0,.032),vec2(.006,.008));
		people+=max(body,head);
	}
	eye+=vec3(.24,.19,.108)*people*(1.-smoothstep(.29,.45,r));
	eye+=vec3(.117,.21,.23)*ellipse(at-vec2(-.041,.049),vec2(.13,.072));
	eye+=vec3(.68,.71,.6)*gloss+vec3(.73,.74,.67)*retro;
	vec3 value=mix(lid,eye,smoothstep(.0,.003,h-y));
	float rim=smoothstep(.0,.05,span.x-abs(pane.x));
	value*=.38+.62*rim;
	if (!OUTPUT_IS_SRGB) { value=pow(max(value,vec3(.0)),vec3(2.21)); }
	ALBEDO=value;
}
