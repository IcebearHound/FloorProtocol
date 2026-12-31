shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_never;

// The substrate is the same 600 mm terrazzo as the dry approaches. All
// offsets are in metres; no screen copy, extra camera or screen-edge seams.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D silt : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 paving;
uniform float bank=1.4;
uniform float clear_lamp=0.;
uniform vec3 wake=vec3(0.,0.,-10.);
uniform vec3 trail=vec3(0.,0.,-10.);
uniform float clock;
// Left/right displacement, rising image, signed fraction of door travel.
uniform vec4 passing=vec4(0.);
varying vec2 here;

void vertex() {
	here=VERTEX.xz;
}

// A leading crest and two smaller rings. Widen with age and filter the
// steep part out at grazing angles instead of vibrating distant pixels.
vec2 wave(vec3 strike,float footprint) {
	float age=clock-strike.z;
	vec2 offset=here-strike.xy;
	float r=length(offset);
	float edge=r-.79*age;
	float weight=(1.-smoothstep(.01,.21,abs(edge+.055)))*(1.-smoothstep(.06,1.45,age));
	weight*=smoothstep(.0,.085,age)*(1.-smoothstep(.009,.047,footprint));
	return offset/max(.03,r)*sin(edge*52.-age*.83)*weight;
}

vec2 current(vec2 p,float t,float px) {
	// Three crossing wave trains with unrelated directions and periods.
	vec2 a=vec2(.93,.37), b=vec2(-.46,.89), c=vec2(.32,.95);
	float drift=sin(dot(b,p)*3.77-t*.35);
	vec2 slope=a*sin(dot(a,p)*9.4+t*1.21+drift)*.009;
	slope+=b*sin(dot(b,p)*18.6-t*1.48+.7*drift)*.006;
	slope+=c*sin(dot(c,p)*36.4+t*1.92+sin(p.x*8.3+t))*.003*(1.-smoothstep(.012,.06,px));
	return slope;
}

vec3 carriage(vec2 image,float wall,vec3 tiles) {
	float shift=wall<0.?passing.x:passing.y;
	float along=-wall*image.x-shift;
	float x=abs(mod(along+3.5,7.)-3.5);
	float open=max(0.,passing.w*wall);
	float hatch=x-.476*open;
	float gap=(1.-smoothstep(-.018,.018,hatch))*open;
	float frame=hatch<.69?abs(hatch-.345)-.246:abs(mod(x-.69,1.405)-.7025)-.603;
	float window=(1.-smoothstep(-.035,.042,frame))*(1.-smoothstep(.448,.529,abs(image.y-1.417)));
	vec3 body=mix(vec3(.018,.032,.061),vec3(.184,.155,.114),smoothstep(.68,.76,image.y));
	body+=vec3(.20,.039,.008)*(1.-smoothstep(.028,.072,abs(image.y-.63)));
	float passenger=mod(along+.16667,.33333)-.16667;
	float head=length(vec2(passenger*8.4,(image.y-1.44-.11*sin(floor(along*3.)))*6.));
	float shadow=1.-smoothstep(.51,1.14,head);
	vec3 cabin=mix(vec3(.12,.105,.081),vec3(.009,.016,.026),max(shadow,1.-smoothstep(1.22,1.37,image.y)));
	cabin+=vec3(.42,.268,.136)*(1.-smoothstep(.015,.075,abs(image.y-1.89)));
	body=mix(body,cabin,max(window,gap));
	float wash=(1.-smoothstep(2.5,4.05,abs(image.x)))*smoothstep(.19,.93,image.y);
	wash*=1.-smoothstep(2.35*passing.z-.45,2.35*passing.z,image.y);
	return mix(tiles,body,wash*.84);
}

