shader_type spatial;
render_mode unshaded, cull_back;

// All light is inside this opaque, depth-tested screen. The same glass
// carries a full-size touch face or a strip over a mechanical actuator.
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tile;
uniform vec3 signal_color : source_color = vec3(0.38, 0.88, 0.95);
uniform bool compact = false;
uniform bool engaging = false;
uniform float fill : hint_range(0, 1) = 0.0;

float panel(vec2 p, vec2 half_size, float radius, float aa) {
	vec2 d = abs(p) - half_size + radius;
	float edge = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	return 1.0 - smoothstep(-aa, aa, edge);
}

void fragment() {
	float aa = max(0.001, fwidth(UV.x) * 0.57);
	float aspect = compact ? 0.216 : 0.925;
	vec2 p = vec2(UV.x, UV.y * aspect);
	vec2 center = compact ? vec2(0.079, 0.102) : vec2(0.222, 0.398);
	float extent = compact ? 0.108 : 0.288;
	vec2 g = (p - center) / extent + 0.5;
	vec2 icon_uv = (tile + clamp(g, vec2(0.012), vec2(0.988))) / vec2(6., 2.);
	float ink = texture(marks, icon_uv).a * panel(g - 0.5, vec2(0.5), 0.0, aa);
	vec3 tint = signal_color;
	vec3 base = mix(vec3(0.009, 0.022, 0.047), vec3(0.003, 0.008, 0.019), UV.y);
	float radius = length(p - center);
	vec3 face = base + tint * (0.064 * exp(-radius * 10.0) + ink * 0.94);
	float progress_y = compact ? 0.190 : 0.624;
	float thickness = compact ? 0.004 : 0.006;
	float half_span = compact ? 0.464 : 0.444;
	float bar = panel(p - vec2(0.5, progress_y), vec2(half_span, thickness), thickness, aa);
	float stop_at = 0.5 - half_span + 2.0 * half_span * fill;
	float value = (1.0 - smoothstep(stop_at - aa, stop_at + aa, p.x)) * step(0.0001, fill);
	face += bar * mix(vec3(0.038, 0.068, 0.10), tint, value);
	if (!compact) {
		// Bezel pilot, header rule and the continuous bottom touch strip.
		float pilot = length(p - vec2(0.068, 0.094));
		face += tint * ((1.0 - smoothstep(0.012-aa, 0.012+aa, pilot)) + 0.18 * exp(-pilot * 45.0));
		face += vec3(0.039, 0.068, 0.096) * panel(p - vec2(0.5, 0.182), vec2(0.445, 0.0015), 0.001, aa);
		vec2 q = p - vec2(0.5, 0.766);
		float key = panel(q, vec2(0.446, 0.082), 0.023, aa);
		float edge = key - panel(q, vec2(0.443, 0.079), 0.020, aa);
		face += tint * (0.205 * edge + (engaging ? 0.178 : 0.062) * key);
	}
	if (engaging) {
		float scan = abs(g.y - (0.5 - 0.42 * cos(TIME * 5.0)));
		face += tint * 0.60 * exp(-scan * 44.0) * panel(g - 0.5, vec2(0.5), 0.03, aa);
	}
	float glass = panel(p - vec2(0.5, aspect*0.5), vec2(0.5, aspect*0.5), 0.018, aa);
	ALBEDO = mix(vec3(0.003), face, glass);
}
