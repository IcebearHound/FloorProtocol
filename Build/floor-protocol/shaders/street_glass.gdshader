shader_type spatial;
// The second pass of ink is trapped under the SAME sheet of glass. Only
// that ink moves. No transparent overlay, CPU animation or video decoder.
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ink : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 crop; // xy: position on press sheet, zw: panel size
uniform int print_id = -1;
uniform float backlight = 0.55;

void fragment() {
	vec2 uv = mix(vec2(0.009), vec2(0.991), UV);
	vec3 color = texture(paper, crop.xy + uv * crop.zw).rgb;
	if (print_id >= 0 && backlight > 0.0) {
		// Plate coordinates in the illustrator's 600 x 900 point grid.
		vec2 p = uv * vec2(600.0, 900.0);
		float opacity = 1.0;
		if (print_id == 0) {
			// At the shelter only the reflection has company. It closes
			// the distance in small steps, then slips behind the first coat.
			float t = mod(TIME, 12.0);
			float walk = smoothstep(1.0, 9.2, t);
			p.x -= 185.0 - 345.0 * walk + 3.0 * sin(0.18 * p.y + TIME * 3.0);
			p.y += 3.2 * sin(walk * 48.0);
			opacity = smoothstep(0.09, 0.26, walk) * (1.0 - smoothstep(0.69, 0.96, walk));
		} else if (print_id == 1) {
			// A print blooms on the inside of the drum and slides down.
			float t = mod(TIME, 9.0);
			float press = smoothstep(1.7, 3.0, t);
			p.y += 24.0 - 86.0 * smoothstep(4.3, 7.9, t);
			p.x += 12.0 * sin(t * 0.9);
			opacity = press * (1.0 - smoothstep(5.7, 7.8, t));
		} else if (print_id == 2) {
			// The visitor steps into the RIGHT window, waits, then ducks.
			float t = mod(TIME, 10.0);
			vec2 window = abs(p - vec2(443.0, 509.0));
			opacity = 1.0 - smoothstep(29.0, 30.0, max(window.x - 5.0, window.y));
			p.x += 64.0 * (1.0 - smoothstep(1.2, 3.6, t)) + 3.0 * sin(2.0 * t);
			p.y -= 69.0 * smoothstep(6.9, 7.55, t);
		} else {
			// The spare shadow swings out from beneath the first one.
			float t = mod(TIME, 11.0);
			float split = smoothstep(1.5, 5.4, t) - smoothstep(7.3, 10.5, t);
			float angle = split * (0.39 + 0.025 * sin(t * 3.8));
			vec2 pivot = vec2(365.0, 349.0);
			p = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) *
				(p - pivot - vec2(101.0, 9.0) * split) + pivot;
			opacity = smoothstep(0.0, 0.16, split);
		}
		vec2 sample_uv = clamp(p / vec2(600.0, 900.0), vec2(0.01), vec2(0.99));
		vec4 second = texture(ink, crop.xy + sample_uv * crop.zw);
		color = mix(color, second.rgb, opacity * second.a);
	}
	// A fine exposed diffuser at the inner lip. Limit reflected sunlight;
	// white stock should still carry ink on the south-facing shops.
	vec2 edge = min(UV, vec2(1.0) - UV) * vec2(1.0, 1.5);
	float rim = min(edge.x, edge.y);
	float leak = 1.0 - smoothstep(0.003, 0.007, rim);
	ALBEDO = color * 0.56;
	ROUGHNESS = 0.46;
	SPECULAR = 0.29;
	EMISSION = (color * 1.26 + vec3(1.65, 1.39, 0.95) * leak) * backlight;
}