shader_type spatial;
render_mode cull_back;
uniform sampler2D woodcut : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D courtyard : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float passing : hint_range(0.0,1.0) = 0.0;

// Only the second impression in the lower right is mobile. In particular,
// keep the first man's shoes, bag, lettering and the folds on the stock.
float cutout(vec2 at) {
	float h = clamp((at.y - .77) / .21, 0., 1.);
	float left_edge = .502 + h * .091 + smoothstep(.36,1.,h) * .036;
	float right_edge = .558 + h * .187;
	return smoothstep(left_edge - .009, left_edge + .007, at.x)
		* (1. - smoothstep(right_edge, right_edge + .016, at.x))
		* smoothstep(.758, .771, at.y) * (1. - smoothstep(.981, .997, at.y));
}

void fragment(){
	vec3 fixed_ink = texture(woodcut,UV).rgb;
	vec3 paper = mix(fixed_ink, texture(courtyard,UV).rgb, cutout(UV));
	// His first two steps are barely perceptible. The last leaves the paper.
	float tread = passing * 3.;
	float distance_walked = (floor(tread) + smoothstep(.09,.90,fract(tread))) / 3.;
	vec2 offset = vec2(.158,.25) * distance_walked;
	offset.x += sin(tread * 3.14159) * .008;
	vec2 last = UV - offset;
	vec3 print_color = texture(woodcut,last).rgb;
	vec3 background = texture(courtyard,last).rgb;
	float pigment = cutout(last) * smoothstep(.035,.34, background.r - print_color.r);
	ALBEDO = mix(fixed_ink,mix(paper,print_color,pigment),smoothstep(0.,.065,passing)) * vec3(1.0,.99,.96);
	ROUGHNESS = .88;
	SPECULAR = .21;
}
