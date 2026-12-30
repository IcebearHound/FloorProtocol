shader_type canvas_item;
render_mode unshaded;
// Do not borrow the washing drum's water, RGB separation or rolling
// scratches. Let a dark adaptation at the cut give way to clear glass.
uniform float opacity=1.;
uniform float squeeze=0.;
uniform float age=0.;
uniform float blood=0.;
void fragment() {
	vec2 q=UV-.5;
	float edge=smoothstep(.087,.526,dot(q,q));
	vec3 rgb=texture(TEXTURE,UV).rgb;
	float black=1.-(.213+.093*squeeze)*edge;
	COLOR=vec4(rgb*black,opacity);
}
