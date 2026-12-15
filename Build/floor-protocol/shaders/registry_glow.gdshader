shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, cull_disabled, blend_add;

// Small, depth-tested light cards on the actual lamp, handset and tea cup.
// They remain attached to their props when the player lifts one.
uniform int kind = 0;
uniform float power = 1.0;
uniform float seconds = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV-.5;
	vec3 light;
	if (kind == 0) {
		float radius = length(p);
		float glow = pow(max(0.0,1.0-2.0*radius),3.7);
		float wick = exp(-p.y*p.y*5400.) * (1.-smoothstep(.063,.119,abs(p.x)));
		float spill = smoothstep(-.018,.025,p.y)*(1.-smoothstep(.0,.49,p.y));
		spill *= 1.-smoothstep(.052+p.y*.43,.16+p.y*.74,abs(p.x));
		light = vec3(1.0,.42,.12)*(glow*.185+spill*.045) + vec3(1.0,.66,.27)*wick*1.48;
	} else if (kind == 1) {
		float radius = length(p);
		float bulb = (1.0-smoothstep(.03,.063,radius));
		light = vec3(1.,.018,.005)*(bulb*2.+pow(max(0.,1.-2.*radius),4.)*.58);
	} else if (kind == 3) {
		float radial = pow(max(0.,1.-2.*length(p)),3.4);
		float leak = exp(-dot(p*vec2(6.,26.),p*vec2(6.,26.)));
		light = vec3(1.,.045,.009)*(.56*radial+.32*leak);
	} else {
		float t = seconds*1.67;
		float h = 1.-UV.y;
		float rise = sin(h*14.-t)*.062+sin(h*22.-t*1.55)*.056;
		float x = p.x + rise*h + sin(h*5.-t*.54)*.069;
		float wisps = exp(-abs(x)*16.)+.64*exp(-abs(x+.11*sin(t-h*7.))*24.);
		wisps *= smoothstep(.0,.12,h)*(1.-smoothstep(.16,.95,h));
		light = vec3(.16,.149,.125)*wisps*(.54+.19*sin(t*1.6-h*12.));
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(light,vec3(.65)) : light;
	ALPHA = power;
}
