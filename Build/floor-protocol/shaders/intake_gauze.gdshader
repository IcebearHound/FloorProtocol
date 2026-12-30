shader_type spatial;

// The first-person arm and its dressing share both skin weights and pose.
// Work around the forearm axis, in metres, rather than in camera space.
uniform mat4 mesh_to_wrap;
uniform mat3 wrap_to_mesh;
uniform sampler2D weave : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 arm;

void vertex() {
	arm = (mesh_to_wrap * vec4(VERTEX, 1.)).xyz;
	// Expand the ring, not the vertex normals: split seams in the skin
	// have coincident positions but need not have coincident normals.
	VERTEX += wrap_to_mesh * vec3(arm.x, 0., arm.z) * .052;
}

void fragment() {
	// Keep the two hems inside the 94 mm cut, clear of the vinyl strap.
	float angle = atan(arm.x, arm.z);
	float y = arm.y + .00063 * sin(3. * angle + arm.y * 48.);
	float hem = .04625 - abs(y);
	if (hem < 0. || length(arm.xz) > .078) { discard; }

	// Only the unprinted cotton on the left of the clinic linen atlas.
	float turn = angle / TAU;
	float lap = y * 54. - turn + .09 * sin(2. * angle + y * 36.);
	vec2 uv = vec2(.237 + .418 * turn, .5 - .094 * lap);
	float cotton = texture(weave, uv).r;
	if (OUTPUT_IS_SRGB) { cotton *= cotton; }
	float ridge = fract(lap + .36);
	float shadow = 1. - smoothstep(.02, .19, ridge);
	float lip = smoothstep(.76, .91, ridge) * (1. - smoothstep(.94, 1., ridge));
	float binding = 1. - smoothstep(.003, .006, hem);
	float tracer = 1. - smoothstep(.00055, .0015, abs(hem - .0035));
	vec3 dye = mix(vec3(.96, .934, .842), vec3(.29, .54, .53), tracer * .75);
	float folds = mix(1. - .44 * shadow + .22 * lip, .92, binding);
	folds *= .63 + .37 * smoothstep(0., .0022, hem);
	vec3 linen = dye * (.18 + .76 * cotton) * folds;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(linen) : linen;
	ROUGHNESS = .95;
	SPECULAR = .11;
}
