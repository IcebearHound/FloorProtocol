shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D dirt : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float reached = -1.0;
uniform float linger = 0.0;
uniform float spill = .0;

// Local metres along the sightline. The two impressions are mirrored
// left / right, and a split heel points TOWARD the red door.
float sole(vec2 uv, float grain) {
	vec2 toe = (uv - vec2(.003, .045)) / vec2(.054, .089);
	vec2 heel = (uv + vec2(.011, .094)) / vec2(.043, .051);
	float shape = min(length(toe), length(heel));
	float aa = max(fwidth(shape), .09);
	float print = 1. - smoothstep(.92 - aa, .92 + aa, shape + (grain - .5) * .36);
	float rib = smoothstep(.1, .25, abs(fract((uv.y+abs(uv.x)*.57)*44.)-.5));
	return print * mix(.66 + rib*.34, .83, min(1., aa*3.));
}

void fragment() {
	vec2 p = vec2((UV.x - .5) * 5.4, UV.y * 5.1);
	float grime = texture(dirt, p*.49).g;
	float fleck = texture(dirt, p*vec2(2.67,1.86)).r;
	vec2 w = vec2(grime, fleck)-.5;

	// Dark under the jamb, thin toward the lift. Leave the terrazzo
	// joints beneath the water; the glaze doesn't replace the floor.
	vec2 under = vec2(max(abs(p.x)-.91, 0.), p.y);
	float base = exp(-length(under)*2.05);
	float wet = (1.-smoothstep(.0, 1.78, length((p+vec2(.12,0.))*vec2(1.,.37))+.45*w.x));
	float ao = .58*base+.43*wet;
	float n = clamp(round((p.y-.53)/.589), 0., 6.);
	float side = mod(n,2.)*2.-1.;
	vec2 at = p-vec2(side*.105 + smoothstep(2.,6.,n)*.29, .53 + n*.589);
	at.x *= side;
	at.x -= at.y*.145;
	float mark = sole(at, fleck) * smoothstep(n-.01,n+.21,reached) * linger;
	float boundary = smoothstep(0.,.032,p.y)*(1.-smoothstep(4.69,5.03,p.y))*(1.-smoothstep(2.38,2.67,abs(p.x)));
	float alpha = clamp(ao + .79*mark, .0,.93)*boundary;

	vec3 stone = vec3(.048,.066,.065) * (1.+w.y*.34);
	ALBEDO = mix(stone,vec3(.009,.012,.009), mark);
	ROUGHNESS = .40-.18*wet+w.x*.23;
	SPECULAR = .67;
	ALPHA = alpha;
	float streak = exp(-abs(p.x+w.x*.32)*5.8-p.y*.47);
	EMISSION = vec3(.39,.026,.008) * spill * streak * (1.-mark) * (.76+w.y);
}
