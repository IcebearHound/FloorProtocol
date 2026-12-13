shader_type canvas_item;
render_mode unshaded;

// Three pieces of one emulsion. The perforations, exposure line and grain
// move with their strip, never with the viewing glass over it.
uniform sampler2D second_print : source_color, filter_linear;
uniform vec3 advance = vec3(0.0);
uniform float wash = 0.0;

float grain(vec2 p) {
	return fract(52.982 * fract(dot(floor(p * 416.), vec2(.06711, .00584))));
}

void fragment() {
	int strip = min(2, int(UV.x * 3.));
	float x = fract(UV.x * 3.);
	vec2 p = vec2(UV.x, fract(UV.y + advance[strip]));
	vec3 original = texture(TEXTURE, p).rgb;
	vec3 double_exposure = texture(second_print, p).rgb;
	float bath = 1.0 - smoothstep(-.03, .03, p.y + .05 - wash * 1.1);
	vec3 photo = mix(original, double_exposure, bath);
	float luma = dot(photo, vec3(.27, .64, .09));
	float v = smoothstep(.04, .94, luma) * .93 + .06;
	v += (grain(p) - .5) * .085 + sin(p.y*722.) * .015;
	v *= 1.0 - .58 * dot(p-.5,p-.5);
	vec3 hi = mix(vec3(.96,.87,.68), vec3(1.,.57,.37), bath);
	vec3 lo = mix(vec3(.032,.106,.112), vec3(.14,.037,.02), bath);
	vec3 ink = mix(lo, hi, clamp(v,0.,1.));
	// Edge prints join up when all three pieces are in register.
	float mark = abs(p.y-.465);
	if (mark<.004 && (x<.18 || x>.82)) ink=vec3(1.,.31,.12);
	if (abs(p.y-.90)<.0025 || abs(p.y-.06)<.0025) ink=hi*.79;
	if (p.y<.037 || p.y>.963) {
		ink = abs(fract(p.x*18.)-.5)<.30 && abs(p.y-.5)>.474 && abs(p.y-.5)<.49 ? vec3(.58,.48,.34) : vec3(.05,.055,.046);
	}
	if (x<.009 || x>.991) ink*=.17;
	ink+=vec3(.85,.47,.15)*max(0.,1.-abs(p.y+.05-wash*1.1)*27.);
	COLOR=vec4(ink,1.);
}
