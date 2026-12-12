shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float intensity : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float curvature : hint_range(0.0, 0.25, 0.001) = 0.09;
uniform float scanline_amount : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float scanline_density : hint_range(120.0, 1080.0, 1.0) = 480.0;
uniform float mask_amount : hint_range(0.0, 1.0, 0.01) = 0.28;
uniform float chromatic_aberration : hint_range(0.0, 0.012, 0.0001) = 0.0022;
uniform float flicker_amount : hint_range(0.0, 0.3, 0.001) = 0.035;
uniform float vignette_amount : hint_range(0.0, 1.0, 0.01) = 0.58;
uniform float power_progress : hint_range(0.0, 1.0, 0.001) = 0.0;
uniform int quality_level : hint_range(0, 2, 1) = 1;

float hash(vec2 value) {
	return fract(sin(dot(value, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 curve_uv(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	float radius_squared = dot(centered, centered);
	centered *= 1.0 + curvature * radius_squared;
	return centered * 0.5 + 0.5;
}

void fragment() {
	vec2 original_uv = SCREEN_UV;
	vec2 uv = curve_uv(original_uv);

	float vertical_collapse = smoothstep(0.05, 0.72, power_progress);
	float horizontal_collapse = smoothstep(0.68, 1.0, power_progress);
	vec2 collapse_scale = vec2(
		max(1.0 - horizontal_collapse * 0.985, 0.015),
		max(1.0 - vertical_collapse * 0.975, 0.025)
	);
	uv = (uv - 0.5) / collapse_scale + 0.5;

	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec2 safe_uv = clamp(uv, vec2(0.001), vec2(0.999));
	vec2 source_size = vec2(textureSize(screen_texture, 0));
	vec2 texel = 1.0 / max(source_size, vec2(1.0));

	float edge_distance = length((safe_uv - 0.5) * vec2(0.72, 1.0));
	float separation = chromatic_aberration * (0.35 + edge_distance);
	vec2 channel_offset = vec2(separation, 0.0);
	vec3 processed;
	if (quality_level == 0) {
		processed = texture(screen_texture, safe_uv).rgb;
	} else {
		processed.r = texture(screen_texture, clamp(safe_uv + channel_offset, vec2(0.001), vec2(0.999))).r;
		processed.g = texture(screen_texture, safe_uv).g;
		processed.b = texture(screen_texture, clamp(safe_uv - channel_offset, vec2(0.001), vec2(0.999))).b;
		if (quality_level == 2) {
			vec3 softened = 0.5 * (
				texture(screen_texture, clamp(safe_uv - texel, vec2(0.001), vec2(0.999))).rgb +
				texture(screen_texture, clamp(safe_uv + texel, vec2(0.001), vec2(0.999))).rgb
			);
			processed = mix(processed, softened, 0.12);
		}
	}

	float scan_wave = sin(safe_uv.y * scanline_density * 3.14159265);
	float scanlines = 1.0 - scanline_amount * (0.18 + 0.16 * scan_wave);
	processed *= scanlines;

	vec3 phosphor = vec3(1.0);
	float mask_index = mod(floor(safe_uv.x * source_size.x), 3.0);
	if (mask_index < 1.0) {
		phosphor = vec3(1.0, 0.72, 0.72);
	} else if (mask_index < 2.0) {
		phosphor = vec3(0.72, 1.0, 0.72);
	} else {
		phosphor = vec3(0.72, 0.72, 1.0);
	}
	processed *= mix(vec3(1.0), phosphor, mask_amount);

	float flicker = sin(TIME * 47.0) * 0.5 + sin(TIME * 91.0) * 0.25;
	float fine_noise = hash(floor(safe_uv * source_size) + floor(TIME * 30.0)) - 0.5;
	processed *= 1.0 + flicker * flicker_amount;
	processed += fine_noise * flicker_amount * 0.08;

	vec2 centered = safe_uv * 2.0 - 1.0;
	float rounded_edge = pow(abs(centered.x), 3.2) + pow(abs(centered.y), 3.2);
	float vignette = 1.0 - smoothstep(0.35, 1.15, rounded_edge) * vignette_amount;
	processed *= vignette;

	float collapse_glow = exp(-abs(safe_uv.y - 0.5) * 90.0 * collapse_scale.y);
	processed += vec3(0.72, 0.9, 0.82) * collapse_glow * vertical_collapse * 0.75;
	processed *= 1.0 - horizontal_collapse * 0.82;
	processed *= inside;

	vec3 original = texture(screen_texture, original_uv).rgb;
	vec3 final_color = mix(original, processed, intensity);
	if (power_progress > 0.995) {
		final_color = vec3(0.0);
	}
	COLOR = vec4(final_color, 1.0);
}
