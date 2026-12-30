shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

// R: mouth cue, G: range, B: individual gait, A: side and footing.
// One vertex clock keeps thousands of actual car bodies in time with the
// eight directional stems. Geometry, not alpha, reveals each silhouette.
uniform sampler2D car_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool factory=false;
uniform mat4 fit;
uniform vec3 axle;
uniform vec3 grade; // highway origin X, flat length and curvature
varying flat float channel;
uniform float elapsed;
uniform float presence;
varying vec3 paint;
varying vec3 relief; // panel exposure and position inside each pressed headlamp
varying vec3 sheet;
varying vec3 flicker;
varying float window;
varying float patina;

void vertex() {
	float age=elapsed-INSTANCE_CUSTOM.r*10.;
	float km=INSTANCE_CUSTOM.g;
	float phase=INSTANCE_CUSTOM.b;
	// Negative channels identify the sign, hubcap and round lens in
	// the existing fittings batch. The factory shell keeps its own UV2.
	channel=(COLOR.a>.7 && COLOR.a<.9) ? -1. : 0.;
	if (COLOR.a<.2) { channel=COLOR.a<.14 ? -2. : -3.; }
	if (factory) {
		channel=UV2.x;
		// Diligence wheel islands occupy the right half of the atlas.
		// Two footwell vertices also cross the axle cylinders, but are
		// on the left. Collapse only complete wheels before applying fit.
		vec3 delta=abs(VERTEX)-axle;
		if (UV.x>.5 && abs(delta.x)<.11 && dot(delta.yz,delta.yz)<.106) {
			VERTEX=vec3(sign(VERTEX.x),1.,sign(VERTEX.z))*axle;
		}
		VERTEX=(fit*vec4(VERTEX,1.)).xyz;
		NORMAL=normalize(mat3(fit)*NORMAL);
	}
	float height=VERTEX.y;
	float bulb=step(.2,COLOR.a)*(1.-step(.4,COLOR.a));
	window=step(.4,COLOR.a)*(1.-step(.7,COLOR.a));
	patina=phase;
	if (factory) {
		bulb=(channel==2. || channel==3.)?1.:0.;
		window=channel==4.?1.:0.;
	}
	float show=smoothstep(-.115,.21,age+.035*height)*presence;
	float wave=sin(max(age,0.)*4.37+phase*6.28);
	float surge=smoothstep(-.06,.088,age)*(1.-smoothstep(.15,.52,age));
	float repeat_call=smoothstep(.39,.49,age)*(1.-smoothstep(.57,.78,age));
	// The syllables are common; the filament afterglows drift apart.
	float breath=.5+.5*sin(phase*6.283+max(0.,age)*(1.38+1.13*phase));
	float focus=surge+.44*repeat_call;
	paint=COLOR.rgb;
	sheet=vec3(km,show,step(.5,INSTANCE_CUSTOM.a));
	flicker=vec3(bulb,focus,breath);
	// Stretch each lamp just enough to keep its two filaments visible at
	// the horizon. The wheelbase never grows with the viewer's distance.
	vec2 pivot=vec2(sign(VERTEX.x)*.503,.527);
	float seat=smoothstep(.155,.79,height);
	relief=vec3(.26+.19*seat+.15*NORMAL.y+.055*NORMAL.x,(VERTEX.xy-pivot)/vec2(.186,.059));
	float flare=factory?0.:bulb*step(1.9,abs(VERTEX.z));
	VERTEX.xy+=(VERTEX.xy-pivot)*flare*(km*1.42+focus*.44);
	// The upper rig is rolled by PI. Complete its Y reflection here so
	// the printing, off-centre trim and speculars also mirror in the lake.
	if (INSTANCE_CUSTOM.a<.5) {
		VERTEX.x=-VERTEX.x;
		NORMAL.x=-NORMAL.x;
	}
	VERTEX.xz*=show;
	// The inner alpha pair (.25/.75) straddles asphalt. Keep the
	// original leap, then put each sole on the same longitudinal curve
	// as the road. Off the shoulder, both the drift and bob continue.
	float lift=0.;
	if (abs(INSTANCE_CUSTOM.a-.5)<.375) {
		wave*=1.-smoothstep(.21,.52,age);
		float x=MODEL_MATRIX[3].x-grade.x+MODEL_MATRIX[0].x*VERTEX.x+MODEL_MATRIX[2].x*VERTEX.z;
		float bend=max(abs(x)-grade.y,0.);
		lift=grade.z*bend*bend;
	}
	VERTEX.y=VERTEX.y*show+(1.-show)*(-1.13-.23*phase)+.045*wave+.34*surge-lift;
}

