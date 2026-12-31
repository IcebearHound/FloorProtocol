uniform vec4 hair_color : source_color;

// Phases are in radians on the comb, not in pixels. Lose the fine
// striations first, before they can alternate with the pixel grid.
float filament(float phase) {
	return sin(phase)*(1.-smoothstep(1.1,3.08,fwidth(phase)));
}

void fragment() {
	float u = UV.x;
	float t = UV.y;
	// groom.py supplies a dark cap (0), broad locks (.55) and fine wisps
	// (1). UV.x runs across a strip in mm. Keep the original silhouette
	// and root dye; resolve individual fibres only in a close portrait.
	float wisp = step(.8,UV2.y);
	float edge = abs(UV2.x);
	float detail = 1.-smoothstep(1.45,3.65,-VERTEX.z);
	float silver = smoothstep(.135,.23,hair_color.g);
	float root = smoothstep(.02,.33,t);
	float taper = .26*smoothstep(.72,1.,t);
	float variation = 1.;
	float sheen = 0.;
	if (detail>0.) {
		// On the scalp t is latitude. Only the locks carry a 0..1
		// root-to-tip coordinate; cap density is baked in COLOR.r.
		float base = mix(smoothstep(.26,.39,COLOR.r),root,step(.5,UV2.y));
		float bend = sin(.53*u + 6.1*t);
		float strand = u + .36*bend + .15*sin(11.*t-u*.29);
		float channel = strand*2.12 + .63*sin(.89*u-3.7*t);
		float bundle = filament(channel);
		float split = filament(5.47*strand + .84*sin(channel) + 1.6*t);
		float silk = filament(11.92*strand - .58*bend + 2.7*t);
		float ridge = .48*split+.31*bundle+.21*silk;
		// Relax the tube normal baked into each strip, then roll the
		// smaller groups across it. No extra shell, tangent map or pass.
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 lateral = dx*dFdy(t)-dy*dFdx(t);
		lateral *= sign(dFdx(u)*dFdy(t)-dFdy(u)*dFdx(t));
		lateral -= NORMAL*dot(NORMAL,lateral);
		lateral /= max(length(lateral),.0000001);
		vec3 along = cross(NORMAL,lateral);
		float arc = (.245+.044*silver)*UV2.x;
		float roll = (.108*ridge+.047*bundle)*(1.-.56*wisp);
		NORMAL = normalize(NORMAL + lateral*((roll-arc)*detail*(FRONT_FACING ? 1. : -1.)));
		// A grazing view along the fibre suppresses the highlight. The
		// actual light still shades the normal; never paint a white stripe.
		float lobe = 1.-smoothstep(.18,.86,abs(dot(VIEW,along)));
		float wave = filament(9.1*t + .41*u + .83*bend);
		sheen = detail*base*lobe*(.6+.28*wave+.12*ridge)*(1.-.54*wisp);
		float dark = 1.-smoothstep(.018,.092,hair_color.g);
		float breakup = .16*bundle+.19*split+.125*silk+.061*bend;
		variation += detail*((.94+.17*wave+.26*dark)*breakup + .21*dark*base);
		variation = mix(variation,min(variation,1.13),silver);
		// The same chart spans a 12 mm lock and the last 0.2 mm of a
		// flyaway. End an unresolved tip rather than leave isolated dots
		// over the brow. No random alpha test or screen-space dither.
		vec2 across = vec2(dFdx(UV2.x),dFdy(UV2.x));
		float thin = smoothstep(1.8,4.2,length(across));
		float ends = max(1.-smoothstep(.02,.24,t),smoothstep(.62,.96,t));
		float trim = .095+.074*bend+.052*wave+.17*ends;
		trim += wisp*(.064+.14*(1.-root)) + .89*ends*thin;
		taper += detail*trim;
	}
	if (UV2.y>.5 && edge+taper>.982) discard;
	if (COLOR.g<.5) {
		// These short over-combs carry the same outward volume normal
		// on both faces. Undo the two-sided flip at the fold and keep
		// the visible underside grazing, not facing away from the eye.
		vec3 outer = FRONT_FACING ? NORMAL : -NORMAL;
		NORMAL = normalize(outer + VIEW*max(0.,.12-dot(outer,VIEW)));
	}
	float body = (.76+.24*root)*(1.-.092*edge*edge);
	float tone = COLOR.r;
	if (UV2.y>.5) {
		// Retain the baked dark root. Pull the palest flyaways towards
		// the body colour rather than adding white on top of silver.
		tone = mix(tone,min(tone,.42*(.74+.26*root)),silver*(.41+.24*wisp));
	}
	ALBEDO = hair_color.rgb * (2.12*tone*body*variation) * (1.+.079*sheen);
	ROUGHNESS = .712+.062*silver-(.155-.063*silver)*sheen;
	SPECULAR = .122-.034*silver+(.116-.074*silver)*sheen;
	RIM = .023-.009*silver;
	RIM_TINT = .93;
}
