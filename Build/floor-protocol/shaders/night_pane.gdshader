shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D mist : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec2 st=UV*vec2(1.8,1.);
	float haze=texture(mist,st).r;
	float bead=texture(mist,st*vec2(2.08,.894)-vec2(.0,TIME*.056)).g;
	float rim=smoothstep(.24,.49,abs(UV.y-.5));
	float shine=pow(1.-abs(dot(VIEW,NORMAL)),2.);
	ALBEDO=vec3(.128,.25,.243)*(haze+.14*bead);
	SPECULAR=.49;
	ROUGHNESS=.163+rim*.18;
	ALPHA=.067+clamp(haze*.47+rim*.083+bead*.21+shine*.24,.0,.71);
}
