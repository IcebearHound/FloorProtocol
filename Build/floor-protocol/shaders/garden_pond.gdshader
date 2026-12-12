shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 water_tint : source_color = vec3(0.19, 0.34, 0.28);
uniform float frozen_time = -1.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = frozen_time >= 0.0 ? frozen_time : TIME;
	vec2 p = world_position.xz;
	// Normal ripples leave the surveyed bank outline and water level intact.
	vec2 slope = vec2(
		cos(p.x * 3.1 + p.y * 1.4 + t * 0.65) * 0.025 + sin(p.y * 7.0 - t * 0.8) * 0.009,
		cos(p.y * 3.8 - p.x * 0.9 - t * 0.5) * 0.025 + sin(p.x * 6.0 + t * 0.7) * 0.009
	);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);
	float grazing = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 4.0);
	ALBEDO = water_tint;
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ROUGHNESS = mix(0.22, 0.14, grazing);
	ALPHA = mix(0.64, 0.88, grazing);
}
