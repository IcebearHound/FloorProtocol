shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
// The old fluorescent tube goes out. The white sheet and the light on the
// vinyl immediately around it are the last part of the corridor to fade.
uniform sampler2D layer_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 under_sheet;
uniform float weight;

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

void fragment(){
	float z=textureLod(layer_depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
	vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 eye=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 shift=mat3(INV_VIEW_MATRIX)*(eye.xyz/max(.00001,eye.w));
	vec3 p=CAMERA_POSITION_WORLD+shift-under_sheet;
	vec3 diff=p*vec3(.58,1.14,1.);
	float radius=smoothstep(.42,1.42,length(diff));
	float ceiling=smoothstep(.58,.91,p.y);
	float vignette=smoothstep(.12,.64,length(SCREEN_UV-.5));
	float power=mix(.065,.73,radius)+.13*vignette+.09*ceiling;
	ALBEDO=OUTPUT_IS_SRGB ? vec3(.024,.043,.048) : vec3(.002,.006,.007);
	ALPHA=weight*min(.89,power)*smoothstep(.42,.84,length(shift));
}
