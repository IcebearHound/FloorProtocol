shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

// Project into a small volume at the sole/base. Only a real surface within
// centimetres of it can catch the shadow. A carried parcel leaves no floating
// decal, and a wall between the viewer and an actor stays untouched.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool fitted_base = false;
varying flat vec3 centre;
varying flat mat3 local_space;
varying flat float opacity;
varying flat float shape;

void vertex() {
	centre = MODELVIEW_MATRIX[3].xyz;
	local_space = inverse(mat3(MODELVIEW_MATRIX));
	opacity = 1.0 - smoothstep(8.0, 16.0, length(centre));
	shape = 3.0 * INSTANCE_CUSTOM.r;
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
	// Exclude vertical faces when a shoe steps next to a door or kerb.
	vec3 n=cross(dFdx(p),dFdy(p));
	float up=smoothstep(.22,.64,abs(n.y)*inversesqrt(max(dot(n,n),1e-18)));
	float surface = 1.0 - smoothstep(0.07, 0.42, abs(p.y));
	float pool = 1.0 - smoothstep(0.03, 0.5, length(p.xz));
	float ink = .26 * pool;
	if (fitted_base && (shape > 2.5 || shape < .5)) {
		// Fruit, cup and foot contacts are round, not paired shoes.
		ink=.65*(1.-smoothstep(.103,.50,length(p.xz)));
	} else if (shape > 2.5) {
		vec2 sole=vec2(abs(p.x)-.125,p.z);
		ink+=.38*(1.-smoothstep(.025,.255,length(sole)));
	} else if (shape > 1.5) {
		vec2 sole=vec2(p.x,max(0.,abs(p.z)-.095));
		ink=.54*(1.-smoothstep(.08,.42,length(sole)))+.27*(1.-smoothstep(.15,.50,length(p.xz)));
	} else if (shape > .5) {
		ink=.53*(1.-smoothstep(fitted_base ? .30 : .23,.48,max(abs(p.x),abs(p.z))));
	}
	ALBEDO=vec3(0.);
	float mark=ink*surface*opacity*up;
	if (fitted_base && !OUTPUT_IS_SRGB) {
		// Alpha compositing before the transfer curve needs a denser
		// contact for the same visible reduction in reflected light.
		mark=1.-(1.-mark)*(1.-mark);
	}
	ALPHA=mark;
}
