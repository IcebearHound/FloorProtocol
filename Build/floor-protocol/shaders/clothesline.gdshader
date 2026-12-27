shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Interlaced souvenir print. Each eye (including a phone or a surveillance
// lens) resolves its own exposure. A rotation of the camera in place must
// not turn the picture; use the position of the lens in the mount's frame.
uniform sampler2D left_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D right_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool split = false;
varying flat float bearing;

void vertex() {
	vec3 eye = -MODELVIEW_MATRIX[3].xyz;
	bearing = dot(eye,normalize(MODELVIEW_MATRIX[0].xyz)) /
		max(.12,dot(eye,normalize(MODELVIEW_MATRIX[2].xyz)));
}

void fragment() {
	vec3 dye = texture(left_print,UV).rgb;
	// A two-millimetre ridge disappears at walking distance. Avoid adding
	// a moire pattern to the small image on the phone or to the CCTV feed.
	float pitch = fwidth(UV.x) * 468.;
	float tooth = (1. - smoothstep(.22,.48,pitch)) * sin(UV.x * TAU * 468.);
	if (split) {
		// The grooves sweep across the emulsion as the viewer crosses the
		// half-landing. No changes to the scene, clock or shared story state.
		float flip = smoothstep(.245,.303,bearing + (.5-UV.x)*.17 + tooth*.009);
		dye = mix(dye,texture(right_print,UV).rgb,flip);
	}
	vec2 edge = min(UV,1.-UV);
	float lip = smoothstep(0.,.027,min(edge.x*1.5,edge.y));
	ALBEDO = (dye*vec3(1.,.986,.977)+vec3(.006,.005,.004))*(.71+.29*lip)*(1.+.022*tooth);
	ROUGHNESS = .47 + .06*tooth;
	SPECULAR = .22;
}
