shader_type spatial;
// PropSurface stores its millimetre face in local XZ and its depth in Y.
// Keep bare screw heads, painted clips and the safety grip distinguishable.
uniform sampler2D enamel : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 paint_uv;

void vertex() {
	paint_uv = (VERTEX.xz + NORMAL.xz * VERTEX.y) / .36 + .5;
}

void fragment() {
	vec3 scan = texture(enamel, paint_uv).rgb;
	float scratch = smoothstep(.32, .51, scan.g);
	float oxide = smoothstep(.014, .16, scan.r - scan.b);
	float grip = step(.48, COLOR.r);
	float clip = 1. - step(.069, COLOR.r);
	vec3 base = pow(max(COLOR.rgb, vec3(.0001)), vec3(.4545));
	base = mix(base, base * .46 + scan * .85, clip);
	base += (scan.g - .28) * .62;
	base = mix(base, vec3(.52, .29, .145), oxide * .65);
	base = mix(base, vec3(.78, .77, .70), scratch * .74);
	vec3 paint = pow(clamp(base, vec3(.01), vec3(1.)), vec3(2.2));
	ALBEDO = OUTPUT_IS_SRGB ? pow(paint, vec3(.4545)) : paint;
	METALLIC = mix(.32 + .31 * (1. - clip) - .24 * grip, .8, scratch);
	ROUGHNESS = clamp(.60 + .2 * oxide - .36 * scratch - .13 * grip, .2, .85);
	EMISSION = OUTPUT_IS_SRGB ? pow(paint * .13, vec3(.4545)) : paint * .13;
}
