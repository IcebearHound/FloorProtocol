shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Keep the factory tint for street cameras and selfies. Only the
// rider's eye sees through the inside of this particular car's panes.
uniform vec4 tint : source_color;
uniform vec2 finish;

void fragment() {
	bool interior = (CAMERA_VISIBLE_LAYERS & 6u) == 2u;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint.rgb;
	METALLIC = finish.x;
	ROUGHNESS = interior ? max(finish.y, 0.22) : finish.y;
	SPECULAR = interior ? 0.24 : 0.5;
	ALPHA = tint.a * (interior ? 0.23 + 0.46 * edge * edge * edge : 1.0);
}
