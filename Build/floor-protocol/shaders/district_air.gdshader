shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

// One depth-only sample per optical pixel. Use the viewing camera, not
// player position: someone in the tunnel can still be watching the street.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 horizon : source_color;
uniform vec3 glow_direction;
uniform float density;
uniform float afterglow;
// Above-grade road strips and the actual positions of the municipal bulbs.
uniform sampler2D pavement : repeat_disable, filter_nearest;
uniform sampler2D posts : repeat_disable, filter_nearest;
uniform sampler2D tooth : repeat_enable, filter_linear_mipmap;
uniform vec3 district_origin;
uniform float lamp_height;
uniform float wetness;
uniform float lamp_power;
uniform float intensity;

// Short, expanding crowns stop moving as the front passes. Vary the
// centre and interval, so a single patch of water never pulses in sync.
float drop_rings(vec2 position) {
	vec2 tile = position * 2.35;
	vec3 grain = fract(floor(tile).xyx * vec3(.1031, .1030, .0973));
	grain += dot(grain, grain.yxz + 33.33);
	vec3 seed = fract((grain.xxy + grain.yzz) * grain.zyx);
	float time = TIME * (.86 + .72 * seed.z) + seed.x;
	float t = fract(time) * 2.88;
	vec2 centre = .31 + .38 * fract(seed.xy + floor(time) * vec2(.618, .41));
	float gap = abs(length(fract(tile) - centre) - t * .27);
	return (1. - smoothstep(.002, .034, gap)) * max(0., 1. - t);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
void fragment() {
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, z) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, z);
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 offset = mat3(INV_VIEW_MATRIX) * (view.xyz / max(view.w, 0.00001));
	float ground = min(CAMERA_POSITION_WORLD.y, CAMERA_POSITION_WORLD.y + offset.y);
	ALBEDO = horizon.rgb;
	ALPHA = 0.0;
	// Skip scattering on the sky, the first twelve metres and below grade.
	float d2 = dot(offset, offset);
	if (z > 0.0 && d2 > 144.0 && ground > -1.7) {
		float d = sqrt(d2);
		float depth = d - 12.0;
		float haze = (1.0 - exp(-depth * density)) * smoothstep(0.0, 26.0, depth);
		float toward = max(dot(offset / d, glow_direction), 0.0);
		ALBEDO += afterglow * vec3(0.86, 0.27, 0.10) * pow(toward, 4.0);
		ALPHA = min(haze, 0.88) * smoothstep(-1.7, 0.0, ground);
	}
	vec3 here = CAMERA_POSITION_WORLD - district_origin + offset;
	// Resolve only the shallow ground band, never the player's hands, a
	// basement, a distant skyline or an upper storey. The receiver mask
	// excludes interiors that happen to share the street's elevation.
	if (wetness > 0.01 && z > 0. && here.y > -0.045 && here.y < .225
			&& offset.y < -.36 && d2 < 1521.) {
		vec2 city = vec2(420.,300.);
		float floor_type = textureLod(pavement, here.xz/city+.5, 0.).r;
		if (floor_type > .60) {
			float d = sqrt(d2);
			vec2 grain = textureLod(tooth, here.xz * .24, clamp(log2(max(.02,d*.16)),0.,5.)).rg - vec2(.608,.65);
			float worn = textureLod(tooth, here.zx * .058, 1.).r;
			float crown = 0.;
			if (intensity > 0. && d2 < 81.) {
				crown = drop_rings(here.xz) * intensity * (1. - smoothstep(4., 9., d));
			}
			float film = .18 + .82 * smoothstep(.57, .68, worn + .31 * grain.x);
			float fresnel = pow(clamp(1.+offset.y/d,0.,1.),3.);
			float sheen = film * fresnel * mix(.42,.21,lamp_power);
			vec3 sky = horizon.rgb * mix(.86,1.42,lamp_power);
			// Project a mirror ray onto the real lamps. The broad lobe
			// breaks into flecks across the tooth of the wet asphalt.
			vec2 slope = offset.xz / (-offset.y);
			vec2 hit = here.xz + slope * (lamp_height - here.y);
			vec4 bulb = textureLod(posts, hit/city+.5, 0.);
			if (lamp_power > .02 && bulb.a > .1) {
				vec2 target = here.xz + slope * (bulb.z - here.y) - bulb.xy;
				vec2 forward = normalize(offset.xz+vec2(.0001));
				float along = dot(target, forward) + 13. * grain.y;
				float across = dot(target, vec2(-forward.y,forward.x)) + 6. * grain.x;
				float feather = 1. - smoothstep(3.7, 4.95, max(abs(target.x), abs(target.y)));
				float falloff = exp(-abs(across)*2.78-abs(along)*.49) * feather;
				falloff *= 1. + 1.72 * crown;
				float glow = lamp_power * falloff * (.18 + film) * (OUTPUT_IS_SRGB ? 2.15 : 1.44);
				sky = mix(sky, (OUTPUT_IS_SRGB ? vec3(1.,.73,.39) : vec3(1.7,.84,.31)), clamp(glow*7.,0.,1.));
				sheen += glow;
			}
			float glint = crown * (.024 + film * .17);
			sky = mix(sky, vec3(.66,.77,.88), glint);
			sheen += glint;
			float wash = clamp(wetness * sheen * (1.-smoothstep(19.,39.,d)),0.,.86);
			float total = wash + ALPHA*(1.-wash);
			ALBEDO = (sky * wash + ALBEDO * ALPHA * (1.-wash)) / max(.00001,total);
			ALPHA = total;
		}
	}
}
