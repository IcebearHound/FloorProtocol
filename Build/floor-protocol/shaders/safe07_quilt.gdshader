shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// The red crane sits over the ribs. Distances in metres from the centre
// of the spread; no TIME, so a paused shot freezes the tuck and reply too.
uniform sampler2D linen : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sleeper = 0.;
uniform float inhale = 0.;
uniform float touch = 0.;
uniform float side = 1.;
uniform float answer = 0.;

float bump(vec2 p, vec2 radius) {
	vec2 d = p / radius;
	return exp(-dot(d,d));
}

float profile(vec2 p) {
	float u = abs(p.x);
	float long_edge = smoothstep(.485,.591,u);
	float hem = smoothstep(.746,.813,abs(p.y));
	float field = (1.-hem)*(1.-long_edge);
	float crown = .798 - .214*long_edge - .085*hem;
	float pleat = .008*sin(22.*p.x+sin(14.*p.y)) + .005*cos(32.*p.y-13.*p.x);
	float turn = .034*bump(vec2(0.,p.y+.693+.015*sin(p.x*7.)),vec2(1.,.06));
	vec2 spine = p - vec2(.07*sin(4.*p.y) + answer*.096,0.);
	float shoulder = bump(spine+vec2(.0,.443),vec2(.263,.253));
	float hip = bump(spine,vec2(.246,.352));
	float knees = bump(spine-vec2(.094,.363),vec2(.152,.237));
	float heel = bump(spine-vec2(-.094,.534),vec2(.113,.168));
	float crease = sin(40.*u+11.*p.y+sin(13.*p.y));
	float form = (.246+.055*inhale)*shoulder + .147*hip + .138*knees + .065*heel;
	form += .017*crease*smoothstep(.09,.35,u);
	float dent = bump(p-vec2(side*.317,.297),vec2(.113,.147));
	float palm = bump(p+vec2(side*.281,.492),vec2(.112,.13));
	return crown + pleat + field*(turn + sleeper*form - .045*touch*dent + .137*answer*palm);
}

void vertex() {
	vec2 p = VERTEX.xz;
	UV = p/vec2(1.18,1.62)+.5;
	float y = profile(p);
	NORMAL = normalize(vec3(y-profile(p+vec2(.006,0.)),.006,y-profile(p+vec2(0.,.006))));
	VERTEX.y = y;
}

void fragment() {
	ALBEDO = texture(linen,UV).rgb;
	ROUGHNESS = .91;
	SPECULAR = .16;
	RIM = .14;
	RIM_TINT = .74;
}
