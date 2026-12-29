shader_type spatial;

// Each prop is a single surface. RGB carries the finish tint, A the material
// index. Sample the actual tabletop's UV island for the matching cut timber.
uniform sampler2D wood : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float knock_age = 1.0;
varying vec3 prop_position;
varying flat float finish_id;

void vertex() {
	prop_position = VERTEX;
	finish_id = round(COLOR.a * 5.0);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(vec3(.04045), COLOR.rgb));
	}
}

void fragment() {
	vec3 tint = COLOR.rgb;
	ROUGHNESS = .61;
	if (finish_id < .5) {
		vec2 sample_at = vec2(.184 + .24 * (prop_position.y - .49) + .074 * prop_position.z, .628 - .235 * prop_position.x);
		float grain = texture(wood, clamp(sample_at, vec2(.067,.29), vec2(.3,.962))).r;
		tint *= clamp(.24 + 2.0 * grain, .45, 1.48);
		ROUGHNESS = .66 - .38 * grain;
	} else if (finish_id < 1.5) {
		ROUGHNESS = .84; // paper and cloth
	} else if (finish_id < 2.5) {
		ROUGHNESS = .31; // Bakelite
	} else if (finish_id < 3.5) {
		METALLIC = .63;
		ROUGHNESS = .38;
	} else if (finish_id < 4.5) {
		ROUGHNESS = .29; // enamel
	} else {
		// Only the tea catches the impulse. Keep the cup and its shadow planted.
		float r = length(prop_position.xz - vec2(-.025, 0.0)) / .043;
		float wave = (r - knock_age * 2.1) * 8.0;
		float echo = (r + knock_age * 2.1 - 2.0) * 8.0;
		float crest = (exp(-wave * wave) + .52 * exp(-echo * echo)) * (1.0 - knock_age);
		tint += vec3(.8, .49, .19) * crest;
		ROUGHNESS = .14 + crest * .28;
	}
	ALBEDO = tint;
	// The corridor bounces a little light into the recessed woodwork.
	EMISSION = tint * (OUTPUT_IS_SRGB ? .105 : .016);
}
