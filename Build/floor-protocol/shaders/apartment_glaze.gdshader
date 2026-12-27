shader_type spatial;
// One ribbon per wall, not one instance per tile. UV.x is the bond in
// courses, UV.y follows the skirt; UV2.x stays plumb on a flight of stairs.
uniform sampler2D porcelain : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D oxide : source_color, filter_linear_mipmap, repeat_enable;

float kiln(vec3 key) {
	vec3 a = fract(key * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float line(float d, float width, float aa) {
	return 1.0 - smoothstep(width-aa, width+aa, abs(d));
}

void fragment() {
	float y = UV.y;
	vec2 grid = vec2(UV.x, (UV2.x - .11) / .19);
	vec2 tile = fract(grid);
	vec2 step_x = dFdx(grid);
	vec2 step_y = dFdy(grid);
	vec2 edge = min(tile, 1.-tile);
	vec2 px = clamp(fwidth(grid), vec2(.0005), vec2(.16));
	float aa = clamp(fwidth(y)*.52, .0003, .024);
	float seed = kiln(vec3(floor(grid), floor(UV2.y+.5)));
	float slot = floor(seed*8.);
	// The one cracked ivory square in the atlas is an occasional repair,
	// not an identical fracture every few tiles.
	if (slot == 2. && fract(seed*64.) < .87 && y >= .68) {
		slot = 4.;
	}
	vec2 cell = vec2(mod(slot,4.), floor(slot*.25) + (y < .68 ? 2. : 0.));
	vec2 flip = vec2(fract(seed*17.) < .5 ? 1. : -1., -1.);
	vec2 inset = min(vec2(.21), px * .52 + .003);
	vec2 uv = (cell + .5 + (clamp(tile,inset,1.-inset)-.5)*flip) * .25;
	vec3 body = textureGrad(porcelain, uv, step_x*flip*.25, step_y*flip*.25).rgb;
	vec3 patina = texture(oxide, vec2(UV.x*.39,UV2.x*2.3)).rgb;
	if (OUTPUT_IS_SRGB) {
		body *= body;
		patina *= patina;
	}
	float ageing = patina.g-.32;
	vec2 joints = 1.-smoothstep(vec2(.006)-px*.48, vec2(.006)+px*.48, edge);
	float grout = max(joints.x,joints.y);
	float curve = smoothstep(.002,.044,min(edge.x,edge.y));
	float variance = .83 + .14*fract(seed*13.71);
	body *= variance * mix(.74,1.,smoothstep(.11,.35,y)) * (.91+.09*curve);
	body = mix(body,vec3(.22,.201,.161)*(.77+ageing),grout*.79);

	// Rounded bottle-green cap, string course and a thin aged brass bead.
	float band = min(abs(y-.11),min(abs(y-.68),abs(y-1.06)));
	float shoulder = max(line(band,.011,aa),smoothstep(1.046,1.053,y));
	float foot = 1. - smoothstep(.103-aa,.103+aa,y);
	float bead = line(min(abs(y-.114),min(abs(y-.684),abs(y-1.064))),.0022,aa) * min(1.,.004/aa);
	vec3 trim = mix(vec3(.039,.159,.131),vec3(.023,.054,.045),foot);
	trim *= .93 + .78*ageing;
	body = mix(body, trim, max(foot,shoulder));
	body = mix(body,vec3(.41,.30,.155)*(1.+ageing),bead);
	body *= mix(.63,1.,smoothstep(.0,.09,y));
	float depth = .00145*curve - .00042*grout + .00076*bead;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 relief = dx*dFdx(depth)/max(dot(dx,dx),1e-8) + dy*dFdy(depth)/max(dot(dy,dy),1e-8);
	NORMAL = normalize(NORMAL - relief * (1.-smoothstep(.04,.14,max(px.x,px.y))));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(max(body,vec3(0.))) : body;
	METALLIC = .54 * bead;
	ROUGHNESS = clamp(.34 + .038*seed + .33*grout + .14*foot + .065*ageing,.28,.79);
	SPECULAR = .34;
}
