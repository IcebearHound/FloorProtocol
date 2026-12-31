shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moquette : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// One place on the opposite bench, in metres from the car's centre.
// The map, the seated journey and every good service keep seam.x at 0.
uniform vec3 seam = vec3(0.);
uniform vec3 seam_origin = vec3(0.);
varying vec3 seat;

void vertex() {
	seat = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - seam_origin;
}

void fragment() {
	vec3 old = texture(stock,UV).rgb;
	// The right side of the source atlas is the original steel plinth.
	float pad = 1. - smoothstep(.674,.686,fract(UV.x));
	vec3 fibre = texture(moquette, vec2(UV.y,-UV.x)*1.46).rgb;
	vec3 dye = fibre * (OUTPUT_IS_SRGB ? 1.57 : 2.77);
	float damp = 0.;
	if (seam.x > .5 && seat.z < 0.) {
		float x = seat.x-seam.y;
		float t = seam.z;
		float place = 1.-smoothstep(.27,.39,abs(x));
		// Unroll the cushion and the back in one sweep, so the seam
		// continues across the crease rather than across the UV atlas.
		float along = seat.y-.32-(seat.z+1.46)*.64;
		if (seam.x < 2.5) {
			float red = step(1.5,seam.x);
			float feed = along-.066*t;
			float curl = sin(feed*17.)*(.017+.034*red);
			float track = abs(abs(x+curl)-(.026+.022*red));
			float stitch = 1.-smoothstep(.006,.011+min(.01,fwidth(x)),track);
			float gap = smoothstep(.04,.22,fract(feed*22.));
			vec3 silk = mix(vec3(.77,.64,.43),vec3(.68,.037,.029),red);
			dye = mix(dye,silk,stitch*gap*.85);
		} else {
			float water = .58+.19*sin(1.54*t)+.024*cos(19.*x+1.93*t);
			damp = place*(1.-smoothstep(water,water+.034,seat.y));
			dye *= 1.-.62*damp;
			dye += vec3(.084,.136,.18)*place*(1.-smoothstep(.0,.015,abs(water-seat.y)));
		}
	}
	ALBEDO = mix(old,dye,pad);
	ROUGHNESS = mix(.58,.92-.71*damp,pad);
	SPECULAR = mix(.4,.24+.49*damp,pad);
}
