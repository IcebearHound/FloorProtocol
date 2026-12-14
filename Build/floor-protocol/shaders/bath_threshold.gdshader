shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float watch_time;
varying vec2 floor_pos;

void vertex() {
	floor_pos = vec2(VERTEX.x, 0.775 - VERTEX.z);
}

void fragment() {
	// Penumbra widens away from the sill. The last step goes quiet
	// before the second shadow draws level with the first.
	float t = watch_time;
	float z = floor_pos.y;
	float x = floor_pos.x / (1.0 + z * 0.48);
	float blur = 0.009 + z * 0.079;
	float a = 0.66 - 0.79 * smoothstep(1.10, 1.56, t);
	float b = 0.68 - 0.55 * smoothstep(1.85, 2.23, t);
	float across = smoothstep(5.15, 5.98, t);
	a -= 0.78 * across;
	b -= 0.78 * across;
	float feet = min(abs(x - a), abs(x - b));
	float gap = smoothstep(0.057 - blur, 0.078 + blur, feet);
	float door = 1.0 - smoothstep(0.42 - blur, 0.44 + blur, abs(x));
	float cast = gap * door * (1.0 - smoothstep(0.0, 1.52, z));
	float core = 1.0 - smoothstep(0.0, 0.052, z);
	float falloff = 0.052 + exp(-4.3 * z) * 0.39 + 0.69 * core;
	ALBEDO = mix(vec3(0.44, 0.78, 1.), vec3(1., 0.83, 0.55), core);
	ALPHA = cast * falloff;
}
