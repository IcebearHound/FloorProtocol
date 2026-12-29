shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Printed on the curved paper, behind the actual bamboo ribs. Across the
// back seam the only pattern is the thin gold band around the shade.
uniform float open_eye = 0.;
uniform float mourning = 0.;
uniform vec2 glance = vec2(0.);
uniform float breath = 0.;
varying vec3 shade;

void vertex() {
	shade = VERTEX;
}

float grain(vec2 p) {
	return fract(52.982 * fract(dot(floor(p), vec2(.0671,.00584))));
}

void fragment() {
	vec2 p = vec2(atan(shade.x,shade.z) * .93, shade.y * 3.55);
	float paper = .89+.09*cos(173.*p.y)+.065*grain(p*vec2(315.,182.));
	float ember = .56+.41*pow(max(0.,1.-abs(p.y)),.76)+.06*breath;
	vec3 vermilion = mix(vec3(.72,.068,.036),vec3(1.1,.41,.087),ember*ember);
	vec3 silk = mix(vermilion,vec3(.88,.95,.91),mourning)*ember;
	vec3 brass = mix(vec3(1.,.703,.232),vec3(.37,.41,.44),mourning);
	float border = abs(abs(p.y)-.633);
	silk = mix(silk,brass,.75*(1.-smoothstep(.008,.022,border)));

	// The two gold threads part like embroidered eyelids. A second, much
	// smaller blossom turns inside the iris instead of a glass highlight.
	float corner = max(0.,1.-pow(abs(p.x)*1.115,1.72));
	float lid = (p.y-.117*p.x*p.x+.048)/(p.y>.0 ? 1.07 : .88);
	float gap = abs(lid)-corner*.494*open_eye;
	float aa = max(.007,min(.065,fwidth(gap)));
	float rim = 1.-smoothstep(.74,.945,abs(p.x));
	float opening = rim*(1.-smoothstep(-aa,aa,gap))*smoothstep(.0,.16,open_eye);
	float thread = (1.-smoothstep(.013,.028+aa,abs(gap-.025)))*rim;
	float ink = (1.-smoothstep(.017,.055+aa,abs(gap)))*rim;
	silk = mix(silk,vec3(.19,.012,.023),ink*.91);
	silk = mix(silk,brass,thread*.89);

	vec2 q = p-glance*vec2(.39,.126)+vec2(0.,.042);
	float r = length(q);
	float a = atan(q.y,q.x);
	float fleck = .5+.5*sin(a*45.+sin(13.*a)*3.+r*12.);
	vec3 ivory = vec3(1.23,1.055,.73)*(.46+.54*smoothstep(.0,.17,-gap));
	vec3 iris = mix(vec3(.027,.007,.012),vec3(.58,.088,.017),fleck*.61);
	iris *= .4+.6*smoothstep(.12,.29,r);
	iris = mix(iris,vec3(.025,.005,.011),1.-smoothstep(.147,.171,r));
	iris += vec3(.96,.54,.12)*(1.-smoothstep(.004,.017,abs(r-.266)));
	iris += vec3(1.,.87,.59)*(1.-smoothstep(.010,.028,abs(r-.088-.024*cos(a*5.+breath*.6))));
	iris += vec3(1.,.97,.87)*(1.-smoothstep(.025,.061,length(q+vec2(.111,-.121))));
	vec3 eye = mix(iris,ivory,smoothstep(.315-aa,.315+aa,r));
	vec3 dye = mix(silk,eye,opening)*paper;
	ALBEDO = OUTPUT_IS_SRGB ? dye : pow(max(dye,vec3(.0)),vec3(2.2));
}
