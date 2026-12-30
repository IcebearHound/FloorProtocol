shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

#include "res://shaders/veranda_weave.gdshaderinc"

uniform sampler2D zinc : source_color, filter_linear_mipmap, repeat_enable;
uniform float wetness;
varying float seed;
varying float panes;
varying vec3 sideways;

void vertex() {
	seed=INSTANCE_CUSTOM.r;
	sideways=normalize(MODELVIEW_MATRIX[0].xyz);
	panes=abs(NORMAL.x)>.8 ? 2. : 7.;
}

void fragment() {
	// Outer storm windows: the occupied room and stair lights behind
	// them remain real. No curtains or painted reflections looking out.
	float d=length(VERTEX);
	vec2 at=UV*vec2(panes,1.);
	vec2 dx=dFdx(at);
	vec2 dy=dFdy(at);
	float index=floor(at.x);
	float different=fract(seed*8.71+index*.327);
	float sky=smoothstep(-.13,.46,-(mat3(INV_VIEW_MATRIX)*VIEW).y);
	float grazing=1.-abs(dot(VIEW,NORMAL));
	float run=smoothstep(.035,.36,UV.y)*(1.-smoothstep(.745,1.,UV.y));
	float detail=1.-smoothstep(19.,67.,d);
	float streak=0.;
	if (detail>0.) {
		vec2 pitch=vec2(.97,.217);
		vec3 tooth=textureGrad(zinc,at*pitch+seed,dx*pitch,dy*pitch).rgb;
		if (OUTPUT_IS_SRGB) tooth*=tooth;
		streak=detail*(tooth.g-.38);
	}
	vec3 tint=mix(vec3(.081,.139,.15),vec3(.262,.38,.435),sky);
	tint*=mix(.62,1.16,different)*(.685+.315*run)*(.97+streak*1.46);
	float alpha=.332+.264*grazing+.089*wetness+.087*different;
	float veil=0.;
	if (FRONT_FACING && panes>5. && seed>.16) {
		// Gather against the central pier or an end. Shift the cloth a
		// little behind the shallow aluminium track as the player passes.
		float left=seed>.64 ? .318 : .125;
		float edge=seed<.42 ? abs(UV.x-.5) : (seed>.797 ? 1.-UV.x : UV.x);
		edge+=.014*dot(VIEW,sideways);
		veil=(1.-smoothstep(left-.015,left,edge))*smoothstep(.057,.094,UV.y);
		if (veil>0.) {
			float direction=seed<.42 ? sign(UV.x-.5) : (seed>.797 ? -1. : 1.);
			vec2 rate=vec2(direction/(left*panes),1.);
			vec3 lace=sample_piece(vec2(1.),vec2(edge/left,UV.y),dx*rate,dy*rate);
			if (OUTPUT_IS_SRGB) lace*=lace;
			vec3 dye=seed>.73 ? vec3(.713,.84,.862) : vec3(1.,.885,.727);
			tint=mix(tint,lace*dye,.792*veil);
			alpha=mix(alpha,.95,veil);
		}
	}
	if (index==floor(seed*4.)+1. && UV.y>.265 && seed>.38) alpha*=.079;
	if (!FRONT_FACING) alpha=.093+.125*grazing+.09*wetness;
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	ROUGHNESS=.295+.12*veil-.09*wetness;
	SPECULAR=.41;
	ALPHA=alpha*(1.-smoothstep(172.,219.,d));
}
