shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/walkup_rooms.gdshaderinc"

// A returning house has the same curtains. The main district's skyline
// fade and world-space household seed would change on a long walk or
// when the little camera stage folds back to the origin.
uniform vec2 parcel_origin;
uniform float roof_height;
varying float height;

void vertex() {
	height=VERTEX.y;
	plot=dwelling(parcel_origin);
}

void fragment() {
	vec3 glow=vec3(0.);
	float kind=round(UV2.x);
	vec3 pigment=COLOR.rgb*COLOR.rgb;
	if (kind<6.) {
		pigment=suite(kind,round(UV2.y),UV,dFdx(UV),dFdy(UV),glow);
		float plinth=1.-smoothstep(.041,.572,height);
		float eave=smoothstep(roof_height-.427,roof_height,height);
		pigment*=1.-.38*plinth-.196*eave;
	}
	vec3 paint=wash(pigment,wetness);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	EMISSION=glow;
	ROUGHNESS=(brick ? .922 : .806)-.157*wetness;
	SPECULAR=.209;
}
