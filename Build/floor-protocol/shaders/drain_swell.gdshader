shader_type spatial;
// The real shallow floor plane. Reflect the fittings locally; no screen copy,
// second camera or view-dependent cut at the edge of the frame.
varying vec2 here;
uniform vec3 wake = vec3(0.,0.,-10.);
uniform vec3 trail = vec3(0.,0.,-10.);
uniform float clock;
// Left/right metre offsets, height fraction, signed door displacement.
// Reset as soon as the passengers vanish; the physical route owns this plane.
uniform vec4 passing=vec4(0.);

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
	if (passing.z>.001) {
		float crossing=(1.134-p.y*wall)/max(.001,abs(ray.z));
		vec2 image=vec2(p.x,0.)+ray.xy*crossing;
		float offset=wall<0.?passing.x:passing.y;
		float x=abs(mod(-wall*image.x-offset+3.5,7.)-3.5);
		float open=max(.0,passing.w*wall);
		float gap=1.-smoothstep(.0,.048,x-.476*open);
		float hatch=x-.476*open;
		float frame=hatch<.69?abs(hatch-.345)-.244:abs(mod(x-.69,1.405)-.7025)-.601;
		float window=(1.-smoothstep(-.055,.039,frame))*(1.-smoothstep(.438,.525,abs(image.y-1.417)));
		vec3 side=mix(vec3(.008,.034,.029),vec3(.206,.195,.131),smoothstep(.68,.76,image.y));
		side+=vec3(.24,.057,.011)*(1.-smoothstep(.028,.065,abs(image.y-.63)));
		side=mix(side,vec3(.024,.054,.056),max(window,gap));
		side+=vec3(.233,.165,.083)*window*(1.-smoothstep(.022,.089,abs(image.y-1.91)));
		float reveal=(1.-smoothstep(2.91,3.02,abs(image.x)))*smoothstep(.01,.1,crossing);
		reveal*=1.-smoothstep(2.23*passing.z,2.31*passing.z+.04,image.y);
		reflection=mix(reflection,side,reveal*passing.z);
	}
	float lip = smoothstep(.46,.61,abs(p.y));
	float sheen = .27 + pow(1. - clamp(dot(NORMAL,VIEW),0.,1.),3.) * .73;
	vec3 bottom = vec3(.013,.033,.031) * (.48 + lip * .52 + .09 * drift.y);
	vec3 glint = reflection * sheen * lip + vec3(.046,.075,.081) * length(disturbance);
	ALBEDO = OUTPUT_IS_SRGB ? pow(bottom,vec3(.455)) : bottom;
	EMISSION = OUTPUT_IS_SRGB ? pow(glint,vec3(.55)) : glint;
	METALLIC = .38;
	ROUGHNESS = .185;
}
