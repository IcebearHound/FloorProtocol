shader_type spatial;
uniform float bleed : hint_range(0., 1.) = 0.;

void fragment() {
	vec2 at = (UV - .5) * 2.;
	float a = atan(at.y, at.x);
	float radius = .638 + .025 * sin(3.*a) - .009 * cos(9.*a) - .005 * sin(23.*a);
	float grain = fract(sin(dot(floor(UV*361.),vec2(17.4,42.1))) * 4132.);
	float old = abs(length(at) - radius) - (.036 + .012 * cos(5.*a) + .018 * grain);
	vec2 p = at - vec2(-.034,.027);
	float theta = atan(p.y,p.x);
	float ring = abs(length(p*vec2(.96,1.06)) - .426 - .025 * sin(3.*theta) - .006 * cos(17.*theta));
	float fresh = ring - (.048 + .012 * sin(theta*7.) + .009 * grain);
	float tip = .405 + bleed * .377;
	float trail = abs(at.x - .097 + .01 * sin(at.y*17.)) - .017;
	float tear = min(max(trail, abs(at.y - (tip+.405)*.5) - (tip-.405)*.5), length((at-vec2(.092,tip))*vec2(1.,.8)) - .037);
	fresh = min(fresh,tear);
	if (min(fresh,old)>0.) { discard; }
	ALBEDO = fresh<.0 ? vec3(.038,.008,.006) : vec3(.018,.021,.019) * (.75 + grain);
	ROUGHNESS = fresh<.0 ? .17 : .86;
	float shine = 1. - smoothstep(.0,.016,length(at - vec2(.081,tip-.015)));
	EMISSION = vec3(.76,.58,.45) * shine;
}
