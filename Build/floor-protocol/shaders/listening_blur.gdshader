shader_type canvas_item;
render_mode unshaded;
uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear_mipmap;
void fragment(){
	vec3 light = textureLod(room, SCREEN_UV, 3.2).rgb;
	float falloff = smoothstep(.20, .75, distance(SCREEN_UV, vec2(.5)));
	COLOR = vec4(light * (.38 - .22 * falloff) + vec3(.012,.019,.016), COLOR.a);
}
