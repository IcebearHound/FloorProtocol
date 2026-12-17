shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

void fragment() {
	vec2 pos = UV * vec2(3.8,4.1);
	float detail = 1.-smoothstep(2.,6.,length(fwidth(pos)));
	float knit = sin(pos.x + 1.4 * cos(pos.y));
	float weave = 1. + .22 * knit * detail + .11 * sin(UV.x*.38) * sin(UV.y*.28);
	vec3 cloth = vec3(.014,.016,.021);
	ALBEDO = cloth * weave * mix(1.7,1.,COLOR.r) * COLOR.g;
	ROUGHNESS = .89;
	SPECULAR = .16;
}
