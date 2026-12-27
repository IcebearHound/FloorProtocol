shader_type spatial;
uniform sampler2D cast_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roughcast : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D chips : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D salts : repeat_enable, filter_linear_mipmap;
uniform vec3 home;
uniform float wetness;
varying vec3 at;
varying vec3 face;
void vertex() {
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-home;
	face=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	// This surface also carries part of the original foundation inside.
	vec3 concrete=texture(cast_stone,UV).rgb;
	vec3 bump=texture(roughcast,UV).rgb;
	float rough=.91;
	float strength=.34;
	bool top=abs(face.y)>.57;
	vec2 p=vec2(abs(face.x)>.57? at.z:at.x,top ? at.z:at.y);
	vec2 t=vec2((p.x+2.5)/.647,(p.y-5.251)/.439);
	vec2 width=max(fwidth(t),vec2(.001));
	vec2 gap=.5-abs(fract(t)-.5);
	vec2 relief=1.-smoothstep(vec2(.001),vec2(.007,.011)+width*.53,gap);
	vec3 stones=texture(chips,p*.604).rgb;
	vec3 texture_bump=texture(roughcast,p*.726).rgb;
	float salt=texture(salts,p*.39).r-.607;
	if(at.z>5.249 && at.y<.48 && at.x> -2.502 && at.x< -.557){
		if(OUTPUT_IS_SRGB) stones*=stones;
		float edge=min(abs(at.z-8.322),min(abs(at.z-8.623),abs(at.z-8.93)));
		float seam=max(relief.x,top && at.z<8.321 ? relief.y:0.);
		float dirt=1.-smoothstep(.009,.14,min(abs(at.x+2.5),abs(at.x+.56))+salt*.26);
		float wet=wetness*smoothstep(7.91,8.74,at.z+salt*3.);
		float foot=distance(at.xz,vec2(-1.65,7.75));
		float worn=1.-smoothstep(.14,.81,foot);
		vec3 granite=mix(vec3(.26,.36,.39),vec3(.41,.477,.508),fract(floor(t.x)*.482+floor(t.y)*.624));
		vec3 surf=granite*stones*(.948+salt*1.77+.15*worn);
		surf*=1.-.49*seam-.27*dirt-.16*wet;
		if (top) surf*=1.+.22*(1.-smoothstep(.0,.041,edge));
		concrete=OUTPUT_IS_SRGB ? sqrt(surf) : surf;
		bump=texture_bump;
		strength=.58;
		rough=clamp(.756+salt-.36*wet-.061*worn,.27,.91);
	}
	ALBEDO=concrete;
	NORMAL_MAP=bump;
	NORMAL_MAP_DEPTH=strength;
	ROUGHNESS=rough;
	SPECULAR=.22;
}
