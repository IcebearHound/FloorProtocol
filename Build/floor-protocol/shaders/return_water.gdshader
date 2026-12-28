shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float clock;
uniform float rise;
uniform float dry;
uniform vec3 intake;
uniform float released;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 p=world.xz;
	float wave=sin(p.x*7.+p.y*4.-clock*2.2)+sin(p.y*13.-p.x*4.-clock*1.9);
	VERTEX.y+=wave*.009;
}
float hash(vec2 uv) {
	vec3 p=fract(uv.xyx*vec3(.113,.127,.109));
	p+=dot(p,p.zyx+17.13);
	return fract((p.x+p.z)*p.y);
}
float wrinkled(vec2 p) {
	vec2 i=floor(p);
	vec2 f=smoothstep(vec2(.0),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void fragment() {
	// Reflect the pressure lamps and door outlines in the catch basin,
	// including ripples travelling outwards from each actual knock.
	vec3 ray=normalize(world-CAMERA_POSITION_WORLD);
	vec2 p=world.xz;
	float surf=wrinkled(p*vec2(7.,22.)+clock*vec2(-.35,1.26));
	float crest=wrinkled(p*vec2(17.,52.)+clock*vec2(.24,-1.12));
	float swirl=0.;
	float wake=length(p-vec2(0.,.0));
	float foam=smoothstep(.94,1.,cos(wake*52.-clock*14.))*(1.-smoothstep(.09,1.12,abs(wake-1.9*(clock-1.45))));
	for(int i=0;i<3;i++){
		float radial=length(p-vec2((float(i)-1.)*2.62,-4.38));
		float beat=(radial*13.-clock*8.);
		swirl+=intake[i]*sin(beat)*exp(-radial*.95);
		foam+=smoothstep(.69,1.,cos(beat))*intake[i]*exp(-radial*.78);
	}
	float travel=clamp((-4.64-world.z)/min(ray.z,-.01),0.,9.);
	vec2 strike=world.xy+vec2(ray.x,-ray.y)*travel;
	strike+=vec2((surf-.5)*.41+.15*swirl,(crest-.5)*1.22+swirl*.61);
	float col=round(strike.x/2.62);
	float dx=abs(strike.x-2.62*col);
	float dull=1.-smoothstep(1.,2.,abs(dry-1.-col));
	vec3 lamp=mix(vec3(.98,.198,.093),vec3(.38,.822,.78),dull);
	vec3 c=vec3(.011,.027,.031)+vec3(.018,.028,.028)*surf;
	float door=(1.-smoothstep(.59,.76,dx))*(1.-smoothstep(2.55,2.74,strike.y));
	float port=length(vec2(dx,strike.y-1.64));
	c+=vec3(.047,.102,.093)*door*(.48+.32*sin(strike.y*4.));
	c*=.24+.76*smoothstep(.26,.45,port);
	c+=lamp*.32*(1.-smoothstep(.0,.084,abs(port-.31)));
	float glare=1./(1.+dot(vec2(dx*4.,(strike.y-2.79)*2.),vec2(dx*4.,(strike.y-2.79)*2.)));
	c+=lamp*(.1+.67*glare)*(.34+crest);
	c+=released*door*dull*vec3(.37,.74,.64);
	c*=.51+.25*rise+.26*crest;
	c=mix(c,vec3(.22,.34,.35),min(foam*.68,.87));
	c*=1.-smoothstep(3.98,5.8,abs(p.x));
	ALBEDO=OUTPUT_IS_SRGB ? pow(c,vec3(.62)) : c;
}
