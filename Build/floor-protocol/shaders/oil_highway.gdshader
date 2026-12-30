shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, fog_disabled;

// This is a piece of actual tarmac upside down, not a glowing portal.
// Work in forecourt metres for the moving cars and in belt metres for
// the paint, patches and wheel tracks travelling under them.
uniform vec3 flood;
uniform vec3 profile; // flat length, curvature, geometric grain
uniform float crest;
uniform float surge;
uniform vec4 head_0;
uniform vec4 head_1;
uniform vec4 head_2;
uniform sampler2D road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 tile;
varying vec2 forecourt;
varying float heave;

void vertex() {
	tile=VERTEX.xz;
	forecourt=tile;
	heave=sin(tile.x*2.04+tile.y-flood.x*1.32)+.47*sin(tile.y*4.97+flood.x*2.3);
	// The two ends curl into the sky; the road is still continuous
	// beneath the tyres. Mirror the same deformation under the water.
	// The moving streaks use full heave below. Only the shallow grain
	// displaces the contact surface (at most 1.47 times profile.z).
	float bend=max(abs(tile.x)-profile.x,0.);
	VERTEX.y+=heave*profile.z+profile.y*bend*bend;
}

// A cold underbody shadow and a pair of warm beams. Position and heading
// come from the same transforms that carry the four spinning wheels.
vec2 spill(vec2 p, vec4 car, float grit) {
	vec2 a=p-car.xy;
	vec2 d=car.zw;
	float gain=dot(d,d);
	float x=dot(a,d);
	float y=abs(dot(a,vec2(-d.y,d.x)));
	float shadow=(1.-smoothstep(.62,1.21,y))*(1.-smoothstep(1.51,2.46,abs(x)));
	float lamp=abs(y-.46-.073*max(0.,x-2.)+.056*grit);
	float ray=smoothstep(1.83,2.55,x)*(1.-smoothstep(2.64,5.34,x));
	ray*=1.-smoothstep(.05,.27+.11*max(0.,x-2.),lamp);
	return gain*vec2(shadow,ray);
}

void fragment() {
	vec2 p=tile;
	vec2 film=texture(road,p*.119+vec2(0.,-.006*flood.x)).rg;
	if (!OUTPUT_IS_SRGB) { film=sqrt(max(film,vec2(0.))); }
	// Unequal shoulders and a ragged capillary edge, with no red outline.
	float r=length(p);
	float edge=4.86-abs(p.y)+clamp((film.x-.36)*1.38,-.41,.31)+.09*heave;
	if (edge<0.) { discard; }
	float slide=p.x-flood.x*flood.z;
	float crossway=p.y+.016*heave+.032*(film.y-.32);
	vec2 path=vec2(slide,crossway);
	vec3 grain=texture(road,path*.303).rgb;
	if (!OUTPUT_IS_SRGB) { grain=sqrt(max(grain,vec3(0.))); }
	float rough=grain.g;
	float grit=rough-.376;
	float lane=abs(crossway);
	float mark=abs(lane-3.195);
	float dash=abs(fract((slide+.6)*.31)-.5);
	float aa=clamp(fwidth(crossway),.001,.084);
	float end=clamp(fwidth(slide)*.31,.001,.08);
	float chip=smoothstep(.128,.354,rough);
	float white=(1.-smoothstep(.042,.055+aa,mark))*(1.-smoothstep(3.43,3.72,lane));
	float yellow=(1.-smoothstep(.047,.064+aa,lane))*(1.-smoothstep(.295,.322+end,dash));
	float runner=abs(abs(lane-1.63)-.686);
	float rubber=1.-smoothstep(.07,.218,runner+grit*.067);
	vec3 tar=vec3(.018,.025,.032)+grain*vec3(.18,.205,.238);
	tar*=1.-.28*rubber;
	tar=mix(tar,vec3(.69,.672,.567),chip*white*.57);
	tar=mix(tar,vec3(.815,.587,.212),chip*yellow*.91);
	vec2 beams=spill(forecourt,head_0,grit)+spill(forecourt,head_1,grit)+spill(forecourt,head_2,grit);
	float slick=smoothstep(.24,.52,film.g+grit*.24+heave*.04);
	float rim=1.-smoothstep(.0,.21,edge);
	vec3 tint=mix(vec3(.056,.11,.147),vec3(.119,.128,.113),smoothstep(.18,.41,film.x+grit*.11));
	tar+=tint*(slick*.49+rim*.93);
	tar*=1.-.72*min(1.,beams.x);
	tar+=vec3(.58,.417,.222)*beams.y*(.36+rough*1.32);
	// A belt of cat's eyes accelerates before the paint tears loose.
	float stud=length(vec2(mod(slide+1.62,3.24)-1.62,abs(crossway)-4.08));
	float wake=(r-crest)/(.77+.043*crest);
	float strike=crest<0.?0.:1./(1.+wake*wake);
	float dash_lamp=(1.-smoothstep(.062,.13+aa,stud));
	tar+=vec3(1.,.39,.095)*(dash_lamp*(.37+.89*surge)+rim*.34*strike);
	tar+=vec3(.62,.83,.87)*strike*(.19+slick*.32+white*.93);
	tar+=vec3(.8,.49,.16)*flood.y*(.035+.12*yellow);
	tar=mix(tar,vec3(.071,.093,.104),smoothstep(48.,398.,r)*.9);
	ALBEDO=OUTPUT_IS_SRGB?tar:tar*tar;
}
