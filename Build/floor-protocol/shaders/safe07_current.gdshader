shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

// One metre clock across every strip in a run, including recycled pieces.
// Copper in the channel between strokes, a blue-white meniscus at the head.
uniform float travel;
uniform vec3 axis;
uniform float start;
uniform vec3 tint : source_color;
uniform float return_wave;
uniform bool inward;
uniform bool upstream;
varying float metres;
void vertex() {
	metres = dot((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, axis) - start;
}

void fragment() {
	float depth = abs(metres);
	float d = mod(travel + (inward ? depth : (upstream ? metres : -depth)), 32.0);
	float head = smoothstep(0.0, 0.46, d) * exp(-d * 0.42);
	float after = smoothstep(2.9, 3.45, d) * exp(-max(0.0, d-3.4) * 1.13);
	float ticks = 0.32 + 0.68 * smoothstep(0.02, 0.11, fract(depth / 0.29));
	float home = (1.0-smoothstep(0.25, 4.6, abs(depth - return_wave))) * step(-5.0,return_wave);
	vec3 current = (inward ? vec3(1.0,0.44,0.08) : tint) * (0.22 + 4.2 * head + 1.32 * after) * ticks;
	ALBEDO = mix(current, vec3(2.95,1.43,0.46), home);
}
