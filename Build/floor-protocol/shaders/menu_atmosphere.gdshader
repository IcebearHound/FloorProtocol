shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 uv=UV;
	float border=smoothstep(0.35,0.78,distance(uv,vec2(0.5,0.48)));
	float footer=smoothstep(0.78,0.94,uv.y)*0.88;
	float header=(1.0-smoothstep(0.0,0.16,uv.y))*0.38;
	COLOR=vec4(0.037,0.034,0.038,clamp(border*0.18+footer+header,0.0,0.94));
}
