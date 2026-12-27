shader_type canvas_item;
render_mode unshaded;

// Millimetre-sized fibres stay attached to the book, not to the screen.
// The darker facing sheet is printed on thinner, cooler stock.
float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 31.32);
	return fract((a.x + a.y) * a.z);
}
float stain(vec2 p) {
	vec2 i = floor(p);
	vec2 b = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(grain(i),grain(i+vec2(1.,0.)),b.x),
		mix(grain(i+vec2(0.,1.)),grain(i+1.),b.x), b.y);
}
void fragment() {
	vec2 p = UV * vec2(1120.,638.);
	float x = abs(p.x-560.);
	float y = min(p.y,638.-p.y);
	float edge = min(560.-x,y);
	float c = grain(floor(p*1.34))-.5;
	float pulp = stain(p/vec2(9.,3.))-.5;
	float clouds = stain(p*.017)-.5;
	float dirt = (1.-smoothstep(0.,40.,edge))*(.10+.12*clouds);
	float gutter = .42*exp(-x*.080) + .165*exp(-x*.026) - .078*exp(-abs(x-44.)*.049);
	float crease = .08*exp(-abs(x-8.-.7*pulp)*.8);
	vec3 ivory = mix(vec3(.914,.875,.766),vec3(.834,.823,.725),step(.5,UV.x));
	vec3 paper = ivory*(1. - dirt - gutter - crease + .061*c + .048*pulp + .067*clouds);
	float tide = abs(length((p-vec2(1018.,612.))*vec2(.66,1.))-81.+2.5*clouds+1.2*pulp);
	paper -= vec3(.075,.092,.108)*(1.-smoothstep(.3,2.8,tide));
	float freckle = smoothstep(.92,.98,stain(p*vec2(.66,.47)));
	paper -= vec3(.22,.24,.253)*freckle;
	COLOR = vec4(paper,1.)*COLOR;
}
