shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float brightness : hint_range(0.65, 1.5) = 1.0;
uniform float contrast : hint_range(0.7, 1.3) = 1.0;
uniform float saturation : hint_range(0.0, 1.5) = 1.0;
void fragment() {
	vec4 scene = texture(screen_texture, SCREEN_UV);
	float luma = dot(scene.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 color = mix(vec3(luma), scene.rgb, saturation);
	COLOR = vec4(max((color - 0.18) * contrast + 0.18, vec3(0.0)) * brightness, 1.0);
}
