shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/ride_finish.gdshaderinc"

// One opaque surface per moving part, including the lenses. No scene colour
// reads, cube captures, transparent sorting or overlapping glass shells.
instance uniform vec2 lamps = vec2(0.0); // headlight, tail / brake
// RGB is a display-space swatch. W chooses a finish, or -1 for bare alloy.
instance uniform vec4 body_coat = vec4(1.0, 0.509804, 0.078431, 0.0);
instance uniform vec4 rim_coat = vec4(0.0, 0.0, 0.0, -1.0);
varying vec3 local;
varying flat float surface;

void vertex() {
	local = VERTEX;
	surface = UV2.x;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float occlusion = COLOR.a;
	float metal = UV.y;
	float rough = UV.x;
	vec3 light = vec3(0.0);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	if (surface == 1.0 || (surface == 6.0 && rim_coat.w >= 0.0)) {
		vec4 coat = surface == 1.0 ? body_coat : rim_coat;
		float gloss;
		lacquer(coat, local, mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n), edge, base, metal, rough, light, gloss);
		CLEARCOAT = 0.75 * gloss;
		CLEARCOAT_ROUGHNESS = 0.18;
	} else if (surface == 2.0) {
		light = vec3(1.0, 0.016, 0.005) * (0.085 + lamps.y);
	} else if (surface == 3.0) {
		light = vec3(0.82, 0.90, 1.0) * (0.04 + lamps.x);
	} else if (surface == 4.0) {
		// Object-space tread rolls with each rim. Fade the fine grooves
		// before their pitch becomes smaller than a pixel.
		float a = atan(local.y, local.z);
		float phase = 66.0 * a + abs(local.x) * 81.0;
		float detail = 1.0 - smoothstep(0.8, 2.9, fwidth(phase));
		float band = smoothstep(0.297, 0.321, length(local.yz));
		base *= 1.0 - 0.42 * band * detail * smoothstep(0.4, 0.85, cos(phase));
	} else if (surface == 5.0) {
		light = vec3(0.67, 0.81, 1.0) * lamps.x * 0.57;
	} else {
		light = vec3(0.039, 0.048, 0.068) * (0.3 + edge) * metal;
	}
	ALBEDO = (OUTPUT_IS_SRGB ? sqrt(base) : base) * mix(0.46, 1.0, occlusion);
	AO = occlusion;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = light * occlusion;
}
