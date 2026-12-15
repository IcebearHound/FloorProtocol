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
uniform bool night;
uniform sampler2D cloud_tex_01 : repeat_enable, filter_linear_mipmap;
uniform sampler2D cloud_tex_02 : repeat_enable, filter_linear_mipmap;
uniform vec2 wind_speed = vec2(0.018, 0.01);

float stars(vec3 ray) {
	// Stagger the pinpricks on a hemisphere, not a screen-space noise layer.
	vec2 p = ray.xz / (1.0 + ray.y) * 310.0;
	vec3 h = fract(floor(p).xyx * vec3(0.109, 0.133, 0.167));
	h += dot(h, h.yzx + 19.31);
	vec3 r = fract((h.xxy + h.yzz) * h.zyx);
	float d = length(fract(p) - 0.18 - 0.64 * r.xy);
	return smoothstep(0.986, 1.0, r.z) * (1.0 - smoothstep(0.0, 0.20, d));
}

void sky() {
	vec3 ray = EYEDIR;
	float y = max(0.0, ray.y);
	float dist = length(ray - key_direction);
	float facing = max(dot(ray, key_direction), 0.0);
	vec3 sky_tint = mix(horizon.rgb, zenith.rgb, 1.0 - pow(1.0 - y, 3.1));
	// The last warm light sits at the western horizon even after the moon rises.
	float band = pow(max(0.0, dot(ray, glow_direction)), 3.0) * exp(-4.0 * y);
	sky_tint += vec3(1.0, 0.29, 0.085) * afterglow * band;
	vec3 aureole = disc_color.rgb * (0.22 * pow(facing, 9.0) + 0.38 * exp(-dist * 10.0));
	sky_tint += aureole * (night ? 0.09 : 1.0);

	// Two seamless, differently advected noise fields. Bending the near-
	// horizon projection avoids the singularity of a ray/plane intersection.
	vec2 wind = wind_speed * TIME * 0.043;
	vec2 uv = ray.xz / (y + 0.12) * vec2(0.125, 0.165);
	float broad = texture(cloud_tex_02, uv + wind).r;
	float detail = texture(cloud_tex_01, uv * 1.75 + wind * 1.42).r;
	float edge = texture(cloud_tex_01, uv * 4.9 + wind * 3.4).r;
	float density = dot(vec3(broad, detail, edge), vec3(0.54, 0.32, 0.14));
	float cover = smoothstep(0.463, 0.645, density) * smoothstep(0.014, 0.18, y);
	float body = smoothstep(0.52, 0.76, density);
	vec3 cloud = mix(cloud_light.rgb, mix(zenith.rgb, horizon.rgb, 0.49), body * 0.86);
	cloud += aureole * (1.0 - body) * (night ? 0.13 : 1.45);
	if (night && ray.y > 0.06) {
		sky_tint += vec3(0.14, 0.18, 0.21) * stars(ray) * smoothstep(0.1, 0.52, y);
	}
	float radius = night ? 0.021 : 0.016;
	float disc = 1.0 - smoothstep(radius - 0.0015, radius + 0.0015, dist);
	float glow = exp(-abs(dist - radius) * 54.0);
	sky_tint += disc_color.rgb * (disc * (night ? 1.8 : 5.0) + glow * (night ? 0.11 : 0.48));
	COLOR = mix(sky_tint, cloud, cover * 0.88) * (1.0 + 0.62 * min(ray.y, 0.0));
}
