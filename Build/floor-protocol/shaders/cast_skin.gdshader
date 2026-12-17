shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 skin_tone : source_color;
uniform vec4 root_tone : source_color;
uniform vec4 cheek;
uniform float mm;
uniform vec4 iris_tint : source_color = vec4(.284,.198,.156,1.);
instance uniform float expression = 0.0;
instance uniform float blink = 0.0;
instance uniform vec2 glance = vec2(0.);

void vertex() {
	// The eyelid and lip displacements are stored on the anatomical mesh.
	vec3 delta = vec3(0.0, CUSTOM0.x, CUSTOM0.y) * blink;
	delta.y -= max(-expression, 0.0) * CUSTOM0.z;
	delta += vec3(sign(UV2.x) * 3.4, 5.3, 1.2) * CUSTOM0.w * max(expression, 0.0);
	VERTEX += delta * mm;
}

float grain(vec2 pos) {
	vec3 p = fract(vec3(pos.xyx) * .1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 tone = skin_tone.rgb;
	vec3 albedo = texture(plate, UV).rgb;
	float eye = COLOR.b;
	if (eye > .8) {
		vec2 local = UV2 - vec2(0., .45) - glance;
		float radius = length(local);
		float fibres = sin(atan(local.y, local.x) * 41. + radius * 1.32);
		vec3 iris = iris_tint.rgb * (1.0 + .27 * fibres);
		iris *= .79 - .36 * clamp(local.y / 5., -.9, .9);
		iris = mix(iris, vec3(.009,.006,.006), smoothstep(4.4,5.9,radius));
		iris = mix(vec3(.004,.003,.005), iris, smoothstep(2.1,2.8,radius));
		vec3 white = vec3(.365,.332,.306) * (1.0 - .51 * smoothstep(4.,12.,radius));
		white *= mix(vec3(1.),vec3(1.18,.72,.71),smoothstep(8.,12.,abs(UV2.x)));
		albedo = mix(iris, white, smoothstep(5.55,6.55,radius));
		float upper = local.y + .031 * local.x * local.x + blink * 6.;
		albedo *= 1. - .72 * smoothstep(-1.7,4.2,upper);
		albedo *= 1. - .27 * smoothstep(2.5,6.,-UV2.y);
		albedo += vec3(.35,.39,.45) * (1. - smoothstep(.24,1.14,length(local-vec2(-1.9,1.25))));
		ROUGHNESS = .38;
		SPECULAR = .18;
	} else if (eye > .6) {
		albedo = mix(vec3(.013,.004,.005),vec3(.48,.406,.35)*COLOR.g, smoothstep(.17,.72,-expression));
		ROUGHNESS = .5;
		SPECULAR = .1;
	} else if (eye > .38) {
		albedo = vec3(.033,.018,.017);
		ROUGHNESS = .67;
		SPECULAR = .14;
	} else {
		// Extend the cheek's fine colour variation to the temples and
		// neck without repeating the strong shapes of the portrait.
		vec2 offset = abs(fract(UV2 / 47.) - .5) * 44. - 11.;
		vec3 pores = texture(plate, cheek.xy + offset * cheek.zw).rgb;
		vec3 average = textureLod(plate, cheek.xy, 4.).rgb;
		vec3 blur = textureLod(plate, cheek.xy + offset * cheek.zw, 2.5).rgb;
		tone = mix(tone, average, .64) + clamp(pores-blur,vec3(-.092),vec3(.092)) * .52;
		float ear = smoothstep(94.,119.,abs(UV2.x)) * (1. - smoothstep(144.,167.,abs(UV2.x))) * (1. - smoothstep(30.,58.,abs(UV2.y+22.)));
		tone *= mix(vec3(1.), vec3(1.12,.81,.72), ear);
		albedo = mix(tone, albedo, COLOR.r);
		albedo *= COLOR.g * (.97 + .06 * grain(floor(UV2 * 1.6)));
		albedo = mix(albedo, vec3(.018,.004,.007), min(1.,COLOR.a*1.7));
		// Fine, directionally brushed brow texture over the original brows.
		vec2 brow = vec2(abs(UV2.x)-32.,UV2.y-21.);
		brow.y += .01*brow.x*brow.x;
		float arch = 1. - smoothstep(.69,1.,length(brow/vec2(28.,10.)));
		float pigment = 1.-smoothstep(.18,.64,albedo.r / max(tone.r,.03));
		float strand = UV2.y*3.1 - abs(UV2.x)*(.72-brow.x*.032);
		albedo *= 1.+.19*sin(strand+2.*grain(floor(UV2*vec2(.3,1.2))))*(1.-smoothstep(1.7,3.4,fwidth(strand)))*pigment*arch;
		float roots = min(1.,eye * 3.4) * (.72+.28*grain(floor(UV2*2.6)));
		albedo = mix(albedo, root_tone.rgb*.5, roots);
		ROUGHNESS = .69;
		SPECULAR = .24;
	}
	ALBEDO = albedo;
}
