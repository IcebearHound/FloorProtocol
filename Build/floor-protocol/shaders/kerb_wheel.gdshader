shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The factory stamping has small individual vents. Even when the holes
// fall below a pixel the rolled lip and recessed channel should survive.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 radial;

void vertex() {
	radial = VERTEX.yz;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	vec3 raw = texture(atlas, UV).rgb;
	vec3 base = OUTPUT_IS_SRGB ? pow(raw,vec3(2.2)) : raw;
	float metal = COLOR.g;
	float rough = COLOR.r;
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 light = vec3(.04,.057,.066) * metal * (.48 + edge);

	// Local metres about the original spindle, not a camera-facing decal.
	float r = length(radial);
	float aa = clamp(.5 * fwidth(r), .001, .037);
	float cover = smoothstep(.018,.046 + aa,r) * (1.0 - smoothstep(.191 - aa,.210 + aa,r));
	float channel = 1.0 - smoothstep(.010,.030 + aa,abs(r - .161));
	float bead = 1.0 - smoothstep(.002,.010 + aa,abs(r - .193));
	float rise = 1.0 - smoothstep(.012,.059 + aa,abs(r - .090));
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float sky = smoothstep(-.32,.45,ray.y + radial.x * 1.55);
	base *= mix(vec3(1.0),vec3(.45,.49,.54) * (1.0 - .77 * channel + .26 * rise + .56 * bead),cover);
	light = mix(light,vec3(.028,.036,.048) * (.18 + sky) * (.62 + .34 * rise + bead - .55 * channel),cover);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(base) : base;
	METALLIC = mix(metal,.62,cover);
	ROUGHNESS = mix(rough,.42 + .12 * channel - .13 * bead,cover);
	EMISSION = light;
}
