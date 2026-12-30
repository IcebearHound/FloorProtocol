shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/ride_finish.gdshaderinc"

uniform vec2 substrate;
instance uniform vec4 tint;
instance uniform float wheel = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Enamel panels on the two kits are oxide red and teal. Do not tint
	// the saddle, footboards, pinstriping, grips, tyres or light lenses.
	vec3 raw = COLOR.rgb;
	bool enamel = (raw.r > 0.5 && raw.g < 0.244 && raw.b < 0.21)
		|| (raw.r < 0.12 && raw.g > 0.35 && raw.b > 0.37);
	bool alloy = wheel > 0.0 && max(raw.r, raw.b) > 0.38;
	vec3 base = pow(raw, vec3(2.2));
	float metal = substrate.x;
	float rough = substrate.y;
	vec3 light = vec3(0.0);
	float gloss = 0.0;
	if (enamel || alloy) {
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		lacquer(tint, local, mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL), edge, base, metal, rough, light, gloss);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(base) : base;
	METALLIC = metal;
	ROUGHNESS = rough;
	CLEARCOAT = gloss * 0.72;
	CLEARCOAT_ROUGHNESS = 0.2;
	EMISSION = light;
}
