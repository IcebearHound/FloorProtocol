shader_type canvas_item;
render_mode unshaded;

// Worn type, not a noisy filter over the whole interface. The ink follows
// the lettering when the rail moves, including the little seal.
uniform float echo = 0.0;
varying vec2 paper;

float speck(vec2 p) {
	vec3 n = fract(p.xyx * vec3(.1031,.1030,.0973));
	n += dot(n,n.yzx+33.33);
	return fract((n.x+n.y)*n.z);
}

void vertex() {
	paper = VERTEX;
}

void fragment() {
	float grit = speck(floor(paper*1.15));
	float fiber = speck(floor(paper*vec2(.21,1.6)));
	float spot = smoothstep(.91,1.,grit*.46+fiber*.54);
	float stain = smoothstep(.26,.73,fract(paper.y*.0037+paper.x*.0013));
	COLOR.a *= (1.-.86*spot)*(.83+.17*grit);
	COLOR.rgb *= 1.-.11*fiber;
	COLOR.rgb = mix(COLOR.rgb,vec3(.81,.078,.038),echo*stain);
}
