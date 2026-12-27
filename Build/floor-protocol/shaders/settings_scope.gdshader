shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 region = vec2(1.0);

void fragment() {
	vec3 image = texture(scene, (UV - 0.5) * region + 0.5).rgb;
	vec2 inset = min(UV, 1.0 - UV) * vec2(386.0, 192.0);
	float mark = (1.0 - step(1.2, min(abs(inset.x - 10.0), abs(inset.y - 10.0))))
		* step(9.0, min(inset.x, inset.y)) * (1.0 - step(24.0, max(inset.x, inset.y)));
	COLOR = vec4(mix(image, vec3(0.95, 0.91, 0.8), mark * 0.72), 1.0);
}
