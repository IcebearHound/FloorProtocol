shader_type spatial;
render_mode cull_disabled;

uniform vec3 paper: source_color = vec3(1.,.9,.67);
uniform vec3 print_ink: source_color = vec3(.09,.24,.23);
uniform vec3 vermilion: source_color = vec3(.72,.15,.08);
uniform float wet : hint_range(0.,1.) = 0.;
uniform float flex = 0.;

float dust(vec2 v) {
	vec3 a = fract(v.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 31.32);
	return fract((a.x + a.y) * a.z);
}
float rule(float d,float thick,float feather) {
	return 1.-smoothstep(thick,thick+feather,abs(d));
}
float stain(vec2 uv,float x,float y,float depth,float angle) {
	vec2 a = uv-vec2(x,y);
	a.x += a.y*angle;
	float d = length(vec2(a.x*16.,a.y/depth));
	float tip = 1.-smoothstep(.56,1.2,d);
	float center = .28+.5*rule(a.x,.006,.037);
	return tip*center;
}
void vertex() {
	VERTEX.z += (sin(UV.x*5.-.6)*.003+flex)*UV.y*UV.y;
	VERTEX.y += sin(UV.x*7.8)*UV.y*.0012;
}
void fragment() {
	vec2 u=UV;
	float f=max(.0012,min(.018,fwidth(u.x)*.55));
	float grit=dust(floor(u*vec2(441.,655.)))-.5;
	float crease=rule(u.x-.43-.024*u.y,0.,.025);
	float cut=abs(u.x-.5);
	float hem=rule(cut-.449,.001,f);
	float stripe=rule(u.y-.29,.004,f)+rule(u.y-.31,.001,f)+rule(u.y-.91,.003,f);
	float table=rule(fract((u.x-.115)*5.2)-.5,.009,5.2*f)+rule(fract(u.y*7.)-.5,.012,7.*f);
	stripe+=table*step(cut,.403)*step(.355,u.y)*step(u.y,.785);
	float dash=rule(cut-.48,.01,f)*rule(fract(u.y*19.)-.5,.2,19.*f);
	float bars=step(.145,u.x)*step(u.x,.392)*step(.803,u.y)*step(u.y,.87);
	bars*=step(.32,dust(vec2(floor(137.*u.x),4.)));
	float seal=length(vec2((u.x-.726)*1.09,u.y-.68));
	float stamp=rule(seal-.13,.01,f)+rule(seal-.105,.002,f)+rule(seal-.074,.025,f);
	stamp*=smoothstep(-.47,-.18,grit);
	vec3 base=paper*(.965+.123*grit-.104*crease-.14*pow(cut*2.,6.));
	base=mix(base,print_ink,clamp(.7*stripe+.55*hem+dash+bars,0.,1.));
	base=mix(base,vermilion,clamp(stamp,0.,1.));
	float water=wet*clamp(stain(u,.47,.33,.31,.08)+stain(u,.6,.39,.37,-.08)+stain(u,.74,.29,.244,-.12)+stain(u,.84,.29,.225,-.23),0.,1.);
	ALBEDO=base*(1.-water*(.91+.18*grit));
	ROUGHNESS=mix(.77,.22,water);
	SPECULAR=.18+.4*water;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
