shader_type spatial;

// Only the pressed inner cup. The die, front glass and knurled collar are
// physical parts in front of it. The torch body is modelled in millimetres.
instance uniform float die_on = 0.0;
uniform vec3 aluminium : source_color = vec3(0.800, 0.835, 0.839);
uniform vec3 ceramic : source_color = vec3(0.929, 0.878, 0.769);
varying vec3 incident;
varying vec3 axis;
varying float radius;

void vertex() {
	incident = mat3(MODELVIEW_MATRIX) * (VERTEX - vec3(0.0, 0.0, -82.38));
	axis = -normalize(MODELVIEW_MATRIX[2].xyz);
	radius = length(VERTEX.xy);
}

void fragment() {
	ALBEDO = mix(ceramic, aluminium, COLOR.a);
	METALLIC = 0.72 * COLOR.a;
	ROUGHNESS = mix(0.70, 0.33, COLOR.a);

	// The beam reads head-on, then breaks into crescents as the observer
	// moves past the polished facets. The rim physically hides the far side.
	float facing = clamp(dot(axis, VIEW), 0.0, 1.0);
	float glint = clamp(dot(reflect(normalize(incident), NORMAL), VIEW), 0.0, 1.0);
	float shoulder = 1.0 - smoothstep(5.0, 20.0, radius);
	float far_wall = max(dot(NORMAL, VIEW - axis * facing), 0.0);
	float return_light = 0.045 + 0.10 * facing + 0.32 * shoulder
			+ 0.23 * pow(facing, 12.0) + 0.71 * pow(glint, 21.0)
			+ 0.19 * pow(glint, 5.0) + 5.5 * facing * facing * pow(far_wall, 5.0);
	vec3 radiance = vec3(1.0, 0.895, 0.72) * mix(0.81, return_light, COLOR.a);
	EMISSION = die_on * (OUTPUT_IS_SRGB ? sqrt(radiance) : radiance);
}
