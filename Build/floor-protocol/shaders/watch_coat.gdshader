shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Per-corner measurements live in UV2 so the cut of the uniform follows
// skin deformation, even when the two sleeves cross in a grab.
uniform sampler2D swatches : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int piece = 0;

float band(float offset, float half_width) {
	float aa = max(fwidth(offset) * .6, .0007);
	return 1. - smoothstep(half_width - aa, half_width + aa, abs(offset));
}

vec3 cloth(vec2 quadrant, vec2 coord) {
	// Mirror the scan inside its own borders rather than wrapping into the iris.
	vec2 p = .009 + .482 * abs(fract(coord * .5) * 2. - 1.);
	return textureGrad(swatches, quadrant + p, dFdx(coord) * .482, dFdy(coord) * .482).rgb;
}

float stamp(vec2 p) {
	float zero = band(length(vec2((p.x + .26) * 1.95, p.y)) - .325, .069);
	float seven = max(band(p.y - .335,.051) * band(p.x - .245,.193),
		band(p.x - .257 - p.y * .4,.053) * band(p.y + .018,.362));
	return max(zero,seven);
}

void fragment() {
	vec2 cut = UV2;
	vec3 weave = cloth(vec2(0.,.5), UV * 3.2);
	vec3 sack = cloth(vec2(.5,0.), UV * 2.3);
	float grain = dot(sack, vec3(.27,.58,.15));
	float worn = smoothstep(.07,.43,grain);
	float front = smoothstep(.47,.56,COLOR.r);
	vec3 thread = vec3(.47,.31,.133) * (.48 + grain);
	vec3 ink = vec3(.017,.009,.006);
	vec3 base = weave * vec3(.85,.84,.77) * (.7 + .58 * worn);
	float rough = .83;
	if (piece == 0) {
		// Tar wicks down through the weave underneath the inspection glass.
		vec2 d = cut - vec2(.0,.23);
		float burn = (1. - smoothstep(.142,.204,length(d) + .053 * (grain - .19))) * front;
		float run = (1. - smoothstep(.032,.13,abs(d.x + .026 * sin(12. * d.y)))) * front;
		float drip = step(d.y,-.05) * run * clamp(.65 - grain * 1.5,0.,1.);
		base = sack * vec3(.89,.91,.88) * (1. - .82 * burn - .65 * drip);
		// Double rows of cross-stitches run up the sides of the hood.
		float seam = abs(cut.x) - .134 + .019 * sin(cut.y * 11.);
		float stitch = band(fract((cut.y + seam * .61) * 48.) - .5,.089);
		base *= 1. - .72 * band(seam,.004);
		base = mix(base, ink * .53, stitch * band(seam,.016));
		base *= .61 + .39 * smoothstep(-.06,.06,cut.y);
		rough = mix(.94,.54,burn);
	} else if (piece == 1) {
		float yoke = cut.y + .203 + .24 * abs(cut.x);
		float edge = cut.x + .016 - .008 * sin(cut.y * 8.);
		float stripe = max(band(yoke,.016),band(yoke - .033,.003));
		base = mix(base, mix(vec3(.104,.035,.009),thread,.82), stripe * (.63 + .34 * worn));
		base *= 1. - .35 * band(yoke + .026,.002);
		base = mix(base, .46 * base, band(edge,.023) * front);
		base = mix(base, thread * .63, front * band(edge,.003) * step(.49,fract(cut.y * 149.)));
		float belt = cut.y + .65 + .031 * cut.x;
		base = mix(base,ink * (.41 + grain),band(belt,.034));
		base += thread * .4 * band(abs(belt) - .029,.0015);
		vec2 patch = (cut - vec2(.127,-.31)) / .097;
		float label = band(max(abs(patch.x),abs(patch.y)*1.24),.625) * front;
		float border = band(max(abs(patch.x),abs(patch.y)*1.24)-.564,.027);
		vec3 number = mix(ink,vec3(.52,.41,.27),max(stamp(patch),border));
		base = mix(base, number * (.42 + worn),label);
	} else if (piece == 2) {
		float cuff = abs(cut.x) - .89;
		base = mix(base,thread,band(cuff,.012) + band(cuff + .031,.004));
		float rubber = smoothstep(.025,.033,cuff);
		base = mix(base, vec3(.03,.022,.017) * (.33 + 1.41 * grain + .63 * worn),rubber);
		rough = mix(.78,.57,rubber);
	} else {
		float boot = 1. - smoothstep(-1.34,-1.326,cut.y);
		base *= .72;
		float knee = cut.y + 1.206;
		base *= 1. - .42 * band(knee,.085);
		base += thread * .23 * band(abs(knee)-.078,.002);
		base = mix(base, vec3(.029,.024,.02)*(.47+grain+worn),boot);
		base += thread * .29 * band(cut.y + 1.34,.006);
		rough = mix(.89,.61,boot);
	}
	ALBEDO = max(vec3(.0005),base);
	ROUGHNESS = rough;
	SPECULAR = .29;
}
