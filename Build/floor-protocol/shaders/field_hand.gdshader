shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Scanned hand, jacket, tab, press stud and ribbing share one draw.
// UV/UV2 carry rest-space coordinates so fine grain moves with the skin.
uniform vec3 skin : source_color = vec3(0.8, 0.588, 0.48);
uniform vec3 jacket : source_color = vec3(0.26, 0.32, 0.30);
uniform float glove = 0.0;
uniform float grip = 0.0;
// Only the two counter hands straddle a carton in the other depth
// buffer. Test the actual eye-to-skin segment, not a screen rectangle.
uniform bool taking_parcel = false;
uniform mat4 carton_from_eye;

// Only the left hand on a distant returning lever. Local X is the bore.
// A scale about that bore projects like leaning the eye along its ray.
// Keep the entire contact cylinder (16 mm plus clearance) at world scale.
uniform vec4 lever_projection = vec4(0.0);

void vertex() {
	if (lever_projection.w > 0.0) {
		// Rest distance from the wrist, in metres, positive up the sleeve.
		float along = (0.5 - UV.y) * 0.4;
		float free_hand = smoothstep(0.021, 0.046, length(VERTEX.yz));
		float lean = smoothstep(-0.16, 0.02, along) * max(free_hand, smoothstep(0.0, 0.05, along));
		float upper = clamp((along - 0.268) / 0.322, 0.0, 1.0);
		VERTEX = (VERTEX - upper * lever_projection.xyz) / (1.0 - lean * lever_projection.w);
	}
}

float speckle(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	const vec3 x = vec3(1., 0., 0.);
	const vec3 y = vec3(0., 1., 0.);
	const vec3 z = vec3(0., 0., 1.);
	return mix(mix(mix(speckle(i), speckle(i+x), f.x),
		mix(speckle(i+y), speckle(i+x+y), f.x), f.y),
		mix(mix(speckle(i+z), speckle(i+x+z), f.x),
		mix(speckle(i+y+z), speckle(i+x+y+z), f.x), f.y), f.z) - .5;
}

void fragment() {
	if (taking_parcel) {
		vec3 eye = carton_from_eye[3].xyz;
		vec3 ray = mat3(carton_from_eye) * VERTEX;
		vec3 inv = (2. * step(vec3(0.), ray) - 1.) / max(abs(ray), vec3(.00001));
		vec3 center = -eye * inv;
		vec3 span = vec3(.249, .149, .179) * abs(inv);
		vec3 a = center - span;
		vec3 b = center + span;
		if (max(max(a.x, a.y), max(a.z, 0.)) < min(min(b.x, b.y), min(b.z, 1.))) discard;
	}
	vec3 p = (vec3(UV, UV2.x) - .5) * 400.;
	float part = UV2.y * 8.;
	vec3 ink = COLOR.rgb;
	float wear = grain(p * .11);
	float grain_fine = grain(p * 1.36);
	float scale = max(length(dFdx(p)), length(dFdy(p)));
	float detail = 1. - smoothstep(.5, 1.6, scale);
	vec2 perturb = vec2(dFdx(grain_fine), dFdy(grain_fine)) * detail;
	if (part < 1.5) {
		float nail = smoothstep(.28, .92, part) * (1. - glove);
		float tone = grain(p * .36);
		float edge = smoothstep(.07,.46,part) * (1. - smoothstep(.46,.83,part));
		vec3 hand = ink * skin / vec3(.694, .371, .236);
		// Leave the keratin lighter than the palm; dull the dirt held in the cuticles.
		hand = mix(hand, ink * .88, nail * .68);
		hand *= vec3(1., 1.009, 1.015) + vec3(.13,.225,.205) * wear;
		hand *= 1. + .115 * tone + .156 * grain_fine * detail;
		hand *= 1. - edge * (.28 + .24 * tone);
		hand = mix(hand, skin * (1.15 * ink.g + .45) * (1. + .46 * wear), glove);
		// Short-range occlusion under the thumb, between the fingers and
		// against the barrel. Leave the backs of the knuckles open to the key.
		float cavity = grip * (1. - COLOR.a);
		ALBEDO = hand * (1. - vec3(.30, .46, .51) * cavity);
		AO = 1. - .82 * cavity;
		AO_LIGHT_AFFECT = .54;
		ROUGHNESS = mix(.64 - .06 * grip + .25 * wear + .17 * grain_fine, .36, nail);
		SPECULAR = (.32 + nail * .14) * (1. - .58 * cavity);
		NORMAL = normalize(NORMAL + vec3(perturb * (.085 - .043 * nail), 0.));
		BACKLIGHT = vec3(.14, .041, .02) * (1. - glove) * (1. - cavity);
	} else {
		float cloth = 1. - smoothstep(2., 2.5, part);
		float brass = 1. - smoothstep(.01, .35, abs(part - 4.));
		float weave = sin(dot(p, vec3(3.32, 4.76, 3.26)));
		ink *= mix(vec3(1.), jacket / vec3(.066, .10, .086), cloth);
		ALBEDO = ink * (1. + .4 * wear + detail * (.5 * grain_fine + .08 * weave));
		METALLIC = brass * .79;
		SPECULAR = .24 + .2 * brass;
		ROUGHNESS = .76 + .09 * cloth - .36 * brass + .21 * wear;
		NORMAL = normalize(NORMAL + vec3(perturb * .18, 0.));
		RIM = .1 * cloth;
		RIM_TINT = .75;
	}
}
