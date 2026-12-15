shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

// Both the close-up lens (transparent viewport) and the world use this
// surface. It never samples the screen behind the hands.
uniform sampler2D dew : hint_default_black, filter_linear_mipmap, repeat_enable;
instance uniform float water_fill : hint_range(0.0, 1.0) = 1.0;
varying float distance_to_water;
varying vec3 body_pos;

void vertex() {
	body_pos = VERTEX;
	// Height relative to gravity, in the mould's metre frame. Account for
	// the shrinking head space as the bottle turns horizontal at the lip.
	vec3 up = normalize(vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y));
	float span = dot(vec2(abs(up.y), length(up.xz)), vec2(.095, .03));
	float offset = mix(-1.08, .672, water_fill) * span;
	distance_to_water = dot(VERTEX, up) - offset;
}

void fragment() {
	vec2 at = UV * 1.35;
	float bead = texture(dew, at).r;
	vec2 slope = vec2(texture(dew, at + vec2(.002,0.)).r,
	                  texture(dew, at + vec2(0.,.002)).r) - vec2(bead);
	vec3 n = normalize(NORMAL - 2.7 * (TANGENT * slope.x + BINORMAL * slope.y));
	NORMAL = n;
	float edge = pow(1.0 - clamp(dot(n,VIEW),0.,1.), 2.65);
	float wet = 1.0 - smoothstep(-.001, .001, distance_to_water);
	float lip = 1.0 - smoothstep(.0002,.0018,abs(distance_to_water+.00045));
	float thickness = smoothstep(.069,.093,abs(body_pos.y));
	// Long soft reflections along the ribs. Keep the mould transparent
	// at the shoulders so the level is legible, even against a dark sleeve.
	float streak = pow(clamp(1.0 - abs(n.x + .42*n.z + .21*n.y),0.,1.),19.);
	float gleam = clamp(.69*edge + .47*streak + .55*bead + .72*lip,0.,1.);
	vec3 clear = vec3(.46,.61,.69);
	vec3 spring = mix(vec3(.075,.24,.36),vec3(.26,.52,.68),
	                  clamp(body_pos.y*4. + .55,0.,1.));
	ALBEDO = mix(mix(clear,spring,wet),vec3(.84,.97,1.),gleam);
	ROUGHNESS = mix(.24,.115,gleam);
	SPECULAR = .72;
	ALPHA = clamp(.26 + .27*wet + .18*thickness + .65*gleam,.22,.97);
}
