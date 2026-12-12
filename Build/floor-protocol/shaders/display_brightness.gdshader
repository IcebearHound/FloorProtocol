shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform float brightness : hint_range(0.65, 1.5) = 1.0;
void fragment() {
	vec4 scene = texture(screen_texture, SCREEN_UV);
	COLOR = vec4(scene.rgb * brightness, 1.0);
}
