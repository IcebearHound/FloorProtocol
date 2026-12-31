shader_type canvas_item;
render_mode unshaded;
uniform float light_falloff : hint_range(0., 1.);
uniform float shock : hint_range(0., 1.);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.54, 1.78);
	float rim = smoothstep(0.16, 1.35, dot(d, d));
	vec3 tint = mix(vec3(0.018, 0.017, 0.037), vec3(0.30, 0.079, 0.033), shock);
	COLOR = vec4(tint, rim * min(0.8, light_falloff + shock * 0.49));
}
