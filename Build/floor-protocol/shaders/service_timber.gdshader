shader_type spatial;
// Cut from a single set of sleepers, in metres (the pallet UVs are for a wall).
uniform vec3 bridge;
varying vec3 here;

void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - bridge;
}

float stain(vec2 cell) {
	vec3 n = fract(cell.xyx * vec3(.1031,.1030,.0973));
	n += dot(n,n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float weather(vec2 p) {
	vec2 q = floor(p);
	vec2 t = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(stain(q), stain(q + vec2(1.,0.)), t.x),
			mix(stain(q + vec2(0.,1.)), stain(q + 1.), t.x), t.y);
}

void fragment() {
	vec2 p = here.xz;
	float plank = floor(p.x / .6);
	float cut = stain(vec2(plank, 0.));
	float edge = abs(p.x - plank * .6 - .3);
	float joint = smoothstep(.285, .299, edge);
	float damp = weather(p * vec2(9., 3.));
	p.x += cut * 3. + (damp - .5) * .023;
	float vein = weather(p * vec2(58., 4.));
	float detail = weather(p * vec2(320., 27.));
	float groove = .5 + .5 * sin(440. * p.x + 6. * vein + 2. * detail);
	groove = mix(groove, .5, smoothstep(.002, .008, fwidth(p.x)));
	float brightness = .41 + .32 * cut + .39 * vein + .29 * detail + .19 * groove;
	vec3 grain = mix(vec3(.18,.10,.051), vec3(.11,.096,.077), damp) * brightness;
	float wet = smoothstep(.49,.75,damp + .19 * detail);
	// Scuffed ochre edges and an open arrow pointing west, not back to the landing.
	vec2 q = vec2(here.x - .3 - 1.2 * floor((here.x + .3) / 1.2), abs(here.z));
	float arrow = (1. - smoothstep(.020,.028,abs(q.x + .067 - .75 * q.y))) * (1. - step(.155,q.y));
	float edge_paint = (1. - smoothstep(.017,.021,abs(q.y-.475))) * (1. - step(.261,edge));
	float wear = smoothstep(.23,.42,detail * .48 + vein * .31 + damp * .31);
	grain = mix(grain, vec3(.69,.32,.071), edge_paint * wear);
	grain = mix(grain, vec3(.78,.67,.43), arrow * wear * .78);
	float stud = length(vec2(edge - .219, q.y - .373));
	grain = mix(grain, vec3(.025,.019,.015), 1. - smoothstep(.014,.023,stud));
	float steel = 1. - smoothstep(.009,.013,stud);
	grain = mix(grain, vec3(.23,.208,.17), steel);
	vec3 timber = grain * (1. - joint * .84) * (1. - .36 * wet);
	ALBEDO = OUTPUT_IS_SRGB ? pow(timber, vec3(.455)) : timber;
	ROUGHNESS = mix(.79 - .19 * detail, .40, max(wet,steel));
	METALLIC = steel * .81;
}
