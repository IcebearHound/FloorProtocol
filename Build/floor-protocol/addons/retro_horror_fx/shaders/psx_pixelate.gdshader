shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float intensity : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float pixel_size : hint_range(1.0, 12.0, 1.0) = 4.0;
uniform float color_levels : hint_range(4.0, 64.0, 1.0) = 16.0;
uniform float dither_amount : hint_range(0.0, 1.0, 0.01) = 0.65;
uniform float jitter_amount : hint_range(0.0, 2.0, 0.01) = 0.35;
uniform float contrast : hint_range(0.5, 1.5, 0.01) = 1.12;
uniform float saturation : hint_range(0.0, 1.5, 0.01) = 0.78;
uniform float vignette_amount : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform int quality_level : hint_range(0, 2, 1) = 1;

float interleaved_gradient_noise(vec2 position) {
	return fract(52.9829189 * fract(dot(position, vec2(0.06711056, 0.00583715))));
}

vec3 adjust_saturation(vec3 color, float amount) {
	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(luminance), color, amount);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 source_size = vec2(textureSize(screen_texture, 0));
	float safe_pixel_size = max(pixel_size, 1.0);
	vec2 reduced_size = max(floor(source_size / safe_pixel_size), vec2(1.0));

	float frame = floor(TIME * 12.0);
	float jitter_direction = mod(frame, 2.0) * 2.0 - 1.0;
	uv.x += jitter_direction * jitter_amount / max(source_size.x, 1.0);
	uv = clamp(uv, vec2(0.001), vec2(0.999));

	vec2 snapped_uv = (floor(uv * reduced_size) + 0.5) / reduced_size;
	vec3 processed;
	if (quality_level == 0) {
		processed = texture(screen_texture, snapped_uv).rgb;
	} else if (quality_level == 1) {
		vec2 half_texel = 0.35 / reduced_size;
		processed = 0.5 * (
			texture(screen_texture, clamp(snapped_uv - half_texel, vec2(0.001), vec2(0.999))).rgb +
			texture(screen_texture, clamp(snapped_uv + half_texel, vec2(0.001), vec2(0.999))).rgb
		);
	} else {
		vec2 half_texel = 0.35 / reduced_size;
		processed = 0.25 * (
			texture(screen_texture, clamp(snapped_uv + vec2(-half_texel.x, -half_texel.y), vec2(0.001), vec2(0.999))).rgb +
			texture(screen_texture, clamp(snapped_uv + vec2(half_texel.x, -half_texel.y), vec2(0.001), vec2(0.999))).rgb +
			texture(screen_texture, clamp(snapped_uv + vec2(-half_texel.x, half_texel.y), vec2(0.001), vec2(0.999))).rgb +
			texture(screen_texture, clamp(snapped_uv + vec2(half_texel.x, half_texel.y), vec2(0.001), vec2(0.999))).rgb
		);
	}

	processed = (processed - 0.5) * contrast + 0.5;
	processed = adjust_saturation(processed, saturation);

	float levels = max(color_levels, 2.0);
	vec2 dither_position = floor(uv * source_size / max(safe_pixel_size * 0.5, 1.0));
	float dither = interleaved_gradient_noise(dither_position) - 0.5;
	processed += dither * dither_amount / levels;
	processed = floor(clamp(processed, vec3(0.0), vec3(1.0)) * (levels - 1.0) + 0.5) / (levels - 1.0);

	float edge = uv.x * (1.0 - uv.x) * uv.y * (1.0 - uv.y) * 16.0;
	float vignette = pow(clamp(edge, 0.0, 1.0), 0.38);
	processed *= mix(1.0, vignette, vignette_amount);

	vec3 original = texture(screen_texture, SCREEN_UV).rgb;
	COLOR = vec4(mix(original, processed, intensity), 1.0);
}

