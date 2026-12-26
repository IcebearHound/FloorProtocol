shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Metres on the original 2.415 x 1.622 m pharmacy table, not screen UVs.
uniform sampler2D zinc : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scuffs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 glaze : source_color = vec4(0.285, 0.440, 0.401, 1.0);
uniform vec4 wear : source_color = vec4(0.547, 0.618, 0.537, 1.0);
uniform vec2 phone;
uniform vec2 sign_base;
uniform vec2 kit;
uniform vec2 folded;
uniform bool has_kit;
uniform bool has_linen;
varying vec3 local;

float edge(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

float contact(vec2 p, vec2 half_size, float radius) {
	float d = edge(p, half_size, radius);
	return 0.39 * (1.0 - smoothstep(-0.008, 0.012, d))
		 + 0.25 * (1.0 - smoothstep(-0.01, 0.057, d));
}

mat2 turn(float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	local = VERTEX - vec3(0.020508, 0.0, 0.006459);
}

void fragment() {
	vec2 p = local.xz;
	vec3 alloy = texture(zinc, (p + local.y * vec2(0.21, 1.0)) * 4.55).rgb;
	float tooth = texture(scuffs, p * 3.85).g;
	float rim = -edge(p, vec2(1.207, 0.811), 0.393);
	float aa = clamp(fwidth(rim), 0.00065, 0.012);
	float inlay = smoothstep(0.021 - aa, 0.021 + aa, rim) * step(0.277, local.y);
	float grain = dot(alloy, vec3(0.24, 0.63, 0.13));
	float worn = 0.11 * tooth + 0.15 * grain + 0.14 * (1.0 - smoothstep(0.0, 0.095, rim));
	// A second narrow joint seats the green linoleum inside the rolled rim.
	float groove = 1.0 - smoothstep(0.001, 0.001 + aa, abs(rim - 0.026));
	vec3 coating = mix(glaze.rgb, wear.rgb, worn) * (0.85 + 0.24 * grain + 0.20 * tooth);
	// Finger-polished high spots and dark speckles survive the desk close-up.
	coating *= (1.0 - 0.35 * groove) * clamp(0.72 + 0.44 * grain + 0.54 * tooth, 0.68, 1.23);
	float shade = contact(p - phone, vec2(0.108, 0.134), 0.022);
	shade = max(shade, contact(turn(-0.782)*(p - sign_base), vec2(0.215, 0.123), 0.013));
	if (has_kit) {
		shade = max(shade, contact(turn(-1.122)*(p - kit), vec2(0.137, 0.036), 0.012));
	}
	if (has_linen) {
		shade = max(shade, contact(turn(-1.791)*(p - folded), vec2(0.15, 0.085), 0.027));
	}
	// The two stock bottles stand on the far side, either side of the label.
	float bottle = min(length(p - vec2(0.25, -0.5)), length(p - vec2(0.5, -0.5)));
	shade = max(shade, 0.54 * (1.0 - smoothstep(0.021, 0.076, bottle)));
	ALBEDO = mix(alloy * 0.77, coating * (1.0 - shade), inlay);
	METALLIC = mix(0.48, 0.02, inlay);
	ROUGHNESS = mix(0.37 + 0.18 * grain, 0.55 + 0.21 * tooth + 0.14 * shade, inlay);
}
