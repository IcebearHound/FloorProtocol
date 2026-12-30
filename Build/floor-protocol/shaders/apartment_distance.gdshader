shader_type spatial;
render_mode specular_schlick_ggx;

#include "res://shaders/apartment_sash.gdshaderinc"

void fragment() {
	vec2 at = (UV-.5)*vec2(1.30,-2.04);
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	vec2 pixel = max((abs(dx)+abs(dy))*.52,vec2(.0005));
	// From here the near sheet is already fully reflective. The opaque
	// insert receives depth haze at this facade, not at the next building.
	if (dot(VERTEX,VERTEX)<2916.) discard;
	float sky = smoothstep(-.08,.31,-(mat3(INV_VIEW_MATRIX)*VIEW).y);
	vec3 tint = distant_glass(at,pixel,sky,old_curtain(at,dx,dy));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	ROUGHNESS = .39;
	SPECULAR = .28;
}
