shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

// Project into a small volume at the sole/base. Only a real surface within
// centimetres of it can catch the shadow. A carried parcel leaves no floating
// decal, and a wall between the viewer and an actor stays untouched.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
varying flat vec3 centre;
varying flat mat3 local_space;
varying flat float opacity;
varying flat float parcel;

void vertex() {
	centre = MODELVIEW_MATRIX[3].xyz;
	local_space = inverse(mat3(MODELVIEW_MATRIX));
	opacity = 1.0 - smoothstep(8.0, 16.0, length(centre));
	parcel = INSTANCE_CUSTOM.r;
}
void fragment() {
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, z) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, z);
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 p = local_space * (view.xyz / max(view.w, 0.00001) - centre);
	float surface = 1.0 - smoothstep(0.07, 0.42, abs(p.y));
	float pool = 1.0 - smoothstep(0.03, 0.5, length(p.xz));
	vec2 sole = vec2(abs(p.x)-0.125, p.z);
	float contact = 1.0 - smoothstep(0.025, 0.255, length(sole));
	ALBEDO = vec3(0.0);
	float base = max(abs(p.x), abs(p.z));
	float carton = 0.53 * (1.0 - smoothstep(0.23, 0.48, base));
	ALPHA = mix(0.29 * pool + 0.38 * contact, carton, parcel) * surface * opacity;
}
