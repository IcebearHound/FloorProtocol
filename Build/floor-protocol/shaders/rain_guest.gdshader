shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/rain_runoff.gdshaderinc"

uniform sampler2D atlas : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D linen : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool wrappings;
uniform float beam;
uniform float clock;
uniform vec3 slip;
varying vec3 local;

void vertex(){
	local=VERTEX;
	if(wrappings && COLOR.a>.5 && COLOR.a<.7) {
		// Only the frayed ends move freely. Their roots remain on the same
		// moving bones as the wound fabric, even between two native clips.
		float hanging=UV.y*UV.y;
		float phase=UV.y*5.7-clock*6.1+COLOR.r*22.+UV.x*.58;
		float short_end=step(.623,COLOR.a);
		vec3 air=(slip+vec3(.031*cos(phase),.009*sin(phase),.022*sin(1.6*phase)))*(1.-.59*short_end);
		air.y-=short_end*.063;
		VERTEX+=inverse(mat3(MODEL_MATRIX))*air*hanging;
	}
	drip_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec3 dye=texture(atlas,UV).rgb;
	if (OUTPUT_IS_SRGB) { dye=pow(dye,vec3(2.2)); }
	float value=dot(dye,vec3(.25,.66,.09));
	vec2 flow=vec2(.84*local.x+.33*local.z,local.y*.29+.029*clock);
	vec3 bead=texture(fibre,flow*.835).rgb;
	vec3 speck=texture(fibre,UV*5.7).rgb;
	float grain=smoothstep(.09,.71,speck.g);
	float dew=smoothstep(.22,.64,bead.r);
	vec3 base=mix(dye,vec3(value),wrappings ? .82 : .39);
	if (wrappings) {
		vec3 rag=texture(linen,UV2).rgb;
		if (OUTPUT_IS_SRGB) { rag=pow(rag,vec3(2.2)); }
		vec3 cotton=rag*pow(COLOR.rgb,vec3(2.2));
		vec3 old=pow(max(base,vec3(.0001)),vec3(.51));
		base=cotton*mix(.27+old*1.36,vec3(1.43),step(.5,COLOR.a))*(.8+.61*grain);
		value=rag.r;
	} else {
		base*=vec3(.76,.81,.79)*(.76+.53*grain)*COLOR.r;
	}
	// Recover relief in view space; no tangents are required on the FBX.
	float rise=(.00094*grain+(wrappings ? .0039 : .0014)*sqrt(value)+.0011*dew);
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 du=cross(dy,NORMAL),dv=cross(NORMAL,dx);
	float det=dot(dx,du);
	NORMAL=normalize(NORMAL-sign(det)*(dFdx(rise)*du+dFdy(rise)*dv)/max(1.e-10,abs(det)));
	float rim=pow(max(.0,1.-abs(dot(NORMAL,VIEW))),3.);
	float cold=max(.0,dot(NORMAL,normalize(vec3(-.77,.55,.31))));
	float kick=max(.0,dot(NORMAL,VIEW));
	vec3 edge=vec3(.58,.77,.93)*(.056+.21*cold+.38*rim);
	vec3 lamp=vec3(1.,.88,.73)*beam*(.089+.46*kick);
	vec3 albedo=base*(wrappings ? .61 : .51);
	vec3 light=base*(edge+lamp);
	light+=vec3(.088,.107,.132)*dew*(.033+.21*rim+.47*beam*pow(kick,8.));
	ALBEDO=OUTPUT_IS_SRGB ? pow(albedo,vec3(.455)) : albedo;
	EMISSION=OUTPUT_IS_SRGB ? pow(light,vec3(.455)) : light;
	if (wrappings && runoff.w>.0) { wash(ALBEDO,EMISSION,false); }
	SPECULAR=.21+.31*dew;
	ROUGHNESS=.68-.36*dew;
}
