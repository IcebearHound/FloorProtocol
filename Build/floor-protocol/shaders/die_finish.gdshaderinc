// shop.dye and mill.glb store *linear* paint and baked contact in COLOR_0.
// In Compatibility the source_color sampler returns display values. Encode
// the vertex tint once, not the atlas again or the shader's light output.
vec3 die_tint(vec3 paint) {
	if (OUTPUT_IS_SRGB) {
		return mix(12.92 * paint, 1.055 * pow(paint, vec3(1.0 / 2.4)) - .055,
			step(vec3(.0031308), paint));
	}
	return paint;
}

// Relief in view metres, independent of the UV cuts on pipes and sleeves.
// Project the slope onto the face and smoothly limit it at grazing angles
// so a printed edge can't turn the normal sideways and flash white.
vec3 die_normal(vec3 n, vec3 position, float tooth, float millimetres) {
	if (millimetres == 0.) return n;
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 a = cross(dy, n);
	vec3 b = cross(n, dx);
	float det = dot(dx, a);
	vec3 gradient = (a * dFdx(tooth) + b * dFdy(tooth)) * (.001 * millimetres);
	float scale = inversesqrt(max(1e-18, det * det + 6.25 * dot(gradient, gradient)));
	return normalize(n - gradient * (sign(det) * scale));
}

// Recesses collect matte oxide. Exposed peaks catch the long, soft
// reflection. Plain metal and paper without a map keep their own finish.
float die_roughness(float base, float metal, float tooth, float millimetres) {
	float spread = min(1., millimetres * 4.) * (.13 + .18 * metal);
	return base + (.54 - tooth) * spread;
}
