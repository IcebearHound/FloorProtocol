shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Same carbon sheet as the clipped 3F handover log. Only the reverse
// impression shows through to the gallery. Keep both grips on the plane.
uniform sampler2D prints : source_color, repeat_disable, filter_linear_mipmap_anisotropic;

void vertex() {
	float curl = smoothstep(.0, .48, .48 - UV.y);
	VERTEX.z += curl * (.014 * UV.x - .003);
	NORMAL = normalize(vec3(-.05 * curl, -.16 * UV.x * curl, 1.));
}

void fragment() {
	vec2 at = vec2(.340,.006) + vec2(1. - UV.x, UV.y) * .320;
	vec3 ink = texture(prints, at).rgb;
	vec3 fibre = vec3(.914,.873,.747);
	if (!OUTPUT_IS_SRGB) fibre *= fibre;
	float crease = 1. - smoothstep(.0,.016,abs(UV.y-.45));
	vec3 face = FRONT_FACING ? mix(fibre,ink,.23) : ink;
	ALBEDO = mix(face, fibre*.66, .32*crease);
	ROUGHNESS = .88;
}
