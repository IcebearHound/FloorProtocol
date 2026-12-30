shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/walkup_rooms.gdshaderinc"

uniform vec3 map_origin;
uniform float roof_height;
uniform vec4 air_horizon : source_color = vec4(.49,.628,.712,1.);
varying vec3 local;
varying float skyline;

void vertex() {
	local=VERTEX;
	plot=dwelling(MODEL_MATRIX[3].xz);
	vec2 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	// Same transfer as the old second pass, evaluated on the opaque body.
	skyline=max(smoothstep(85.,850.,length(world-CAMERA_POSITION_WORLD.xz)),
		smoothstep(650.,1040.,length(world-map_origin.xz)));
}

void fragment() {
	vec2 dx=dFdx(UV);
	vec2 dy=dFdy(UV);
	float kind=round(UV2.x);
	vec3 emitted=vec3(0.);
	vec3 pigment=COLOR.rgb*COLOR.rgb;
	if (kind<6. && skyline<1.) {
		pigment=suite(kind,round(UV2.y),UV,dx,dy,emitted);
		float plinth=1.-smoothstep(.041,.572,local.y);
		float eave=smoothstep(roof_height-.427,roof_height,local.y);
		float corner=max(0.,1.-length(local.xz-vec2(9.,0.)));
		pigment*=1.-.38*plinth-.196*eave-.087*corner;
	}
	vec3 paint=wash(pigment,wetness);
	ALBEDO=(OUTPUT_IS_SRGB ? sqrt(paint) : paint)*(1.-skyline);
	EMISSION=mix(emitted,air_horizon.rgb,skyline);
	ROUGHNESS=(brick ? .922 : .806)-.157*wetness;
	SPECULAR=.209*(1.-skyline);
}
