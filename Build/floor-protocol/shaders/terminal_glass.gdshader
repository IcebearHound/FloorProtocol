shader_type spatial;
render_mode unshaded, cull_back;

// The backlight, hologram, live meter and key are bonded to one opaque
// depth-tested face. No transparent planes, video or per-device viewport.
uniform sampler2D fascia : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D spectra : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D strip_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 icon_center;
uniform vec2 strip_row;
uniform vec3 signal_color : source_color = vec3(0.38, 0.88, 0.95);
uniform bool compact = false;
uniform bool engaging = false;
uniform float fill : hint_range(0, 1) = 0.0;

float panel(vec2 p, vec2 half_size, float radius, float aa) {
	vec2 d = abs(p) - half_size + radius;
	float edge = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - radius;
	return 1.0 - smoothstep(-aa, aa, edge);
}

// The original blue channel carries the dye. Keep neutral highlights
// and the white keycap neutral when a fault or a receipt changes colour.
vec3 lit_ink(vec3 rgb) {
	float dye = max(max(rgb.b, rgb.g) - rgb.r, 0.0);
	return vec3(rgb.r) + dye * signal_color;
}

void fragment() {
	float aa = max(0.00065, fwidth(UV.x) * 0.55);
	float aspect = compact ? 0.216 : 0.925;
	vec2 p = vec2(UV.x, UV.y * aspect);
	vec2 center = compact ? vec2(0.082, 0.097) : vec2(0.237, 0.386);
	float span = compact ? 0.145 : 0.333;
	vec2 g = (p - center) / span;
	vec2 photo_uv = (p - center) * (compact ? 2.15 : 1.055) + vec2(0.248, 0.455);
	vec3 ground = texture(fascia, photo_uv).rgb;
	float iris = length(g);
	vec3 face = vec3(0.002,0.006,0.015) + ground * mix(0.038, 0.53, smoothstep(0.20, 0.57, iris));
	face += signal_color * (0.027 * exp(-iris * 2.6));
	vec2 icon_uv = icon_center + clamp(g, vec2(-0.50), vec2(0.50)) * vec2(332.0/1448.0, 332.0/1086.0);
	vec3 icon = lit_ink(texture(spectra, icon_uv).rgb);
	face += icon * panel(g, vec2(0.495), 0.0, aa/span);
	if (engaging) {
		float sweep = abs(g.y + 0.39 * cos(TIME * 4.8));
		face += signal_color * 0.59 * exp(-sweep * 56.0) * (1.0 - smoothstep(0.38, 0.52, iris));
	}

	// The compact strip keeps the medical packs and bypass lever clear.
	vec2 key_center = compact ? vec2(0.793, 0.098) : vec2(0.5, 0.761);
	vec2 key_size = compact ? vec2(0.406, 0.094) : vec2(0.94, 0.186);
	vec2 q = (p - key_center) / key_size;
	// Shorten only the quiet field between the caps. Neither the clock
	// face nor the physical key should turn into a narrow oval on a strip.
	if (compact) {
		q.x = 0.8 * q.x + 0.4 * clamp(q.x, -0.25, 0.25);
	}
	vec2 strip_uv = vec2(q.x + 0.5, strip_row.x + clamp(q.y,-0.5,0.5) * strip_row.y);
	vec3 trim = lit_ink(texture(strip_map, strip_uv).rgb);
	float strip = panel(p-key_center, key_size*0.5, compact ? 0.022 : 0.047, aa);
	face = mix(face, trim + vec3(0.001,0.004,0.010), strip);

	if (!compact) {
		float pilot = length(p - vec2(0.069, 0.092));
		face += signal_color * ((1.0 - smoothstep(0.010-aa, 0.010+aa, pilot)) + 0.18 * exp(-pilot * 49.0));
		face += vec3(0.028,0.059,0.085) * panel(p - vec2(0.50, 0.174), vec2(0.45, 0.0016), 0.001, aa);
	}
	float y = compact ? 0.19 : 0.60;
	float thickness = compact ? 0.004 : 0.006;
	float half_span = compact ? 0.464 : 0.45;
	float bar = panel(p - vec2(0.5,y), vec2(half_span,thickness), thickness, aa);
	float stop_at = 0.5 - half_span + 2.0 * half_span * fill;
	float value = (1.0 - smoothstep(stop_at - aa, stop_at + aa, p.x)) * step(0.0001, fill);
	face += bar * mix(vec3(0.024,0.047,0.073), signal_color, value);
	float glass = panel(p - vec2(0.5, aspect*0.5), vec2(0.5, aspect*0.5), 0.018, aa);
	ALBEDO = mix(vec3(0.003), face, glass);
}
