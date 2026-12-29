shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/thermal_print.gdshaderinc"
uniform float printing;
uniform float hand;
varying vec3 local;

void vertex() {
	local=VERTEX;
	// The creases keep folding down the length of the arm.
	float fold=sin(166.*local.y+16.*local.z+printing*5.);
	VERTEX.xz*=1.+.037*fold*(1.-hand*.68);
}

void fragment() {
	thermal(local,hand,printing,ALBEDO,EMISSION,ROUGHNESS,SPECULAR);
}