void fragment() {
	vec2 p=here;
	float px=clamp(length(fwidth(p)),.0005,.12);
	vec2 strike=wave(wake,px)+wave(trail,px);
	vec2 slope=current(p,TIME,px)+.056*strike;
	float foot=abs(p.y)-.52;
	float shore=bank-abs(p.y);
	// Capillary edge at the timber, wall and the six wet post feet.
	float posts=length(vec2(p.x-2.7*round(p.x/2.7),abs(p.y)-.63))-.065;
	float rim=min(min(foot,shore),posts);
	float meniscus=exp(-61.*abs(rim))*(1.-smoothstep(.005,.028,px));
	slope.y+=.033*meniscus*sign(p.y)*sign(foot-shore);
	vec3 normal=normalize(vec3(slope.x,1.,slope.y));
	NORMAL=mat3(VIEW_MATRIX)*normal;
	vec3 ray=reflect(mat3(INV_VIEW_MATRIX)*-VIEW,normal);
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	float fresnel=.075+.925*pow(1.-facing,4.5);

	vec2 plan=paving+p+slope*.087;
	vec2 joint=abs(fract(plan/.6+.5)-.5)*.6;
	float seam=(1.-smoothstep(.001,.003+px,min(joint.x,joint.y)))*min(1.,.007/px);
	vec3 grain=texture(stone,plan/1.2).rgb;
	float stain=texture(silt,p*vec2(.39,.72)).g;
	if (OUTPUT_IS_SRGB) { grain*=grain; stain*=stain; }
	vec3 bed=(vec3(.012,.022,.041)+grain*vec3(.069,.119,.167))*(1.-.59*seam);
	bed*=mix(.42,1.,smoothstep(-.06,.26,foot))*mix(.58,1.,smoothstep(.0,.20,shore));
	bed*=.84+.34*stain;

	// Trace the actual opposite liner and the two low lamp runs, including
	// the bank between a moving aperture and its reflection.
	float wall=sign(ray.z);
	float hit=(bank-p.y*wall)/max(.001,abs(ray.z));
	vec2 image=vec2(p.x,0.)+ray.xy*hit;
	vec3 wall_tint=mix(vec3(.015,.025,.039),vec3(.108,.105,.095),smoothstep(.93,1.2,image.y));
	if (passing.z>.001) { wall_tint=carriage(image,wall,wall_tint); }
	vec2 top=p+ray.xz*(3.08/max(.01,ray.y));
	vec3 ceiling=vec3(.029,.039,.053);
	ceiling+=vec3(.22,.25,.32)*(1.-smoothstep(.02,.38,abs(top.y)))*(1.-smoothstep(.27,.91,abs(top.x+2.)));
	vec3 reflection=mix(wall_tint,ceiling,smoothstep(2.75,3.15,image.y));
	float outer=abs(abs(image.x)-2.12);
	float mid=abs(image.x);
	vec2 bulb=vec2(max(0.,min(outer,mid)-.26),image.y-.56);
	vec3 tint=vec3(1.,.389,.072);
	if (mid<outer) { tint=mix(tint,vec3(.78,.89,1.),clear_lamp); }
	float bleed=1./(1.+dot(bulb*vec2(6.,9.),bulb*vec2(6.,9.)));
	float core=1.-smoothstep(.019,.075+px,length(bulb));
	reflection+=tint*(.53*bleed+1.43*core);
	// The dark pipe interrupts the light. Its thin highlight bends with
	// the ripple normal rather than being baked into the tile under it.
	vec2 rail=p+ray.xz*(.865/max(.01,ray.y));
	float pipe=(1.-smoothstep(.013,.032+px,abs(abs(rail.y)-.65)))*(1.-smoothstep(2.95,3.02,abs(rail.x)));
	reflection=mix(reflection,vec3(.019,.023,.033)+vec3(.21,.119,.044)*smoothstep(.64,.674,abs(rail.y)),pipe);
	vec3 shine=reflection*(.15+.85*fresnel)*smoothstep(-.04,.05,foot);
	shine+=vec3(.065,.101,.15)*(.64*meniscus+.25*length(strike));
	ALBEDO=OUTPUT_IS_SRGB?sqrt(bed):bed;
	EMISSION=OUTPUT_IS_SRGB?sqrt(max(shine,vec3(.0))):shine;
	METALLIC=0.;
	ROUGHNESS=.093+.044*length(strike)+.11*meniscus;
	SPECULAR=.35;
	// An uneven wet edge at the two dry banks; never end on a ruler line.
	ALPHA=(.81+.18*fresnel)*(1.-smoothstep(2.72,3.1,abs(p.x)+.24*stain));
}
