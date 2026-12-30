shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;

// Contact shading for optical views without engine SSAO. A box at the
// house limits both the raster footprint and the receivers. No feedback
// buffer, frame history or player position (including in a CCTV feed).
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform int spokes = 8;
uniform vec4 fine_detail; // centre in the box, radius in metres
varying flat vec3 centre;
varying flat vec3 detail;
varying flat mat3 to_unit;

void vertex() {
	centre = MODELVIEW_MATRIX[3].xyz;
	detail = (MODELVIEW_MATRIX * vec4(fine_detail.xyz, 1.)).xyz;
	to_unit = inverse(mat3(MODELVIEW_MATRIX));
}

vec3 position_at(vec2 uv, mat4 unproject) {
	float z = textureLod(scene_depth, uv, 0.).r;
	vec3 ndc = vec3(uv * 2. - 1., z);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ndc.z = z * 2. - 1.;
	#endif
	vec4 view = unproject * vec4(ndc, 1.);
	return view.xyz / max(view.w, .00001);
}

float horizon(vec3 delta, vec3 normal) {
	float d2 = dot(delta, delta);
	// The angular bias keeps a flat wall flat. A chair elsewhere in
	// the image must not throw an outline on the wall behind it.
	float height = dot(normal, delta) * inversesqrt(d2 + .000001);
	return max(0., height - .085) * (1. - smoothstep(.042, .16, d2)) / (1. + 34. * d2);
}

void fragment() {
	vec3 view = position_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 point = abs(to_unit * (view - centre));
	vec3 dx = dFdx(view), dy = dFdy(view);
	ALBEDO = vec3(0.);
	ALPHA = 0.;
	float edge = max(max(point.x, point.y), point.z);
	if (edge < .5 && -view.z < 11.) {
		vec2 size = vec2(textureSize(scene_depth, 0));
		// A hardware derivative straddling a silhouette uses the wall
		// behind the object. Recover the nearer tangent on that axis.
		float optical_scale = size.y * abs(PROJECTION_MATRIX[1][1]);
		float jump = 6. * abs(view.z) / optical_scale;
		if (abs(dx.z) > jump) {
			vec2 step_x = vec2(1. / size.x, 0.);
			vec3 a = position_at(SCREEN_UV + step_x, INV_PROJECTION_MATRIX) - view;
			vec3 b = view - position_at(SCREEN_UV - step_x, INV_PROJECTION_MATRIX);
			dx = abs(a.z) < abs(b.z) ? a : b;
		}
		if (abs(dy.z) > jump) {
			vec2 step_y = vec2(0., 1. / size.y);
			vec3 a = position_at(SCREEN_UV + step_y, INV_PROJECTION_MATRIX) - view;
			vec3 b = view - position_at(SCREEN_UV - step_y, INV_PROJECTION_MATRIX);
			dy = abs(a.z) < abs(b.z) ? a : b;
		}
		vec3 normal = cross(dx, dy);
		normal *= inversesqrt(max(dot(normal, normal), 1e-18));
		if (dot(normal, view) > 0.) {normal = -normal;}
		// A fixed spiral gives a temporally stable image on glassless
		// CCTV and at sub-native render scale. Round to depth texels,
		// otherwise a sloping surface appears to occlude itself.
		float radius = clamp(.077 * optical_scale / max(.01, -view.z), 7., 46.);
		// Room-sized taps stamp a row of false hands across the dial.
		// Keep the contacts at their roots, even through a zoom lens.
		float span = smoothstep(0., .22, length(view - detail) - fine_detail.w);
		radius = mix(3.5, radius, span);
		vec2 direction = vec2(.924, .383);
		// 144° closes the five-point star. Using the eight-spoke step
		// for both left one quadrant undersampled in the low preset.
		bool compact = spokes == 5;
		vec2 step_cs = compact ? vec2(-.809017,.587785) : vec2(-.707107,.707107);
		mat2 advance = mat2(step_cs, vec2(-step_cs.y, step_cs.x));
		float shade = 0.;
		for (int i = 0; i < spokes; i++) {
			vec2 turn = direction;
			float sample_max = 0.;
			// Low: keep every root tap; stagger the longer taps over
			// the footprint. Ten neighbours rather than fifteen.
			float reach = compact ? radius * (.37 + .15 * float(i)) : radius;
			for (int j = 0; j < (compact ? 2 : 3); j++) {
				float r = j == 0 ? 1.65 : (j == 1 && !compact ? radius * .32 : reach);
				vec2 uv = SCREEN_UV + round(turn * r) / size;
				if (all(greaterThan(uv, vec2(0.))) && all(lessThan(uv, vec2(1.)))) {
					sample_max = max(sample_max, horizon(position_at(uv, INV_PROJECTION_MATRIX) - view, normal));
				}
				turn = mat2(vec2(.945,.327),vec2(-.327,.945)) * turn;
			}
			shade += sample_max;
			direction = advance * direction;
		}
		float strength = OUTPUT_IS_SRGB ? .96 : 1.72;
		ALPHA = min(.81, shade * strength / float(spokes)) * (1. - smoothstep(8.,11.,-view.z)) * (1. - smoothstep(.47,.5,edge));
	}
}
