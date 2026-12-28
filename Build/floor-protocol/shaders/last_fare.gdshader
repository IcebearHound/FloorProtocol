shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fare : source_color, filter_linear_mipmap_anisotropic;
uniform int cuts = 0;

void fragment() {
	vec2 p=vec2(UV.x,1.-UV.y)-.5;
	// Three bites from the cutter, not three black circles on the fare.
	for (int i=0;i<3;i++) {
		if (i>=cuts) { break; }
		if (length((p-vec2(.47,.30-.30*float(i)))*vec2(.212,.136))<.011) { discard; }
	}
	vec3 ink=texture(fare,vec2(.775*UV.x,UV.y)).rgb;
	ALBEDO=ink;
	ROUGHNESS=.86;
	EMISSION=ink*(OUTPUT_IS_SRGB?.132:.188);
	if (!FRONT_FACING) NORMAL=-NORMAL;
}
