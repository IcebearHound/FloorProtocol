uniform vec4 hair_color : source_color;

float fibre(float u) {
	float p = fract(floor(u)*.1031);
	p *= p+33.33;
	return fract(p*(p+p));
}

void fragment() {
	float u = UV.x;
	float t = UV.y;
	float flow = u * 1.26 + .25 * sin(t * 7. + u);
	float resolve = 1. - smoothstep(1.3, 4., fwidth(flow));
	float fine = mix(.5, fibre(flow), resolve);
	float wide = mix(.5, fibre(u * .6), 1.-smoothstep(.8,4.,fwidth(u*.6)));
	float thread = mix(.5, fibre(u*4.8), 1.-smoothstep(2.,6.,fwidth(u*4.8)));
	float variation = 1. + .42 * (thread - .5) + .52 * (fine - .5) + .26 * (wide - .5);
	float edge = abs(UV2.x);
	if (UV2.y > .5 && edge + .36 * (fine-.5) + .26 * smoothstep(.72,1.,t) > .97) {
		discard;
	}
	// The silver cut has dark roots and occasional bright guard hairs.
	// Vary along the comb as well as across it, so the swept cards do
	// not read as parallel, uniformly outlined tubes.
	float silver = smoothstep(.135,.23,hair_color.g);
	float lock = sin(u*.44 + t*2.7 + .81*sin(t*3.2+.27*u));
	float body = (.63+.37*smoothstep(.0,.36,t))*(1.-.27*edge*edge);
	float tuft = body*(1.+.165*lock);
	float white = smoothstep(.79,.99,fine)*.23;
	// Keep dark partings and fine flyaways distinct under the ceiling
	// light. Bands run along each lock, not across the skull in screen UV.
	float root = smoothstep(.02,.33,t);
	float sweep = t*8.1+.014*u+.76*lock;
	float sheen = (.5+.5*cos(sweep))*(1.-smoothstep(.55,2.6,fwidth(sweep)));
	float crown = (.79+.21*root)*(1.-.13*edge*edge)*(1.+.086*lock*resolve);
	ALBEDO = hair_color.rgb * variation * COLOR.r * 2.12 * mix(crown,tuft+white,silver);
	ROUGHNESS = .585 + .125*wide - .13*sheen - .027*silver;
	SPECULAR = .159*variation+.024*silver*body+.049*sheen*root;
	RIM = .039 + .049*root*edge*edge;
	RIM_TINT = .82;
}
