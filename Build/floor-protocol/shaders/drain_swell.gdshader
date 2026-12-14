shader_type spatial;
// The real shallow floor plane. Reflect the fittings locally; no screen copy,
// second camera or view-dependent cut at the edge of the frame.
varying vec2 here;
uniform vec3 wake = vec3(0.,0.,-10.);
uniform vec3 trail = vec3(0.,0.,-10.);
uniform float clock;

void vertex() {
	here = VERTEX.xz;
}

vec2 wave(vec3 strike) {
	vec2 offset = here - strike.xy;
	float age = clock - strike.z;
	float r = length(offset);
	float edge = r - age * .84;
	float envelope = (1. - smoothstep(.04,.23,abs(edge))) * (1. - smoothstep(.05,1.32,age));
	return offset / max(.024,r) * sin(edge * 57.) * envelope;
}

void fragment() {
	vec2 p = here;
	vec2 disturbance = wave(wake) + wave(trail);
	vec2 drift = sin(p * vec2(14.,29.) + sin(p.yx * 8. - TIME) + TIME * .73)
			+ .55 * sin(p * 61. + p.yx * 18. - TIME * 1.26);
	vec2 slope = drift * .009 + .092 * disturbance;
	vec3 normal = normalize(vec3(slope.x, 1., slope.y));
	NORMAL = mat3(VIEW_MATRIX) * normal;
	vec3 ray = reflect(mat3(INV_VIEW_MATRIX) * -VIEW, normal);
	vec3 reflection = vec3(.017,.028,.032);
	float wall = sign(ray.z);
	float hit = (1.34 - p.y * wall) / max(.001,abs(ray.z));
	vec2 tile = vec2(p.x,0.) + ray.xy * hit;
	// Dark joints and lamp streaks break up as the boards take weight.
	vec2 grid = abs(fract(tile * vec2(4.,5.)) - .5);
	reflection *= 1. - .32 * smoothstep(.41,.49,max(grid.x,grid.y));
	float strip = abs(abs(tile.x) - 2.12);
	float cold = abs(tile.x);
	vec2 bulb = vec2(min(strip,cold), tile.y - .56) * vec2(2.6,11.);
	vec3 tint = cold < strip ? vec3(.25,.71,.75) : vec3(1.,.442,.083);
	reflection += tint * (.21 / (1. + dot(bulb,bulb)) + .61 * (1. - smoothstep(.67,1.,length(bulb))));
	vec2 top = p + ray.xz * 3. / max(ray.y,.001);
	reflection += vec3(.15,.19,.18) * (1. - smoothstep(.05,.38,abs(top.y))) * (1. - smoothstep(.4,1.,abs(top.x)));
	float lip = smoothstep(.46,.61,abs(p.y));
	float sheen = .27 + pow(1. - clamp(dot(NORMAL,VIEW),0.,1.),3.) * .73;
	vec3 bottom = vec3(.013,.033,.031) * (.48 + lip * .52 + .09 * drift.y);
	vec3 glint = reflection * sheen * lip + vec3(.046,.075,.081) * length(disturbance);
	ALBEDO = OUTPUT_IS_SRGB ? pow(bottom,vec3(.455)) : bottom;
	EMISSION = OUTPUT_IS_SRGB ? pow(glint,vec3(.55)) : glint;
	METALLIC = .38;
	ROUGHNESS = .185;
}
