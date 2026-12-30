shader_type sky;
render_mode disable_fog;

// A fixed light rig for the carriage and the underground receiving hall.
// Sampled only to fill the small radiance cube, never as a visible sky.
// Soft edges span several texels even at 64 px. No TIME, camera or light
// inputs: moving a torch should change its own highlight, not this cube.
void sky() {
	vec3 d = EYEDIR;
	vec3 light = mix(vec3(.012,.009,.007), vec3(.044,.059,.067), smoothstep(-.28,.8,d.y));
	// Two cold fluorescent battens recessed into a darker ceiling.
	float strip = 1. - smoothstep(.026,.094,abs(abs(d.x) - .36*d.y));
	strip *= smoothstep(.27,.61,d.y);
	light += vec3(.82,1.12,1.17) * strip;
	// A warm ticket-window return, broken into panes by the mullions.
	float side = smoothstep(.41,.76,d.x) * (1. - smoothstep(.11,.29,abs(d.y-.09)));
	float frame = smoothstep(.025,.088,abs(abs(d.z)-.36));
	light += vec3(.42,.247,.112) * side * frame;
	// A much dimmer opposing rail and a charcoal band below it.
	float rail = smoothstep(.32,.85,-d.x) * (1. - smoothstep(.02,.083,abs(d.y+.08)));
	light += vec3(.126,.208,.247) * rail;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		light = pow(light, vec3(1.0/2.2));
	#endif
	COLOR = light;
}
