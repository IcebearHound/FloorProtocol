shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Projected only onto the middle of the pie. The two banks part, rather
// than stretching the teeth or scaling an entire jaw above the plate.
uniform sampler2D fissure : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gape : hint_range(0.0, 1.0);
uniform float pull : hint_range(0.0, 1.0);
varying vec2 chart;

float split(vec2 q) {
	return q.y + 0.075 * q.x + 0.009 * sin(14.0*q.x) + 0.004 * sin(57.0*q.x);
}

void vertex() {
	chart = VERTEX.xz * 2.37;
	float lip = abs(split(chart));
	float rim = smoothstep(0.0, 0.042, lip) * (1.0 - smoothstep(0.075, 0.189, lip));
	float falloff = 1.0 - smoothstep(0.17, 0.36, abs(chart.x));
	VERTEX.y += falloff * (rim * (0.010 + pull * 0.006) + 0.004 * gape);
	VERTEX.z -= sign(chart.y) * pull * rim * falloff * 0.004;
}

void fragment() {
	vec2 q = chart;
	float strand = smoothstep(-0.004, 0.004, split(q));
	float draw = (1.0 - gape) * (1.0 - smoothstep(0.13, 0.36, abs(q.x)));
	vec2 uv = q + vec2(0.5, 0.49);
	uv.y += mix(-0.117, 0.110, strand) * draw;
	uv.x += 0.011 * pull * strand;
	float edge = length(vec2(q.x / (0.218 + 0.144 * sqrt(gape)), split(q) / (0.012 + 0.172 * gape)));
	// The torn edge must not fill in the missing outer wedges of the pie.
	float amount = (1.0 - smoothstep(0.81, 1.0, edge)) * smoothstep(0.0, 0.09, gape);
	vec3 wet = texture(fissure, uv).rgb;
	float depth = smoothstep(0.0, 0.086, abs(split(q))) * (1.0 - smoothstep(0.87, 1.0, edge));
	float glint = smoothstep(0.032, 0.31, wet.r) * depth;
	ALBEDO = wet * mix(0.48, 0.91, gape);
	ROUGHNESS = mix(0.71, 0.32, glint);
	SPECULAR = 0.07 + 0.31 * glint;
	ALPHA = amount;
}
