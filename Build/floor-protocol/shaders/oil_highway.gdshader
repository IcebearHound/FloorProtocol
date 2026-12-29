shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;

// This is a piece of actual tarmac upside down, not a glowing portal.
// Work in forecourt metres for the moving cars and in belt metres for
// the paint, patches and wheel tracks travelling under them.
uniform vec3 flood;
uniform vec2 offset_xz;
uniform vec4 head_0;
uniform vec4 head_1;
uniform vec4 head_2;
uniform sampler2D road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 tile;
varying vec2 forecourt;
varying float heave;

void vertex() {
	tile=VERTEX.xz;
	forecourt=tile+offset_xz;
	heave=sin(tile.x*2.04+tile.y-flood.x*1.32)+.47*sin(tile.y*4.97+flood.x*2.3);
	VERTEX.y+=heave*.021;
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
	float r=length(p*vec2(.99,1.107));
	float edge=6.94*flood.y-r+clamp((film.x-.36)*1.38,-.41,.31)+.09*heave;
	if (edge<0.) { discard; }
	float slide=p.x-flood.x*flood.z;
	float crossway=p.y-.339+.016*heave+.032*(film.y-.32);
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
	vec3 tar=vec3(.038,.05,.057)+grain*vec3(.26,.295,.312);
	tar*=1.-.28*rubber;
	tar=mix(tar,vec3(.69,.672,.567),chip*white*.74);
	tar=mix(tar,vec3(.815,.587,.212),chip*yellow*.91);
	vec2 beams=spill(forecourt,head_0,grit)+spill(forecourt,head_1,grit)+spill(forecourt,head_2,grit);
	float slick=smoothstep(.24,.52,film.g+grit*.24+heave*.04);
	float rim=1.-smoothstep(.0,.21,edge);
	vec3 tint=mix(vec3(.056,.11,.147),vec3(.119,.128,.113),smoothstep(.18,.41,film.x+grit*.11));
	tar+=tint*(slick*.63+rim*.81);
	tar*=1.-.72*min(1.,beams.x);
	tar+=vec3(.58,.417,.222)*beams.y*(.36+rough*1.32);
	ALBEDO=OUTPUT_IS_SRGB?tar:tar*tar;
}
