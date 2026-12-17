shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D condensation : filter_linear_mipmap, repeat_enable;
uniform sampler2D second_exposure : filter_linear, repeat_disable;
uniform float reveal : hint_range(0.,1.) = 0.;
uniform bool booth = false;

// Defocused platform lights refracted by rain on the far side of the glass.
float seed(vec2 cell) {
	vec3 a = fract(cell.xyx * vec3(.1083, .1031, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

vec3 drop(vec2 p, float t) {
	vec2 tile = floor(p);
	float n = seed(tile);
	vec2 d = fract(p) - vec2(.15 + .7 * n, .5 + .27 * sin(43. * n + t));
	d.x += .015 * sin(p.y * 44. + n * 6.);
	float radius = .015 + .085 * n;
	float head = 1. - smoothstep(.42, 1., length(d * vec2(1., 1.9)) / radius);
	float run = (1. - smoothstep(0., radius * .5, abs(d.x))) * smoothstep(.0, .17, -d.y);
	return vec3(d * head + vec2(d.x, .0) * run, head + run * .55);
}

float halo(vec2 p) {
	return 1. / (1. + dot(p, p));
}

void fragment() {
	vec2 u = UV;
	vec3 water = drop(u * vec2(44., 11.) - vec2(0., TIME * .29), TIME * .31);
	water += drop(u * vec2(107., 28.) + vec2(5., -TIME * .07), .0);
	float patina = texture(condensation, u * vec2(1.48,1.04)).r;
	vec2 p = u + water.xy * vec2(.26,.31) + vec2(.003 * patina);
	p.x += .013 * sin(TIME * .39);
	p.y += p.x * .034;
	vec3 c = vec3(.012, .046, .062);
	// Canopy, pools of fluorescent light, and the line along the platform.
	float y = p.y - .34;
	float lights = abs(fract(p.x * 2.1 + .16) - .5);
	c *= .36 + .64 * smoothstep(-.08, .03, y);
	c += vec3(.42, .73, .78) * halo(vec2(max(.0, lights - .31) * 18., y * 118.));
	c += vec3(.09, .24, .26) * halo(vec2(lights * 2., y * 9.));
	c += vec3(.005, .051, .057) * halo(vec2(.0, (p.y - .67) * 8.));
	vec2 lamps = vec2(fract(p.x * 6.5) - .5, p.y - .594);
	float glow = seed(vec2(floor(p.x * 6.5), 1.));
	c += vec3(.92, .46, .14) * glow * halo(lamps * vec2(12., 47.));
	c += vec3(.12, .068, .022) * glow * halo(lamps * vec2(4., 9.));
	c *= 1. - .90 * smoothstep(.39, .468, abs(fract(p.x * 1.88 - .21) - .5));
	c += vec3(.24,.41,.46) * halo(vec2(.0, (p.y - .752) * 88.));
	c *= 1. - .82 * smoothstep(.77, .80, p.y);
	c += vec3(.52,.05,.016) * halo((p - vec2(.803, .48)) * vec2(76., 55.));
	c += vec3(.13,.02,.003) * halo((p - vec2(.803, .48)) * vec2(16., 11.));
	c += vec3(.085,.047,.017) * halo((u - vec2(.05, .32)) * vec2(5., 2.));
	c = mix(c * .86, vec3(.19,.26,.25), patina * .18);
	if (reveal > .001) {
		// The reflected watcher stays on the far side of the writing.
		vec2 q = u + .003 * vec2(patina,sin(TIME*1.44)) + .095 * water.xy;
		vec4 twin = texture(second_exposure,q);
		vec2 offset = vec2(.0035,.0021);
		vec4 haze = (texture(second_exposure,q+offset)+texture(second_exposure,q-offset)+
			texture(second_exposure,q+offset*vec2(-1.,1.))+texture(second_exposure,q+offset*vec2(-1.,1.)))*.25;
		float mask = smoothstep(.18,.32,q.y)*(1.-smoothstep(.65,.806,q.y));
		if (booth) mask *= smoothstep(.35,.65,q.x);
		vec4 behind = mix(haze,twin,.32);
		vec3 image = booth ? behind.rgb*vec3(.79,.57,.35) : vec3(.005,.009,.016);
		if (booth) {
			c = mix(c,image,reveal*mask*behind.a*.91);
		} else {
			// A pool of platform light separates the still silhouette from
			// the moving columns. The palm and strokes only catch the light.
			float lit = halo((q-vec2(.792,.47))*vec2(5.8,5.0));
			c += reveal * mask * lit * vec3(.12,.22,.23);
			float watcher = smoothstep(.51,.636,q.x) * behind.a;
			c = mix(c, image, reveal * mask * watcher * .86);
			float touch = max(0.,(twin.g*.68 + haze.g*.27) - .047);
			c += reveal * mask * touch * mix(vec3(.53,.86,.92),vec3(1.),patina);
		}
	}
	c = c * (1. - .6 * water.z) + max(.0, water.y) * vec3(1.4, 2.1, 2.2);
	c += (seed(floor(u * vec2(843., 550.))) - .5) * .014;
	ALBEDO = max(vec3(.002), c);
}
