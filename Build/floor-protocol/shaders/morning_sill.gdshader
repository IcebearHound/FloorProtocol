shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// One folded surface: the first 14 mm sit against the inside of the steel
// door. The rest runs down the linoleum, fading to the room's own lighting.
uniform float weight : hint_range(-1.0, 1.0) = 0.0;
varying vec2 floor_pos;

void vertex() {
	floor_pos = vec2(VERTEX.x, VERTEX.z);
}

void fragment() {
	float z = floor_pos.y;
	float spread = 1.0 + 0.38 * z;
	float x = floor_pos.x / spread;
	float blur = 0.006 + z * 0.068;
	float left = abs(x + 0.224 - weight * 0.039 - 0.088 * z);
	float right = abs(x - 0.154 - weight * 0.022 + 0.126 * z);
	float shoes = min(smoothstep(0.092 - blur, 0.123 + blur, left),
			smoothstep(0.081 - blur, 0.097 + blur, right));
	float sill = 1.0 - smoothstep(0.803 - blur, 0.847 + blur, abs(x));
	float edge = 1.0 - smoothstep(0.0, 0.037, z);
	float reach = (0.19 * exp(-2.55 * z) + 0.04) * (1.0 - smoothstep(0.58, 1.17, z));
	ALBEDO = mix(vec3(0.93, 0.70, 0.37), vec3(1.0, 0.88, 0.61), edge);
	ALPHA = shoes * sill * (0.74 * edge + reach);
}
