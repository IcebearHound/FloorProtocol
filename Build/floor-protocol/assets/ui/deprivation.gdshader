shader_type canvas_item;
render_mode unshaded;
uniform float severity : hint_range(0.0, 1.0) = 0.0;
uniform float breath = 0.0;
void fragment() {
	float edge = smoothstep(0.20, 0.68, length(UV - vec2(0.5)));
	float pulse = 0.5 + 0.5 * sin(breath);
	float opacity = severity * (0.025 + edge * (0.28 + 0.08 * pulse));
	COLOR = vec4(0.12, 0.035, 0.025, opacity);
}
