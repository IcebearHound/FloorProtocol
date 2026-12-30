shader_type sky;

// The same disc lights the roofs. The sky is not a panorama: even a high
// security camera sees only air beyond the actual city silhouettes.
uniform vec3 key_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 glow_direction;
uniform vec4 zenith : source_color;
uniform vec4 horizon : source_color;
uniform vec4 cloud_light : source_color;
uniform vec4 disc_color : source_color;
uniform float afterglow;
uniform float night = 0.0;
uniform float key_strength = 1.0;
uniform float storm = 0.0;
uniform sampler2D cloud_tex_01 : repeat_enable, filter_linear_mipmap;
uniform sampler2D cloud_tex_02 : repeat_enable, filter_linear_mipmap;
uniform vec2 wind_speed = vec2(0.018, 0.01);
// Only visible clouds move. Keep the clock out of sky-material updates
// so the independent, cloudless reflection does not re-filter every frame.
global uniform float fp_cloud_seconds;

float stars(vec3 ray) {
	// Stagger the pinpricks on a hemisphere, not a screen-space noise layer.
	vec2 p = ray.xz / (1.0 + max(ray.y, 0.0)) * 310.0;
	vec2 dx = dFdx(p), dy = dFdy(p);
	float pixel2 = max(dot(dx, dx), dot(dy, dy));
	if (ray.y <= 0.10 || pixel2 >= 1.44) return 0.0;
	vec3 h = fract(floor(p).xyx * vec3(0.109, 0.133, 0.167));
	h += dot(h, h.yzx + 19.31);
	vec3 r = fract((h.xxy + h.yzz) * h.zyx);
	// Broaden a subpixel star without increasing its total light. Let an
	// undersampled field disappear gradually in a low-resolution view.
	float d = length(fract(p) - 0.32 - 0.36 * r.xy);
	float width2 = clamp(0.49 * pixel2, 0.04, 0.1024);
	float point = (1.0 - smoothstep(0.0, sqrt(width2), d)) * (0.04 / width2);
	return smoothstep(0.986, 1.0, r.z) * point * (1.0 - smoothstep(0.36, 1.44, pixel2));
}

// Indirect light, in linear radiance. Cool upper hemisphere, muted ground
// return and one broad key reflection. No noise lookups in the cube pass.
vec3 irradiance(vec3 ray) {
	vec3 ground = mix(vec3(0.097, 0.076, 0.061), vec3(0.016, 0.017, 0.022), night);
	vec3 dome = mix(vec3(0.188, 0.284, 0.426), vec3(0.050, 0.087, 0.145), night);
	float high = smoothstep(-0.42, 0.92, ray.y);
	vec3 indirect = mix(ground, dome, high);
	float facing = max(0.0, dot(ray, key_direction));
	vec3 key = mix(vec3(0.55, 0.46, 0.35), vec3(0.078, 0.138, 0.205), night);
	float west = max(dot(ray, glow_direction), 0.0);
	indirect += mix(0.28, 0.08, night) * vec3(1.0, 0.38, 0.13) * afterglow * west * west;
	indirect += key_strength * key * pow(facing, 13.0);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		indirect = pow(indirect, vec3(1.0 / 2.2));
	#endif
	return indirect;
}

vec3 visible_sky(vec3 ray) {
	float y = max(0.0, ray.y);
	float dist = length(ray - key_direction);
	float facing = max(dot(ray, key_direction), 0.0);
	vec3 sky_tint = mix(horizon.rgb, zenith.rgb, 1.0 - pow(1.0 - y, 3.1));
	// The last warm light sits at the western horizon even after the moon rises.
	float band = pow(max(0.0, dot(ray, glow_direction)), 3.0) * exp(-4.0 * y);
	sky_tint += vec3(1.0, 0.29, 0.085) * afterglow * band;
	vec3 aureole = key_strength * disc_color.rgb * (0.22 * pow(facing, 9.0) + 0.38 * exp(-dist * 10.0));
	sky_tint += aureole * mix(1.0, 0.09, night);

	// Two seamless, differently advected noise fields. Bending the near-
	// horizon projection avoids the singularity of a ray/plane intersection.
	vec2 wind = wind_speed * fp_cloud_seconds * 0.043;
	vec2 uv = ray.xz / (y + 0.12) * vec2(0.125, 0.165);
	float broad = texture(cloud_tex_02, uv + wind).r;
	float detail = texture(cloud_tex_01, uv * 1.75 + wind * 1.42).r;
	float edge = texture(cloud_tex_01, uv * 4.9 + wind * 3.4).r;
	float density = dot(vec3(broad, detail, edge), vec3(0.54, 0.32, 0.14));
	float cover = smoothstep(0.463, 0.645, density + storm * 0.239) * smoothstep(0.014, 0.18, y);
	float body = smoothstep(0.52, 0.76, density + storm * 0.105);
	vec3 cloud = mix(cloud_light.rgb, mix(zenith.rgb, horizon.rgb, 0.49), body * 0.86);
	cloud += aureole * (1.0 - body) * mix(1.45, 0.13, night);
	if (night > 0.0) {
		sky_tint += night * vec3(0.14, 0.18, 0.21) * stars(ray) * smoothstep(0.1, 0.52, y);
	}
	float radius = mix(0.016, 0.021, night);
	float rim = max(0.0015, 0.55 * fwidth(dist));
	float disc = 1.0 - smoothstep(radius - rim, radius + rim, dist);
	float glow = exp(-abs(dist - radius) * 54.0);
	sky_tint += key_strength * disc_color.rgb * (disc * mix(5.0, 1.8, night) + glow * mix(0.48, 0.11, night));
	return mix(sky_tint, cloud, cover * (0.88 + 0.12 * storm)) * (1.0 + 0.62 * min(ray.y, 0.0));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = irradiance(EYEDIR);
	} else {
		COLOR = visible_sky(EYEDIR);
	}
}
