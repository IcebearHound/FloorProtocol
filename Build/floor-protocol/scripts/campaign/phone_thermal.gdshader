shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float temperature = 18.0;
varying vec3 world_at;
void vertex() { world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 palette(float t) {
	vec3 a = vec3(0.063, 0.09, 0.278);
	vec3 b = vec3(0.286, 0.188, 0.424);
	vec3 c = vec3(0.647, 0.165, 0.392);
	vec3 d = vec3(0.894, 0.314, 0.220);
	vec3 e = vec3(1.0, 0.702, 0.306);
	vec3 f = vec3(1.0, 1.0, 0.835);
	float x = clamp((t - 12.0) / 28.0, 0.0, 1.0) * 5.0;
	if (x < 1.0) return mix(a,b,x);
	if (x < 2.0) return mix(b,c,x-1.0);
	if (x < 3.0) return mix(c,d,x-2.0);
	if (x < 4.0) return mix(d,e,x-3.0);
	return mix(e,f,x-4.0);
}
void fragment() {
	// Give room-temperature surfaces relief without sampling visible lights.
	// Keep the gradients world-locked so panning doesn't heat up the room.
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	float relief = dot(face, vec3(-0.64,0.72,0.27));
	float variation = sin(world_at.x * 1.7 + world_at.y * 2.4) * 0.22;
	float ambient = 1.0 - smoothstep(23.0, 32.0, temperature);
	float warmth = temperature + variation + relief * mix(1.2, 3.1, ambient);
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 ink = palette(warmth - ambient * (1.2 + 2.0 * edge * edge));
	// The viewfinder's scale uses display colors. Forward+ expects linear ALBEDO.
	ALBEDO = OUTPUT_IS_SRGB ? ink : pow((ink + 0.055) / 1.055, vec3(2.4));
}
