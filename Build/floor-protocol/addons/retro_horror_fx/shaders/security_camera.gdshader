shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float intensity : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float monochrome_amount : hint_range(0.0, 1.0, 0.01) = 0.82;
uniform int tint_mode : hint_range(0, 2, 1) = 0;
uniform float noise_amount : hint_range(0.0, 0.5, 0.005) = 0.12;
uniform float interference_amount : hint_range(0.0, 1.0, 0.01) = 0.22;
uniform float lens_distortion : hint_range(0.0, 0.22, 0.001) = 0.055;
uniform float zoom_amount : hint_range(0.0, 0.2, 0.001) = 0.025;
uniform float vignette_amount : hint_range(0.0, 1.0, 0.01) = 0.48;
uniform float signal_loss : hint_range(0.0, 1.0, 0.001) = 0.0;
uniform int quality_level : hint_range(0, 2, 1) = 1;

float hash(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453123);
}

float band_noise(float y, float speed, float scale) {
	return hash(vec2(floor(y * scale), floor(TIME * speed))) * 2.0 - 1.0;
}

void fragment() {
	vec2 original_uv = SCREEN_UV;
	vec2 uv = original_uv;
	vec2 centered = uv * 2.0 - 1.0;
	centered *= 1.0 + lens_distortion * dot(centered, centered);
	centered *= 1.0 - zoom_amount;
	uv = centered * 0.5 + 0.5;

	float coarse_band = band_noise(uv.y, 9.0, 34.0);
	float fine_band = band_noise(uv.y, 23.0, 180.0);
	float tear_strength = interference_amount * (0.0018 + signal_loss * 0.025);
	float tear_gate = step(0.68 - signal_loss * 0.4, hash(vec2(floor(uv.y * 48.0), floor(TIME * 12.0))));
	uv.x += (coarse_band * 0.7 + fine_band * 0.3) * tear_strength * tear_gate;
	uv.x += sin(uv.y * 38.0 + TIME * 7.0) * interference_amount * 0.0007;

	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec2 safe_uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec2 source_size = vec2(textureSize(screen_texture, 0));
	vec2 texel = 1.0 / max(source_size, vec2(1.0));
	float separation = interference_amount * 0.0015 + signal_loss * 0.008;

	vec3 processed;
	if (quality_level == 0) {
		processed = texture(screen_texture, safe_uv).rgb;
	} else {
		processed.r = texture(screen_texture, clamp(safe_uv + vec2(separation, 0.0), vec2(0.001), vec2(0.999))).r;
		processed.g = texture(screen_texture, safe_uv).g;
		processed.b = texture(screen_texture, clamp(safe_uv - vec2(separation, 0.0), vec2(0.001), vec2(0.999))).b;
		if (quality_level == 2) {
			vec3 neighbors = 0.25 * (
				texture(screen_texture, clamp(safe_uv + vec2(texel.x, 0.0), vec2(0.001), vec2(0.999))).rgb +
				texture(screen_texture, clamp(safe_uv - vec2(texel.x, 0.0), vec2(0.001), vec2(0.999))).rgb +
				texture(screen_texture, clamp(safe_uv + vec2(0.0, texel.y), vec2(0.001), vec2(0.999))).rgb +
				texture(screen_texture, clamp(safe_uv - vec2(0.0, texel.y), vec2(0.001), vec2(0.999))).rgb
			);
			processed = mix(processed, neighbors, 0.1);
		}
	}

	float luminance = dot(processed, vec3(0.2126, 0.7152, 0.0722));
	vec3 monochrome = vec3(luminance);
	if (tint_mode == 1) {
		monochrome *= vec3(0.56, 1.08, 0.7);
	} else if (tint_mode == 2) {
		monochrome *= vec3(0.66, 0.88, 1.12);
	}
	processed = mix(processed, monochrome, monochrome_amount);

	float pixel_noise = hash(floor(safe_uv * source_size) + floor(TIME * 37.0)) - 0.5;
	float snow = hash(floor(safe_uv * source_size * 0.55) + floor(TIME * 71.0));
	processed += pixel_noise * noise_amount;
	processed = mix(processed, vec3(snow), signal_loss * (0.35 + 0.4 * hash(vec2(floor(TIME * 18.0), floor(safe_uv.y * 12.0)))));

	float rolling_position = fract(TIME * 0.11);
	float rolling_bar = exp(-abs(safe_uv.y - rolling_position) * 55.0);
	processed += rolling_bar * interference_amount * 0.16;
	float dropout = step(0.88 - signal_loss * 0.32, hash(vec2(floor(safe_uv.y * 28.0), floor(TIME * 15.0))));
	processed *= 1.0 - dropout * signal_loss * 0.78;

	vec2 edge_uv = safe_uv * (1.0 - safe_uv);
	float edge = edge_uv.x * edge_uv.y * 16.0;
	float vignette = pow(clamp(edge, 0.0, 1.0), 0.32);
	processed *= mix(1.0, vignette, vignette_amount);
	processed *= inside;

	vec3 original = texture(screen_texture, original_uv).rgb;
	COLOR = vec4(mix(original, processed, intensity), 1.0);
}
