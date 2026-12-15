shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_prepass_alpha;

uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform float reveal = 0.;
uniform float seconds = 0.;

void fragment() {
	vec2 p = UV;
	p.x += .0032*sin(1.86*seconds+p.y*5.)*(1.-smoothstep(.14,.55,p.y));
	p.y += .0025*cos(2.16*seconds+p.x*3.);
	vec4 coat = texture(portrait,p);
	vec3 light = OUTPUT_IS_SRGB ? pow(coat.rgb,vec3(2.2)) : coat.rgb;
	float falloff = 1.-smoothstep(.24,.72,p.x);
	float cheek = smoothstep(.22,.85,reveal)*falloff;
	light *= mix(vec3(.14,.027,.018),vec3(1.36,1.59,1.72),cheek);
	light += vec3(.32,.015,.005)*max(0.,coat.r-coat.g)*falloff;
	light *= 1.-smoothstep(.56,.95,p.y);
	ALBEDO = OUTPUT_IS_SRGB ? pow(light,vec3(1./2.2)) : light;
	ALPHA = coat.a*(1.-smoothstep(.93,1.,p.y));
}
