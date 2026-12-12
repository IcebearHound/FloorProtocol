shader_type canvas_item;
void fragment() {
	vec2 p=(UV-0.5)*vec2(1.86,1.0);
	float r=length(p)*2.0;
	vec2 uv=vec2(0.5)+(UV-vec2(0.5))*(1.0+0.15*r*r);
	vec3 view=texture(TEXTURE,uv).rgb;
	float edge=1.0-smoothstep(0.78,1.0,r);
	COLOR=vec4(view*edge,1.0);
}
