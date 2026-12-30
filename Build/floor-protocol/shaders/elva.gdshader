shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One opaque surface per moving part, including the lenses. No scene colour
// reads, cube captures, transparent sorting or overlapping glass shells.
instance uniform vec2 lamps = vec2(0.0); // headlight, tail / brake
// RGB is a display-space swatch. W chooses a finish, or -1 for bare alloy.
instance uniform vec4 body_coat = vec4(1.0, 0.509804, 0.078431, 0.0);
instance uniform vec4 rim_coat = vec4(0.0, 0.0, 0.0, -1.0);
varying vec3 local;
varying flat float surface;

void vertex() {
	local = VERTEX;
	surface = UV2.x;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float occlusion = COLOR.a;
	float metal = UV.y;
	float rough = UV.x;
	vec3 light = vec3(0.0);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	if (surface == 1.0 || (surface == 6.0 && rim_coat.w >= 0.0)) {
		vec4 coat = surface == 1.0 ? body_coat : rim_coat;
		base = pow(coat.rgb, vec3(2.2));
		float gloss = 1.0;
		metal = 0.37;
		rough = 0.24;
		// The narrow reflected strip
		// follows the sky rather than the camera, including in dark streets.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
		float horizon = ray.y + 0.19 * ray.x - 0.16 * ray.z;
		float strip = 1.0 - smoothstep(0.012, 0.09, abs(horizon - 0.31));
		float sky = smoothstep(-0.04, 0.38, ray.y);
		if (coat.w == 0.0) {
			base = mix(base * vec3(0.83, 0.59, 0.48), base * vec3(1.13, 1.27, 1.38), sky);
		} else if (coat.w == 1.0) {
			metal = 0.79; rough = 0.2;
			base *= 0.91 + 0.42 * sky;
		} else if (coat.w == 2.0) {
			metal = 0.045; rough = 0.8; gloss = 0.035;
		} else if (coat.w == 3.0) {
			metal = 0.42; rough = 0.48; gloss = 0.36;
		} else if (coat.w == 4.0) {
			metal = 0.58; rough = 0.195;
			float film = smoothstep(0.015, 0.54, edge + 0.14 * sky);
			base = mix(base, base.gbr + vec3(0.017, 0.02, 0.087), film);
		} else {
			// A bias-cut twill with a screen-space cutoff to prevent moiré.
			vec2 grain = vec2(local.x + local.y, local.z) * 93.0;
			vec2 warp = vec2(grain.x + grain.y, grain.x - grain.y);
			float detail = 1.0 - smoothstep(0.23, 0.69, length(fwidth(warp)));
			float weave = cos(warp.x * 3.14159) * cos(warp.y * 3.14159);
			base = base * (0.47 + 0.31 * detail * weave) + vec3(0.009);
			metal = 0.52; rough = 0.32 + detail * weave * 0.1; gloss = 0.58;
		}
		light = vec3(0.64, 0.77, 1.0) * (0.025 + 0.21 * edge) * (sky + strip) * gloss;
		light += base * 0.049;
		CLEARCOAT = 0.75 * gloss;
		CLEARCOAT_ROUGHNESS = 0.18;
	} else if (surface == 2.0) {
		light = vec3(1.0, 0.016, 0.005) * (0.085 + lamps.y);
	} else if (surface == 3.0) {
		light = vec3(0.82, 0.90, 1.0) * (0.04 + lamps.x);
	} else if (surface == 4.0) {
		// Object-space tread rolls with each rim. Fade the fine grooves
		// before their pitch becomes smaller than a pixel.
		float a = atan(local.y, local.z);
		float phase = 66.0 * a + abs(local.x) * 81.0;
		float detail = 1.0 - smoothstep(0.8, 2.9, fwidth(phase));
		float band = smoothstep(0.297, 0.321, length(local.yz));
		base *= 1.0 - 0.42 * band * detail * smoothstep(0.4, 0.85, cos(phase));
	} else if (surface == 5.0) {
		light = vec3(0.67, 0.81, 1.0) * lamps.x * 0.57;
	} else {
		light = vec3(0.039, 0.048, 0.068) * (0.3 + edge) * metal;
	}
	ALBEDO = (OUTPUT_IS_SRGB ? sqrt(base) : base) * mix(0.46, 1.0, occlusion);
	AO = occlusion;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = light * occlusion;
}
