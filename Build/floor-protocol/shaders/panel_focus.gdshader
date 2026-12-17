shader_type canvas_item;
uniform sampler2D room : hint_screen_texture, filter_linear_mipmap, repeat_disable;
void fragment() {
	vec2 p = SCREEN_UV*2.-1.;
	vec3 b = textureLod(room, SCREEN_UV, 3.).rgb;
	b = mix(b, textureLod(room, SCREEN_UV, 4.8).rgb,.56);
	COLOR = vec4(b * vec3(.48,.46,.43)*(1.-smoothstep(.37,1.79,length(p))*.73),1.);
}
