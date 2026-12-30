shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;

// One depth-only sample per optical pixel. Use the viewing camera, not
// player position: someone in the tunnel can still be watching the street.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 horizon : source_color;
uniform vec3 glow_direction;
uniform float density;
uniform float afterglow;
uniform sampler2D urban_roofs : repeat_disable, filter_nearest;
uniform bool urban_veil = false;
// Above-grade road strips and the actual positions of the municipal bulbs.
uniform sampler2D pavement : repeat_disable, filter_nearest;
uniform sampler2D posts : repeat_disable, filter_nearest;
uniform sampler2D tooth : repeat_enable, filter_linear_mipmap;
uniform vec3 district_origin;
uniform float lamp_height;
uniform float wetness;
uniform float lamp_power;
uniform float intensity;

#include "res://shaders/puddle.gdshaderinc"

void vertex() {
	// Let opaque walls reject near air before the depth lookup. The corner
	// rays give a conservative plane inside the 12 m haze onset. Wet roads
	// can start closer; leave the station dust and orthographic lenses alone.
	float clip_z = 1.0;
	float eye_y = CAMERA_POSITION_WORLD.y - district_origin.y;
	if (eye_y >= -4.0 && PROJECTION_MATRIX[3][3] == 0.0) {
		float clear_path = 11.5;
		if (wetness > 0.01 && eye_y > 0.30) {
			clear_path = min(clear_path, max(0.32, eye_y - 0.26));
		}
		vec3 ray = normalize((INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 1.0, 1.0)).xyz);
		vec4 clip = PROJECTION_MATRIX * vec4(ray * clear_path, 1.0);
		clip_z = clamp(clip.z / clip.w, CLIP_SPACE_FAR, 1.0);
	}
	POSITION = vec4(VERTEX.xy, clip_z, 1.0);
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
		// The suspended water hangs low. Keep roof lines readable over
		// the first two streets and lose the outer city into the horizon.
		float rise = max(0., ground + abs(offset.y)*.42 - 1.8);
		float low = 1. / (1. + rise*.17);
		float nearby = mix(.32,.84,low) + .085*intensity;
		float column = mix(nearby,1.,smoothstep(105.,226.,d));
		float haze = (1.0 - exp(-depth * density * column)) * smoothstep(0.0, 26.0, depth);
		float toward = max(dot(offset / d, glow_direction), 0.0);
		ALBEDO += afterglow * vec3(0.86, 0.27, 0.10) * pow(toward, 4.0);
		ALPHA = min(haze, 0.88) * smoothstep(-1.7, 0.0, ground);
	}
	vec3 here = CAMERA_POSITION_WORLD - district_origin + offset;
	// B10: a cold veil of brake dust. Use the eye AND the receiver;
	// neither a street camera nor an upstairs window inherits station air.
	vec3 eye = CAMERA_POSITION_WORLD - district_origin;
	if (z > 0. && eye.y < -4. && eye.z < -68. && eye.z > -85. && eye.x > 2. && eye.x < 75. && here.y < -3.) {
		float entry = smoothstep(2.,11.,eye.x) * smoothstep(3.,7.,-eye.y);
		float range_m = length(offset);
		float dust = smoothstep(3.,32.,range_m);
		float pool = 1.-smoothstep(-10.,-7.,here.y);
		vec3 cold = vec3(.006,.018,.021) * (.65+.49*pool);
		ALBEDO = OUTPUT_IS_SRGB ? sqrt(cold) : cold;
		ALPHA = entry * min(.986, .94*dust+.11*smoothstep(1.8,12.,range_m));
	}
	// The three solid city blocks previously had a second translucent
	// haze pass per surface. Compose it after street air, at receiver depth.
	if (urban_veil && z > 0. && d2 > 7225. && here.y > .1 && here.y < 32.) {
		float roof = textureLod(urban_roofs,here.xz/2048.+.5,0.).r * 31.875;
		if (here.y < roof) {
			float outer = max(smoothstep(85.,850.,length(offset.xz)),
				smoothstep(650.,1040.,length(here.xz)));
			float total = ALPHA + (1.-ALPHA)*outer;
			ALBEDO = mix(ALBEDO,horizon.rgb,outer/max(.00001,total));
			ALPHA = total;
		}
	}
	// Take derivatives before the per-pixel mask. A grazing street and a
	// low-resolution camera need coarser detail at the same world distance.
	vec2 footprint = vec2(0.);
	if (wetness > .01) footprint = fwidth(here.xz);
	// Resolve only the shallow ground band, never the player's hands, a
	// basement, a distant skyline or an upper storey. The receiver mask
	// excludes interiors that happen to share the street's elevation.
	if (wetness > 0.01 && z > 0. && here.y > -0.045 && here.y < .225
			&& offset.y < -.36 && d2 < 1521.) {
		vec2 city = vec2(420.,300.);
		float floor_type = textureLod(pavement, here.xz/city+.5, 0.).r;
		if (floor_type > .60) {
			float d = sqrt(d2);
			vec2 texels = footprint * vec2(textureSize(tooth, 0));
			float lod = log2(max(1., .24 * max(texels.x, texels.y)));
			vec2 grain = textureLod(tooth, here.xz * .24, min(lod, 5.)).rg - vec2(.608,.65);
			// The broader wear pattern is about a quarter of the frequency.
			float worn = textureLod(tooth, here.zx * .058, clamp(lod - 2., 1., 4.)).r;
			float crown = 0.;
			if (intensity > 0. && d2 < 81.) {
				crown = drop_rings(here.xz, footprint) * intensity * (1. - smoothstep(4., 9., d));
			}
			float film = .18 + .82 * smoothstep(.57, .68, worn + .31 * grain.x);
			float fresnel = pow(clamp(1.+offset.y/d,0.,1.),3.);
			float sheen = film * fresnel * mix(.42,.21,lamp_power);
			vec3 sky = horizon.rgb * mix(.86,1.42,lamp_power);
			// Project a mirror ray onto the real lamps. The broad lobe
			// breaks into flecks across the tooth of the wet asphalt.
			if (lamp_power > .02) {
				vec2 slope = offset.xz / (-offset.y);
				vec2 hit = here.xz + slope * (lamp_height - here.y);
				vec4 bulb = textureLod(posts, hit/city+.5, 0.);
				if (bulb.a > .1) {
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
