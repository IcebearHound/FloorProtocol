uniform vec4 hair_color : source_color;

float fibre(float u) {
	float p = fract(floor(u)*.1031);
	p *= p+33.33;
	return fract(p*(p+p));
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
		// The original ribbons have rounded normals across their full
		// width. Relax the transverse arc so a rim light doesn't pick out
		// a row of separate metallic tubes, especially on silver hair.
		vec3 lateral = dFdx(VERTEX)*dFdy(t)-dFdy(VERTEX)*dFdx(t);
		lateral *= sign(dFdx(UV2.x)*dFdy(t)-dFdy(UV2.x)*dFdx(t));
		lateral -= NORMAL*dot(NORMAL,lateral);
		lateral /= max(length(lateral),.0000001);
		float arc = (.17+.078*silver)*detail*UV2.x*(FRONT_FACING ? 1. : -1.);
		NORMAL = normalize(NORMAL - lateral*arc);
		float bend = sin(.53*u + 6.1*t);
		float strand = u + .33*bend + .12*sin(11.*t-u*.29);
		float width = fwidth(strand);
		float fine = (fibre(3.1*strand)-.5)*(1.-smoothstep(.17,.58,width));
		float bunch = (fibre(strand*1.19)-.5)*(1.-smoothstep(.49,1.31,width));
		float sweep = 10.4*t + .37*u + .88*bend;
		float wave = sin(sweep)*(1.-smoothstep(.71,2.5,fwidth(sweep)));
		// Interrupt the bright part of a strand along its length; neither
		// the ends nor exposed roots on the forehead form a hard comb.
		sheen = detail*root*(.5+.5*wave)*(.73+.36*fine)*(1.-.67*wisp);
		variation += detail*((.36*fine+.23*bunch)*(.82+.26*wave)+.061*bend);
		taper += detail*(.18*bunch + wisp*(.21+.36*(1.-root)));
	}
	if (UV2.y>.5 && edge+taper>.982) discard;
	float body = (.76+.24*root)*(1.-.092*edge*edge);
	float tone = COLOR.r;
	if (UV2.y>.5) {
		// Retain the baked dark root. Pull the palest flyaways towards
		// the body colour rather than adding white on top of silver.
		tone = mix(tone,min(tone,.42*(.74+.26*root)),silver*(.41+.24*wisp));
	}
	ALBEDO = hair_color.rgb * (2.12*tone*body*variation) * (1.+.079*sheen);
	ROUGHNESS = .712+.062*silver-.092*sheen;
	SPECULAR = .122-.034*silver+.042*sheen;
	RIM = .023-.009*silver;
	RIM_TINT = .93;
}
