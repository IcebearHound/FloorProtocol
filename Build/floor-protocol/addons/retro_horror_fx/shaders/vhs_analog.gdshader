shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float intensity : hint_range(0.0, 1.0, 0.01) = 0.78;
uniform float noise_amount : hint_range(0.0, 0.5, 0.005) = 0.12;
uniform float scanline_amount : hint_range(0.0, 1.0, 0.01) = 0.32;
uniform float tracking_amount : hint_range(0.0, 0.08, 0.001) = 0.018;
uniform float color_bleed : hint_range(0.0, 0.02, 0.0005) = 0.004;
uniform float vignette_amount : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float flicker_amount : hint_range(0.0, 0.25, 0.005) = 0.035;
uniform float signal_speed : hint_range(0.0, 5.0, 0.05) = 1.0;
uniform int quality_level : hint_range(0, 2, 1) = 1;

float hash21(vec2 value) {
	value = fract(value * vec2(123.34, 456.21));
	value += dot(value, value + 45.32);
	return fract(value.x * value.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float time = TIME * signal_speed;
	float line_id = floor(uv.y * 360.0);
	float line_noise = hash21(vec2(line_id, floor(time * 18.0)));
	float broad_wave = sin(uv.y * 37.0 + time * 2.7) * 0.5 + 0.5;
	float tracking_gate = smoothstep(0.92, 1.0, line_noise * broad_wave);
	float horizontal_jitter = (line_noise - 0.5) * tracking_amount;
	horizontal_jitter += tracking_gate * sin(time * 31.0 + uv.y * 120.0) * tracking_amount * 2.4;

	vec2 displaced_uv = clamp(uv + vec2(horizontal_jitter, 0.0), vec2(0.001), vec2(0.999));
	vec2 bleed_offset = vec2(color_bleed, 0.0);
	vec3 processed;
	if (quality_level == 0) {
		processed = texture(screen_texture, displaced_uv).rgb;
	} else if (quality_level == 1) {
		float red = texture(screen_texture, clamp(displaced_uv + bleed_offset, vec2(0.001), vec2(0.999))).r;
		float green = texture(screen_texture, displaced_uv).g;
		float blue = texture(screen_texture, clamp(displaced_uv - bleed_offset, vec2(0.001), vec2(0.999))).b;
		processed = vec3(red, green, blue);
	} else {
		float red = 0.5 * (
			texture(screen_texture, clamp(displaced_uv + bleed_offset * 0.5, vec2(0.001), vec2(0.999))).r +
			texture(screen_texture, clamp(displaced_uv + bleed_offset * 1.5, vec2(0.001), vec2(0.999))).r
		);
		float green = texture(screen_texture, displaced_uv).g;
		float blue = 0.5 * (
			texture(screen_texture, clamp(displaced_uv - bleed_offset * 0.5, vec2(0.001), vec2(0.999))).b +
			texture(screen_texture, clamp(displaced_uv - bleed_offset * 1.5, vec2(0.001), vec2(0.999))).b
		);
		processed = vec3(red, green, blue);
	}

	vec2 grain_resolution = quality_level == 0 ? vec2(160.0, 90.0) : (quality_level == 1 ? vec2(480.0, 270.0) : vec2(960.0, 540.0));
	float grain = hash21(floor(uv * grain_resolution) + vec2(floor(time * 36.0), line_id));
	processed += (grain - 0.5) * noise_amount;

	float scanline = sin(uv.y * 720.0 * 3.14159265);
	processed *= 1.0 - (scanline * 0.5 + 0.5) * scanline_amount * 0.32;
	processed += tracking_gate * vec3(0.12, 0.14, 0.15);

	float edge = uv.x * (1.0 - uv.x) * uv.y * (1.0 - uv.y) * 16.0;
	float vignette = pow(clamp(edge, 0.0, 1.0), 0.42);
	processed *= mix(1.0, vignette, vignette_amount);

	float flicker = 1.0 + sin(time * 41.0) * flicker_amount;
	processed *= flicker;

	vec3 original = texture(screen_texture, uv).rgb;
	COLOR = vec4(mix(original, clamp(processed, vec3(0.0), vec3(1.0)), intensity), 1.0);
}
