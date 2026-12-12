shader_type spatial;
render_mode cull_back;
void fragment() {
	vec2 p=UV*vec2(80.,95.);
	p.x+=mod(floor(p.y),2.)*.5;
	vec2 d=fract(p)-.5;
	float radius=length(d);
	if(radius<.385) discard;
	float lip=smoothstep(.38,.51,radius);
	ALBEDO=vec3(.075,.065,.05)*(.46+lip*.54);
	NORMAL=normalize(NORMAL+vec3(d*(1.-lip),0.));
	ROUGHNESS=.58;
	METALLIC=.6;
}
