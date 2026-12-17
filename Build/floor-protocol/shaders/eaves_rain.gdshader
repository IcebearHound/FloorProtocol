shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Each flake repeats in a fixed world cell. The camera only chooses the
// nearest repetition. Panning, turning and switching lenses don't drag it.
uniform sampler2D exposed : filter_nearest, repeat_disable;
uniform vec3 district_origin;
uniform float evening;
varying float opacity;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD - district_origin;
	float velocity = mix(6.8, 10.4, seed.w);
	vec3 wind = vec3(0.74, -velocity, 0.42);
	vec3 cycle = vec3(29.0, 15.0, 29.0);
	vec3 center = mod(seed.xyz * cycle + TIME * wind - eye + 0.5 * cycle, cycle) - 0.5 * cycle;
	vec3 location = center + eye;
	float distance_to_eye = length(center);
	opacity = 0.0;
	if (eye.y > -0.9 && location.y > 0.23 && distance_to_eye < 14.5) {
		vec2 uv = location.xz / vec2(420.0, 300.0) + 0.5;
		float open_air = textureLod(exposed, uv, 0.0).r;
		opacity = step(0.12, open_air) * smoothstep(0.85, 2.8, distance_to_eye)
			* (1.0 - smoothstep(8.4, 14.5, distance_to_eye));
		opacity *= mix(0.082, 0.274, seed.x * seed.w) * mix(1.0, 0.67, evening);
	}
	float width = max(0.007, distance_to_eye * 0.00275);
	vec3 corner = INV_VIEW_MATRIX[0].xyz * width * VERTEX.x;
	corner -= normalize(wind) * (0.13 + seed.w * 0.137) * VERTEX.y;
	vec3 view = mat3(VIEW_MATRIX) * (center + corner);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	if (opacity <= 0.0) POSITION = vec4(-2.,-2.,0.,1.);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	ALBEDO = mix(vec3(0.72, 0.84, 0.86), vec3(0.58, 0.69, 0.8), evening);
	ALPHA = opacity * (1.0 - p.x) * (1.0 - p.y * p.y) * (OUTPUT_IS_SRGB ? 2.92 : 1.);
}
