shader_type spatial;
render_mode blend_mix,depth_draw_never,diffuse_burley,specular_schlick_ggx;

// Local to the station sheet, not the camera or the active layout offset.
// Keep the weathered street and rain underneath; no wet or emissive layer.
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wash : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;

void vertex() {
	place=VERTEX;
}

float band(float d,float core,float edge) {
	return 1.-smoothstep(core,edge,abs(d));
}

float rectangle(vec2 p,vec2 extent,float feather) {
	return 1.-smoothstep(0.,feather,length(max(abs(p)-extent,vec2(0.))));
}

void fragment() {
	float kind=UV2.x;
	vec2 p=kind<.5 ? place.xz : UV;
	vec2 pixel=fwidth(p);
	float detail=band(max(pixel.x,pixel.y),.009,.053);
	vec2 seed=texture(grit,p*.58).rg;
	float chip=clamp((seed.r-.60)*4.3,-.9,.9);
	vec2 w=texture(wash,p*vec2(.314,.159)).rg;
	float salt=clamp((w.r-.62)*6.,-.8,.86);
	float mottled=clamp(.54+.69*chip+.39*salt,.02,1.);
	vec3 cement=vec3(.236,.211,.18)*(1.+.41*chip+.15*salt);
	vec3 dust=vec3(.138,.111,.086)*(1.+.36*chip);
	vec3 cinder=vec3(.025,.023,.021)*(1.+.37*chip);
	vec3 tint;
	float cover;
	float relief=0.;
	float polish=0.;
	if (kind<.5) {
		// Same joint pitch and origin as the apron below the canopy.
		// Only the service end was patched, not a grid over every bay.
		vec2 cell=vec2(3.51,4.14);
		vec2 gap=abs(fract((p+vec2(113.505,-33.75))/cell)-.5)*cell;
		float cut=min(gap.x,gap.y);
		float service=smoothstep(-110.1,-107.65,p.x)*band(p.y-18.45,2.68,5.8);
		service*=1.-smoothstep(-100.52,-99.48,p.x);
		float seal=band(cut,.004,.016+.009*chip)*detail*service;
		float lap=band(cut,.022,.126+.068*salt)*service;
		// Powder along the low side of each kerb, combed into the inlet.
		float front=band(p.y-16.859,.012,.26+.1*salt)*band(p.x+110.5,3.06,3.38);
		front*=smoothstep(.79,1.27,abs(p.x+112.8));
		float edge=band(p.y-12.34,3.26,4.43)*max(band(p.x+107.279,.014,.23),band(p.x+99.442,.012,.32));
		float bed=band(p.y-15.91,.024,.33+.12*salt)*band(p.x+96.61,2.48,2.78);
		float gutter=max(max(front,edge),bed);
		float pit=rectangle(p-vec2(-108.405,16.97),vec2(.64,.086),.248+.11*chip);
		pit=max(pit,rectangle(p-vec2(-97.791,16.23),vec2(.29,.108),.241+.1*chip));
		// A pair of short caster buffs at the delivery end. Track from
		// RollerDeck: .684 m chassis, each pin inset .065 m. No arrows.
		float dock=band(p.y-17.85,.29,1.87);
		float pin=abs(p.x+110.)-.277;
		float polish_line=band(pin,.013,.046+.014*chip)*dock*mottled;
		float shoes=band(p.x+112.80,.37,1.21)*band(p.y-16.91,.14,1.63);
		shoes+=band(p.x+106.27,.34,1.13)*band(p.y-16.,1.46,3.29);
		float path=clamp(shoes*(.33+.47*mottled)+dock*band(pin,.027,.142)*.39,0.,1.);
		// Fixed footplates sit in accumulated fines. Keep the open back
		// passage, plate, trolley marks and safety hatching unobscured.
		vec2 rail=vec2(abs(p.x+102.)-1.71,p.y-19.425);
		float feet=rectangle(vec2(rail.x,min(abs(rail.y),abs(abs(rail.y)-2.575))),vec2(.114,.128),.225);
		float rail_base=band(rail.x,.058,.23)*band(rail.y,2.53,2.71);
		rail_base=max(rail_base,band(p.y-16.85,.06,.18)*band(p.x+102.78,.864,1.035));
		float wheel=band(abs(p.x+102.55)-.69,.025,.145)*band(p.y-20.64,1.36,2.46)*mottled;
		float dry=max(.29*path,.15*lap*mottled);
		float ingrained=.45*gutter+.42*pit+.34*seal+.15*lap+.27*polish_line+.18*wheel;
		ingrained+=.48*feet+.22*rail_base;
		tint=mix(mix(dust,cement,.49),cinder,smoothstep(.0,.32,ingrained));
		float ends=smoothstep(-116.,-114.6,p.x)*smoothstep(8.22,9.2,p.y);
		ends*=1.-smoothstep(21.75,22.73,p.y);
		cover=ends*max(dry,ingrained*(.59+.41*mottled));
		polish=polish_line+.36*path;
		relief=-.0027*seal+.0011*chip;
	} else if (kind<2.5) {
		// One broom-finished pour over the slope and its folded wings.
		// Stop the drag short of the steel-floated perimeter and landing.
		float footway=UV2.y;
		float span=abs(p.x);
		float apron=1.-smoothstep(footway+.21,footway+.41,span);
		float front=kind>1.5 ? 0. : p.y;
		float arris=kind>1.5 ? .12453-p.y : front;
		float cheek=1.-smoothstep(footway-.07,footway+.013,span);
		float heel=band(front-1.018,.002,.012)*apron;
		float rake=band(fract((front+.002*chip)/.062)-.5,.024,.126);
		rake*=detail*cheek*band(front-.508,.372,.463);
		float tread=band(span-.198,.043,.363)*cheek;
		float joint=abs(fract((span-footway-.4)/1.073+.5)-.5)*1.073;
		joint=band(joint,.002,.011)*smoothstep(footway+.3,footway+.4,span);
		float nosing=band(arris,.003,.018+.009*chip)*(1.-cheek);
		float margin=band(front-.17,.003,.012)*(1.-apron);
		float edge_wear=(1.-cheek)*band(arris,.015,.122+.031*salt);
		float wall=smoothstep(.927,1.176,front)*smoothstep(footway,footway+.6,span);
		if (UV2.y>.7) { wall*=1.-smoothstep(4.24,4.37,p.x); }
		float film=clamp(.68*apron+.31*edge_wear+.15+.13*mottled,0.,.89);
		tint=cement*(.61+.19*apron+.145*tread+.20*edge_wear);
		tint*=1.+.38*nosing-.31*rake-.32*detail*max(heel,max(margin,joint));
		tint=mix(tint,cinder,.72*wall);
		cover=max(film,.67*wall);
		if (kind>1.5) {
			float low=1.-smoothstep(.01,.112,p.y);
			tint=mix(cement*(.65+.21*nosing),cinder,.84*low+.14*joint);
			cover=.61+.2*low;
		}
		cover*=UV2.y>.7 ? smoothstep(-3.21,-2.54,p.x)*(1.-smoothstep(4.9,5.25,p.x)) : 1.;
		polish=.42*tread;
		relief=.0012*chip-.0018*rake-.002*joint;
	} else {
		// Brickwork remains visible, with drip shadows just under the
		// folded hoods and a pale lime skirt above the splash line.
		bool west=kind<3.5;
		float h=p.y-(west ? .12453 : 0.);
		float side=west ? min(abs(p.x+4.4),abs(p.x+1.72)) : abs(p.x-.495);
		float under=west ? band(side,.531,.743)*band(p.y-2.687,.267,.451) : band(side,.057,.181);
		float rivulet=band(side-.514,.012,.083+.024*salt)*band(p.y-2.32,.064,.716);
		float wet=band(h,.042,.49+.162*salt)*mottled;
		float shade=band(p.y-3.455,.02,.245);
		float course=1.-smoothstep(.368,.401,p.y);
		float old=clamp(.67*under+.13*rivulet+.48*shade+.37*wet,0.,.75);
		tint=mix(cinder,cement*(.64-.32*wet),course);
		tint*=1.-.55*band(h,.024,.131);
		cover=max(.93*course,old);
		relief=.0017*chip;
	}
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float det=dot(a,u);
	vec3 gradient=(u*dFdx(relief)+v*dFdy(relief))/max(abs(det),.000001);
	NORMAL=normalize(NORMAL-sign(det)*detail*gradient);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	SPECULAR=.21;
	ROUGHNESS=.88-.21*polish;
	ALPHA=min(cover,.93)*(1.-smoothstep(21.,31.,length(VERTEX)));
}
