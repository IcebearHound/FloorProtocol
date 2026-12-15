shader_type canvas_item;
render_mode unshaded;
uniform float sheet = 1.0;
uniform float rail = 0.0;
void fragment() {
	vec2 p = (UV-vec2(.58,.45))*vec2(1.13,1.);
	float border = smoothstep(.22,.73,length(p));
	float footer = smoothstep(.795,.97,UV.y);
	float shadow = .035+.44*border+.11*(1.-smoothstep(.0,.16,UV.y));
	float density = mix(shadow,.91,footer);
	// The key cabinet fades behind the title, never across the umbrella.
	float heading = 1.-smoothstep(.19,.38,UV.y);
	float shadow_left = rail*(1.-smoothstep(.16+.099*heading,.46,UV.x+.16*(1.-rail)));
	vec3 tint = mix(vec3(.014,.022,.028),vec3(.036,.053,.056),shadow_left);
	density = mix(density,1.,shadow_left*.86);
	COLOR = vec4(tint,mix(density,.76+.22*density,sheet));
}
