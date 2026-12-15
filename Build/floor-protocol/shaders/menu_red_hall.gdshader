shader_type spatial;
render_mode unshaded, fog_disabled;

// Light falling across the back of the narrow landing. The actual
// three-dimensional leaf, jamb and caller all occlude this surface.
uniform float energy = 1.0;
uniform float time = 0.0;

void fragment() {
	vec2 offset = (UV - vec2(.758,.225)) * vec2(1.84,1.19);
	float spill = exp(-dot(offset, offset)*10.5);
	float rail = smoothstep(.49,.496,UV.y) - smoothstep(.508,.514,UV.y);
	float shadow = smoothstep(.607,.654,UV.x+.14*UV.y);
	float mist = .89+.054*sin(UV.x*30.+UV.y*5.-time*.47) + .056*sin(UV.y*27.+UV.x*17.+time*.32);
	vec3 light = vec3(.536,.018,.0045)*spill*spill + vec3(.187,.002,.0008)*spill;
	light *= energy*mist*(.31+.69*shadow)*(1.-.49*rail);
	ALBEDO = OUTPUT_IS_SRGB ? pow(light,vec3(.5)) : light;
}
