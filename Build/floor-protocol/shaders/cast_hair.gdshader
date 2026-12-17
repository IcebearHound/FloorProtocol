shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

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
	ALBEDO = hair_color.rgb * variation * COLOR.r * 2.12;
	ROUGHNESS = .54 + .16 * wide;
	SPECULAR = .158 * variation;
	RIM = .046;
	RIM_TINT = .82;
}
