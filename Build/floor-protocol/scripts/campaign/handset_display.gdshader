shader_type spatial;
render_mode unshaded, fog_disabled;
// 0 sleep, 1 standby, 2 registration code, 3 charging, 4 work order, 5 call, 6 native home.
uniform int mode = 0;
uniform float charge : hint_range(0.,1.) = .0;
float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1131,.1059,.0967));
	v += dot(v,v.yzx+22.4);
	return fract((v.x+v.z)*v.y);
}
float line(vec2 p, vec2 size, float r) {
	vec2 d=abs(p)-size+r;
	return 1.-smoothstep(-.001,.001,length(max(d,vec2(.0)))+min(max(d.x,d.y),.0)-r);
}
float wave(float x) {
	float k=floor(x);
	return mix(hash(vec2(k,.2)),hash(vec2(k+1.,.2)),smoothstep(.0,1.,fract(x)));
}
vec3 skyline(vec2 p) {
	// The neighbourhood at the edge of dusk. The irregular silhouette,
	// amber windows and copper moon belong to the handset, not a static HUD.
	float u=p.y;
	vec3 c=mix(vec3(.026,.045,.112),vec3(.24,.24,.345),smoothstep(.0,.57,u));
	c=mix(c,vec3(.86,.398,.246),smoothstep(.34,.69,u));
	vec2 delta=(p-vec2(.69,.495))*vec2(1.,1.63);
	c+=vec3(.62,.195,.047)*exp(-8.*length(delta));
	c=mix(c,vec3(1.,.816,.576),1.-smoothstep(.082,.085,length(delta)));
	for(int i=0; i<4; i++){
		float layer=float(i);
		float x=p.x*(6.+layer*1.12)+layer*14.;
		float crest=wave(x)*.09 + wave(x*3.82)*.03 + wave(x*22.)*.008;
		float hill=smoothstep(-.003,.003,u-.64-.061*layer+crest);
		c=mix(c,mix(vec3(.172,.148,.19),vec3(.01,.018,.047),layer*.32),hill);
	}
	vec2 block=p*vec2(13.,1.);
	float tower=.701+.165*hash(vec2(floor(block.x),3.));
	if(u>tower && fract(block.x)>.04){
		c=vec3(.007,.014,.029);
		vec2 cells=vec2(block.x*3.,u*61.);
		if(hash(floor(cells))>.77 && fract(cells.y)<.45 && fract(cells.x)<.41) c=vec3(.75,.398,.142);
	}
	return mix(c,vec3(.004,.008,.019),smoothstep(.81,.996,u));
}
void fragment() {
	vec2 p=UV;
	vec2 ratio=vec2(1.,1.632);
	if(line((p-.5)*ratio,.5*ratio,.085)<.5) { discard; }
	vec3 c=vec3(.003,.005,.009);
	vec3 white=vec3(.85,.87,.91);
	if(mode==1 || mode==5) c=skyline(p);
	if(mode==6) {
		c=skyline(p)*(.11+.48*smoothstep(.64,.95,p.y));
		c+=vec3(.004,.004,.009);
	}
	if(mode==5) c=c*.46 + vec3(.014,.017,.023);
	if(mode==4){
		c=mix(vec3(.018,.045,.078),vec3(.034,.113,.163),p.y);
		c=mix(c,vec3(.91,.77,.535),line((p-vec2(.5,.58))*ratio,vec2(.446,.39),.04));
		float led=1.-smoothstep(.018,.022,length((p-vec2(.27,.188))*ratio));
		c+=vec3(.91,.37,.138)*led;
	}
	if(mode==3 || mode==7){
		vec2 d=(p-.5)*ratio;
		float band=1.-smoothstep(.016,.021,abs(length(d)-.326));
		float a=atan(d.x,-d.y)/6.283185;
		vec3 mint=vec3(.24,.886,.625);
		c+=mix(vec3(.028,.046,.057),mint,step(fract(a+1.),charge))*band;
		if(mode==7) {
			// The pad has a numeric readout, the pocket charger a pulsing bolt.
			vec2 q=d*sign(-d.y);
			float x=q.x+.35*q.y;
			float edge=max(max(x-.025,-.109-q.y*.48-x),-q.y-.182);
			c+=mint*(1.-smoothstep(-.007,.006,edge))*(.84+.16*sin(TIME*4.));
			c+=mint*.049*(1.-smoothstep(.1,.44,length(d)));
		}
	}
	if(mode!=0 && mode!=6){
		c+=white*line((p-vec2(.5,.971))*ratio,vec2(.134,.008),.007);
	}
	if(mode==1){
		float fill=step(p.x,.789+.104*charge);
		c+=white*line((p-vec2(.841,.054))*ratio,vec2(.06,.031),.009);
		c*=1.-line((p-vec2(.841,.054))*ratio,vec2(.052,.023),.004)*(1.-fill);
		c+=white*line((p-vec2(.911,.054))*ratio,vec2(.004,.014),.003);
	}
	// A moving reflection on black glass, separate from the emissive pixels.
	float sweep=p.x*.77+p.y*.67 + VIEW.x*.36 - VIEW.y*.4;
	float glare=smoothstep(.2,.48,sweep)*(1.-smoothstep(.48,.49,sweep));
	c+=vec3(.74,.82,1.)*((mode==6 ? .009 : .036)*glare + .096*pow(1.-abs(VIEW.z),3.));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(c) : c;
}
