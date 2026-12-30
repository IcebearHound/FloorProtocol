shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://shaders/veranda_weave.gdshaderinc"

uniform sampler2D zinc : source_color, filter_linear_mipmap, repeat_enable;
uniform float wetness;
varying vec2 surface;
varying float seed;
varying float side;

void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 axis=abs(MODEL_NORMAL_MATRIX*NORMAL);
	surface=axis.y>.7 ? p.xz : vec2(axis.x>.7 ? p.z : p.x,p.y);
	seed=INSTANCE_CUSTOM.r;
	side=NORMAL.y;
}

void fragment() {
	// Material ID in the second UV set, never in the albedo alpha.
	float part=round(UV2.x);
	vec2 dx=dFdx(surface);
	vec2 dy=dFdy(surface);
	vec2 du=dFdx(UV);
	vec2 dv=dFdy(UV);
	float detail=1.-smoothstep(21.,66.,length(VERTEX));
	float tooth=0.;
	if (detail>0.) {
		vec3 grain=textureGrad(zinc,surface*.63,dx*.63,dy*.63).rgb;
		if (OUTPUT_IS_SRGB) grain*=grain;
		tooth=(grain.g-.373)*detail;
	}
	float rough=.66;
	float wet=.12;
	vec3 tint=COLOR.rgb*COLOR.rgb;
	if (part==1.) {
		vec3 tile=fired_clay(surface,dx,dy).rgb;
		tint*=tile*mix(vec3(.94,1.,1.03),vec3(1.13,1.02,.91),seed);
		rough=.47;
		wet=.18;
	} else if (part==2.) {
		// Changes in the window industry are visible even across the street.
		tint*=seed<.175 ? vec3(.145,.355,.357) : (seed<.447 ? vec3(.477,.583,.588) : vec3(1.29,1.22,1.09));
		rough=.4;
	} else if (part==3.) {
		tint=sample_piece(vec2(1.,0.),UV,du,dv);
		if (OUTPUT_IS_SRGB) tint*=tint;
		tint*=vec3(.91+.17*seed,.93+.13*seed,.88+.2*seed);
		rough=.57;
	} else if (part==4.) {
		vec3 cotton=sample_piece(vec2(0.,1.),UV,du,dv);
		if (OUTPUT_IS_SRGB) cotton*=cotton;
		tint=seed<.5 ? cotton : cotton.bgr*vec3(.81,1.23,.91);
		rough=.95;
		wet=.39;
	} else if (part==5.) {
		tint*=seed<.42 ? vec3(.61,.74,.885) : vec3(.985,.902,.84);
		rough=.94;
		wet=.39;
	} else if (part==6.) {
		tint*=seed<.32 ? vec3(1.63,.573,.361) : (seed<.68 ? vec3(.69,.88,1.55) : vec3(.94,1.12,.98));
		rough=.46;
	} else if (part==7.) {
		tint*=mix(.59,.94,smoothstep(-1.,.015,side));
	} else if (part==8.) {
		tint*=mix(vec3(.705,.538,.44),vec3(1.11,1.21,1.27),seed);
		tint=mix(tint,vec3(.164,.073,.034),smoothstep(.061,.183,tooth)*.62);
		rough=.52;
	}
	tint*=max(.5,1.+tooth*.92)*(1.-wetness*wet);
	ROUGHNESS=max(.24,rough-wetness*.124);
	SPECULAR=rough>.88 ? .119 : .32;
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
}
