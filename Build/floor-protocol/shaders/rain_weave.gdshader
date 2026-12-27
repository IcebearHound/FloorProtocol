shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// The atlas is also the height source for the raised warp and the little
// catches of light on the selvage. Derivatives stay in view space, even on
// the mirrored sleeve and the two sides of a torn strip of gauze.
uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float sizing;
uniform bool bronze;

void fragment() {
	vec3 wool = texture(atlas, UV).rgb;
	vec3 tone = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tone = pow(tone, vec3(2.2));
	}
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec3 sx = cross(vy, NORMAL);
	vec3 sy = cross(NORMAL, vx);
	float area = dot(sx, vx);
	float luma = dot(wool, vec3(.26,.61,.13));
	float height = sizing * (OUTPUT_IS_SRGB ? luma : sqrt(luma));
	vec3 grad = dFdx(height)*sx + dFdy(height)*sy;
	NORMAL = normalize(NORMAL - sign(area) * grad / max(abs(area), 1e-10));
	ALBEDO = tone * wool;
	ROUGHNESS = .81 - .18 * luma;
	SPECULAR = .22;
	BACKLIGHT = .07 * ALBEDO;
	if (bronze) {
		ALBEDO *= OUTPUT_IS_SRGB ? vec3(1.59,1.45,1.27) : vec3(2.78,2.37,1.88);
		ROUGHNESS = .55-.22*luma;
		METALLIC = .62;
		SPECULAR = .43;
		BACKLIGHT = vec3(0.);
	}
}
