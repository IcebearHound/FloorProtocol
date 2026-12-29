shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;
// A footprint is about 29 cm long. The surrounding pavement belongs to
// the expanding meniscus, not to the foot. All distances here are metres.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float age = 0.;
uniform float toe = 1.;
uniform float beam = 0.;
uniform float splash = 1.;
uniform float ink = 0.;
uniform float wetness = 1.;
varying vec3 ground;

void vertex(){
	ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float pad(vec2 p, vec2 offset, vec2 radii){
	return (length((p-offset)/radii)-1.)*min(radii.x,radii.y);
}

float track(vec2 p){
	float heel=pad(p,vec2(.009,.092),vec2(.044,.061));
	float sole=pad(p,vec2(-.031,.015),vec2(.026,.085));
	float ball=pad(p,vec2(-.003,-.061),vec2(.064,.052));
	float shape=min(heel,min(sole,ball));
	shape=min(shape,pad(p,vec2(.046,-.134),vec2(.018,.023)));
	shape=min(shape,pad(p,vec2(.010,-.136),vec2(.013,.017)));
	shape=min(shape,pad(p,vec2(-.018,-.131),vec2(.011,.016)));
	shape=min(shape,pad(p,vec2(-.042,-.121),vec2(.010,.014)));
	return min(shape,pad(p,vec2(-.063,-.106),vec2(.008,.011)));
}

void fragment(){
	vec2 p=(UV-.5)*.78;
	p.x*=toe;
	vec2 stain=texture(grain,ground.xz*2.7).rg;
	float sand=texture(grain,ground.zx*8.6).r;
	float texture_y=.008*(stain.r-.32)+.003*(sand-.3);
	float edge=track(p)+texture_y;
	float aa=clamp(fwidth(edge)*.6,.0012,.029);
	float print_mask=1.-smoothstep(-aa,aa,edge);
	float seal=smoothstep(-.019,.057,age-(.145-p.y)*.35);
	float rim=1.-smoothstep(.001,.004+aa,abs(edge));
	float wet=1.-smoothstep(3.33,5.72,age);
	float d=length(p*vec2(1.06,.86)-vec2(0.,.02));
	float r=.052+.307*(1.-exp(-age*2.87));
	float stroke=d-r+texture_y*1.68;
	float pulse=(exp(-126.*abs(stroke))+.36*exp(-196.*abs(stroke+.039)));
	pulse*=splash*smoothstep(.01,.119,age)*(1.-smoothstep(.18,.92,age));
	float fleck=pow(clamp(.5+.5*cos(155.*p.y+19.*p.x+26.*stain.g+2.2*age),0.,1.),9.);
	float catch_light=.16+.37*fleck+.43*stain.r+.29*beam;
	float luster=seal*rim*(.41+.39*stain.y)*catch_light;
	vec3 sky=mix(vec3(.326,.412,.447),vec3(.761,.702,.472),.27+.59*beam);
	vec3 dye=mix(vec3(.005,.009,.017),vec3(.04,.063,.069),stain.g);
	// The last pair catches the colour of the vanished canopy. The same
	// reflection warns of the closing step on both sides of a false alarm.
	sky=mix(sky,vec3(1.,.135,.038),ink);
	dye+=vec3(.42,.028,.006)*ink*ink*(.72+.28*cos(age*9.));
	// Keep the first landings legible at street distance, where the
	// footprint itself is only a few pixels high.
	pulse+=ink*1.42*exp(-40.*abs(stroke))*smoothstep(.0,.095,age)*(1.-smoothstep(.17,.86,age));
	ALBEDO=dye+sky*(luster+fleck*.073+(.43+stain.r)*pulse);
	if(OUTPUT_IS_SRGB) ALBEDO=pow(ALBEDO,vec3(.455));
	ALPHA=wetness*wet*clamp(seal*(.81*print_mask+.48*rim)+pulse*.82,0.,.907);
}
