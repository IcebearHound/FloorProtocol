// Swatches are in display space. Evaluate the same finish in the paint
// booth, on the road and on static showroom exhibits.
void lacquer(vec4 coat, vec3 local, vec3 reflection, float edge,
		out vec3 base, out float metal, out float rough, out vec3 light, out float gloss) {
	base = pow(coat.rgb, vec3(2.2));
	gloss = 1.0;
	metal = 0.37;
	rough = 0.24;
	// The narrow reflected strip follows the sky rather than the camera, including in dark streets.
	vec3 ray = reflection;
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
 }