// A pressed steel wheel: bright rolled lip, twelve recessed vents,
// centre boss and four studs. All distances are in wheel-face radii.
vec3 hubcap(vec2 uv) {
	float r=length(uv);
	float aa=clamp(fwidth(r),.009,.09);
	float x=uv.x/max(.001,r);
	float c2=2.*x*x-1.;
	float c3=x*(2.*c2-1.);
	float c6=2.*c3*c3-1.;
	float vent=length(vec2(r-.72,.15*c6));
	float stud=length(vec2(r-.31,.16*c2));
	float dish=smoothstep(.49,.83,r);
	float lip=1.-smoothstep(.02,.03+aa,abs(r-.917));
	float boss=1.-smoothstep(.186,.205+aa,r);
	float edge=smoothstep(.961,1.,r);
	float reflection=clamp(.5+.46*uv.y-.27*uv.x,0.,1.);
	vec3 steel=mix(vec3(.263,.273,.287),vec3(.68,.65,.576),reflection);
	steel*=.86+.18*dish-.46*edge;
	steel+=vec3(.32,.36,.38)*(lip+.53*boss);
	steel=mix(vec3(.055,.051,.047),steel,smoothstep(.066-aa*.45,.081+aa*.5,vent));
	steel*=.35+.65*smoothstep(.04,.064+aa,stud);
	return steel;
}

void fragment() {
	float focus=flicker.y;
	float heat=smoothstep(.44,.98,flicker.z);
	// The first knock drains the lamps from the horizon back to the ear.
	float dark=smoothstep(8.98,9.22,elapsed+.456*sheet.x);
	float haze=smoothstep(.014,.162,sheet.x);
	vec3 cold=vec3(.041,.105,.146);
	vec3 ink;
	if (channel==-2.) {
		ink=hubcap(UV)*(.86+.16*patina+.13*focus)*(1.-.62*dark);
	} else if (channel==-3.) {
		float core=1.-smoothstep(.06,1.,dot(UV,UV));
		ink=paint*(.55+.62*core)*(.38+.16*patina+.55*heat+1.38*focus)*(1.-.93*dark);
	} else if (channel<0.) {
		// Keep black type and the brass border out of the lamp bloom.
		// Cap the mip before neighbouring signs bleed through at distance.
		float lod=clamp(log2(max(1.,-VERTEX.z*1.48)),0.,4.6);
		vec3 label=textureLod(car_atlas,UV,lod).rgb;
		if (!OUTPUT_IS_SRGB) { label=sqrt(max(label,vec3(0.))); }
		float lamp=(.85+.16*heat+.18*focus)*(1.-.36*haze)*(1.-.84*dark);
		ink=label*lamp+vec3(.058,.042,.019)*label.r;
	} else {
		vec3 pigment=paint;
		if (factory) {
			vec3 raw=texture(car_atlas,UV).rgb;
			pigment=OUTPUT_IS_SRGB?raw:sqrt(max(raw,vec3(.0)));
			if (channel==1.) { pigment=vec3(.95,.647,.166)*paint.b; }
			if (channel==2.) { pigment=vec3(1.,.11,.033)*(.68+.44*pigment.r); }
			if (channel==3.) { pigment=vec3(1.,.891,.64)*(.61+.54*pigment.r); }
		}
		float facing=clamp(abs(dot(NORMAL,VIEW)),0.,1.);
		float bevel=(1.-facing)*(1.-facing);
		vec3 ray=reflect(-VIEW,NORMAL);
		// A cool grazing strip across the glass and a much thinner
		// sodium highlight on lacquer. The sill stays in occlusion.
		// Broader, softer reflections on the low-poly stamped bonnet
		// keep the tiny triangular normal changes out of the silhouette.
		bool lacquer=factory && channel==1.;
		float arc=(lacquer?7.:12.)*(abs(ray.y)-.37-.1*patina);
		float gleam=1./(1.+arc*arc);
		float exposure=relief.x+.115*patina+.16*focus;
		vec3 body=pigment*exposure+cold*(.09+bevel*.45);
		body+=vec3(.57,.36,.142)*gleam*(.105+.25*focus+.046*heat);
		body+=vec3(.42,.61,.74)*(.18*bevel+(lacquer?.092:.24)*gleam*gleam*facing);
		vec3 pane=vec3(.018,.043,.069)+vec3(.27,.38,.45)*(.47*gleam+.4*bevel+.14*abs(ray.x));
		body=mix(body,pane,window);
		body=mix(body,cold,clamp(.29*haze+sheet.x*.61,0.,.79));
		float power=.25+.14*patina+(.42+.32*patina)*heat+1.43*focus;
		if (!factory && flicker.x>.5) {
			// Twin pools inside a smoked lens, merging beyond the mid rows.
			vec2 pair=abs(relief.yz);
			pair.x=(pair.x-.49)*2.;
			float core=1.-smoothstep(.11,1.,dot(pair,pair));
			power*=mix(.28+.97*core,.8,smoothstep(.065,.19,sheet.x));
		}
		vec3 filament=pigment*power*(1.-.29*haze);
		filament=mix(filament,body*.17,dark);
		ink=mix(body*(1.-.5*dark),filament,flicker.x);
	}
	ink*=sheet.y*mix(vec3(.57,.68,.79),vec3(1.),sheet.z);
	ALBEDO=OUTPUT_IS_SRGB?ink:ink*ink;
}
