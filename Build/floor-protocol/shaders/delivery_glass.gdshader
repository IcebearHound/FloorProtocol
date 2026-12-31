shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

varying float height;
void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float grazing = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float sky = smoothstep(-0.065, 0.39, ray.y);
	float rail = 1.0 - smoothstep(0.012, 0.092, abs(ray.y + 0.19*ray.x - 0.16*ray.z - 0.31));
	vec3 tint = mix(vec3(0.045,0.059,0.057), vec3(0.115,0.204,0.245), sky);
	float sheen = (sky + 0.56*rail) * (0.035 + 0.16*grazing);
	vec2 edge = min(UV, 1.0 - UV);
	// Rounded frit and a slight green shade band below the sun visors.
	float seal = smoothstep(0.041,0.066,length(max(vec2(0.0), vec2(0.071) - edge*vec2(1.38,0.66))));
	float header = smoothstep(0.74,1.0,UV.y);
	float density = 0.224 + 0.37*grazing + 0.16*header;
	tint *= 1.0 - 0.53*header;
	if (height < 0.7) {
		// The ribbed cover shares this pass with the glazing. Filter
		// the ribs out before they are narrower than a screen pixel.
		float x = UV.x * 14.0;
		float ribs = cos(x*6.283185) * (1.0 - smoothstep(0.16,0.46,fwidth(x)));
		tint = vec3(0.55,0.55,0.48) * (0.92 + 0.32*ribs);
		density = 0.43 + 0.08*ribs;
		sheen += 0.052 + 0.031*ribs;
		seal = 0.0;
	}
	tint = mix(tint,vec3(0.009,0.012,0.013),seal);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	EMISSION = vec3(0.69,0.81,0.96) * sheen * (1.0-seal);
	ALPHA = mix(density, 0.97, seal);
	METALLIC = 0.24;
	ROUGHNESS = 0.14 + 0.23*seal;
	SPECULAR = 0.62;
}
