shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A film on the *measured* opening, on the street side of the slats.
// Hold the perimeter while the centre presses out of the real glass.
uniform sampler2D skin: repeat_enable, filter_linear_mipmap;
uniform vec2 span;
uniform vec2 look;
uniform float sockets;
uniform float pressure;
uniform float lid;
uniform float presence;
uniform float age;
uniform float seed;
uniform float side;
uniform float startle;
uniform float intruder;

float socket_id(float x){
	return sockets<2. ? 0. : step(.286,x)+step(.714,x);
}
vec2 on_pane(vec2 uv){
	// The two sidelights are narrower than the opening behind the latch.
	// Register a pupil to each *light*, not to equal thirds of the wall.
	float cell=socket_id(uv.x);
	float wing=sockets<2. ? 0. : cell-1.;
	float density=sockets<2. ? 1. : mix(2.59,4.01,abs(wing));
	float ratio=span.y*density/span.x;
	return vec2((uv.x-.5-.378*wing)*density,uv.y-.5)*2.*vec2(max(1.,1./ratio),max(1.,ratio));
}
void vertex(){
	vec2 p=on_pane(UV);
	float wall=max(abs(UV.x-.5),abs(UV.y-.5))*2.;
	float apron=1.-smoothstep(.73,1.,wall);
	float swell=(1.-smoothstep(.03,1.,length(p*vec2(.85,1.28))))*lid;
	float tendon=.012*pow(.5+.5*sin(19.*p.x+3.*sin(3.*p.y+age)),3.);
	float offset=.022+apron*(.044*pressure+swell*(.079+.064*pressure)+tendon);
	VERTEX.z+=side*mix(.016,offset,presence);
}

float fleck(float x,float scale){
	float a=floor(x*scale);
	float b=fract(x*scale);
	return mix(fract(sin(a*15.619)*471.79),fract(sin((a+1.)*15.619)*471.79),b*b*(3.-2.*b));
}
float capillaries(vec2 p,vec2 raw){
	vec2 point=p+.064*(raw-.5);
	float v=0.;
	for(int i=0;i<5;i++){
		float a=4.1*float(i)+seed;
		float u=point.x*(.9+.1*cos(a));
		float root=.34*sin(a)+.088*sin(9.*u+a)+.037*sin(16.*u-a)+.013*cos(43.*u+a);
		float branch=root+.093*sin(u*3.6+a);
		v+=1.-smoothstep(.001,.012,abs(point.y-root));
		v+=.62*(1.-smoothstep(.001,.007,abs(point.y-branch)));
	}
	return min(1.,v)*smoothstep(.17,.83,abs(p.x));
}
void fragment(){
	vec2 uv=UV;
	vec2 raw=texture(skin,uv*span*vec2(1.,.68)+seed).rg;
	vec2 tissue=texture(skin,uv*span*vec2(4.7,3.9)+vec2(0.,age*.014)).rg;
	float id=socket_id(uv.x);
	float delay=age+seed*.857+id*.667;
	float twitch=1.-smoothstep(.016,.239,abs(mod(delay,5.64)-1.8));
	float aperture_now=lid*(1.-(.83+.16*cos(seed+id))*twitch);
	vec2 p=on_pane(uv);
	p.x+=.017*(raw.y-.5);
	p.y+=.021*(tissue.x-.5)+.086*sin(1.74*p.x+seed+id)+.024*pressure;
	vec2 q=p-look*vec2(.348,.164);
	float dart=smoothstep(.86,.98,sin(age*1.19+1.26*id+seed));
	q.x+=.078*(id-(sockets-1.)*.5)+.059*dart;
	q.x-=intruder*(.177+.061*sin(seed+age*1.59))*cos(id*3.14159);
	q.y+=.048*twitch-.017*sin(delay*2.71);
	float aperture=pow(max(.0,1.-pow(abs(p.x)*1.06,1.74)),.83);
	float nerve=.011*sin(71.*p.x+age)+.006*cos(39.*p.x-seed);
	float upper=aperture_now*aperture*(.448-.07*p.x+nerve);
	float lower=aperture_now*aperture*(.326+.053*p.x+nerve);
	float gap=max(-p.y-upper,p.y-lower);
	float slit=1.-smoothstep(-.012,.018,gap);
	slit*=1.-smoothstep(.873,1.,abs(p.x));
	float lidline=(1.-smoothstep(.931,1.24,abs(p.x)))*exp(-abs(gap)*12.);

	// Clouded sclera, veins, woven iris, paired highlights and the wet rim.
	float r=length(q);
	float angle=atan(q.y,q.x);
	float orbit=clamp(1.-dot(p,p)*.92,.12,1.);
	float streak=fleck(angle+seed,46.)*.55+fleck(angle+seed,119.)*.45;
	float flow=capillaries(p,tissue);
	vec3 wet=vec3(.399,.386,.296)*orbit*(.37+.58*raw.r);
	wet=mix(wet,vec3(.132,.008,.005),flow*.93);
	wet*=.46+.54*smoothstep(-.013,.138,-gap);
	float iris=.274+.017*pressure;
	float depth=smoothstep(iris*.89,iris,r);
	float glow=pow(max(0.,sin(r*37.+2.1)),2.)*.29;
	vec3 fibres=mix(vec3(.024,.009,.007),vec3(.494,.184,.036),streak);
	fibres*=.34+glow+.68*tissue.r+.41*q.y;
	fibres=mix(fibres,vec3(.016,.006,.007),depth);
	wet=mix(wet,fibres,1.-smoothstep(iris-.002,iris+.016,r));
	float pupil=.139+.042*pressure+.031*startle+.011*dart;
	wet=mix(vec3(.001,.002,.003),wet,smoothstep(pupil-.006,pupil+.007,r+.009*streak));
	float reflection=1.-smoothstep(.006,.032,length((q+vec2(.07,.11))*vec2(1.,.81)));
	reflection+=.72*(1.-smoothstep(.004,.012,length(q+vec2(.024,.092))));
	reflection+=.13*(1.-smoothstep(.0,.042,abs(length(q-vec2(.0,.026))-.225)))*smoothstep(.01,.21,-q.y);
	wet+=reflection*vec3(.94,1.18,1.31);

	float crease=pow(.5+.5*sin(gap*54.+raw.r*5.7+2.73*sin(p.x*4.1)),4.);
	vec3 film=mix(vec3(.003,.009,.012),vec3(.091,.114,.103),raw.r*tissue.r);
	vec3 lining=mix(vec3(.063,.014,.017),vec3(.31,.098,.061),tissue.x*raw.y);
	lining*=.36+.82*lidline+.23*crease;
	lining+=vec3(.321,.267,.179)*(.49+raw.r)*exp(-abs(gap-.021)*83.)*lidline;
	float crease_mask=(1.-smoothstep(.043,.64,gap))*(1.-smoothstep(.87,1.35,abs(p.x)));
	vec3 dye=mix(film,lining,crease_mask);
	dye=mix(dye,wet,slit*smoothstep(.0,.136,aperture_now));
	float frame=max(abs(uv.x-.5),abs(uv.y-.5))*2.;
	float frost=(.39+.52*raw.y+.09*tissue.x)*(1.-smoothstep(.84,1.,frame));
	float mist=max(frost*.77,max(slit,crease_mask)*.987);
	dye+=vec3(.05,.12,.134)*(.31+.67*raw.r)*pow(1.-max(0.,abs(dot(normalize(VIEW),normalize(NORMAL)))),3.);
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(dye,vec3(0.)),vec3(.5)) : dye;
	ALPHA=mist*presence;
}
