shader_type spatial;

// One screen in B02. The existing face V covers .19119608 to .80880392.
// Match the four UVs of the bezel's inner edge, rotated into atlas space.
uniform sampler2D management_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float glass_roughness = 0.65;

void fragment() {
	float atlas_x = mix(0.56592983, 0.32904857, clamp((UV.y - 0.19119608) / 0.61760784, 0.0, 1.0));
	float atlas_y = mix(0.17464304, 0.55818951, UV.x);
	ALBEDO = texture(management_atlas, vec2(atlas_x, atlas_y)).rgb;
	ROUGHNESS = glass_roughness;
}
