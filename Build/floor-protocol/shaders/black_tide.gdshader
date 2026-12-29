shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float tide = 0.0;
uniform bool wall = false;
uniform vec2 wake = vec2(100.,100.);
uniform sampler2D sediment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;

void vertex(){
	local=VERTEX;
	if(!wall){
		VERTEX.y+=sin(tide*1.49+VERTEX.x*3.9+VERTEX.z)*.046+cos(tide*2.1+VERTEX.z*3.1)*.037;
	}else if(UV.y<.02){
		VERTEX.y+=sin(tide*1.8+VERTEX.x*3.6)*.049;
	}
}

void fragment(){
	vec2 p=wall?local.xy:local.xz;
	float a=texture(sediment,p*vec2(.43,.89)+vec2(tide*.023,tide*-.054)).r;
	float b=texture(sediment,p.yx*vec2(1.3,.47)+vec2(.16,tide*.051)).g;
	// Long swells carry a broken reflection of the two ceiling strips.
	// The shorter capillary wake follows the head, not the camera.
	vec2 drift=vec2(.23,-.31)*tide;
	float wave=sin(p.x*3.39+p.y*2.03+tide*1.96)*.39+cos(p.y*5.72-p.x*2.87-tide*1.61)*.16;
	float ripple=sin(p.y*18.+tide*2.31+a*3.2+p.x*.83+wave*4.6);
	float foam=sin(dot(p+drift,vec2(17.92,31.28))+b*6.+wave*8.19)*.5+.5;
	float crest=pow(max(0.,ripple),6.)*(.24+foam*.76);
	float edge=wall?1.-smoothstep(.018,.058,UV.y):pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float reflection=abs(abs(p.x+wave*.55+ripple*.086)-.876);
	float lamp=(1.-smoothstep(.039,.256,reflection))*(.11+crest*.98);
	float radial=length((p-wake)*vec2(.79,1.));
	float pulse=sin(radial*22.3-tide*7.49+wave*1.96);
	float circle=pow(max(0.,pulse),5.)*(1.-smoothstep(.12,1.94,radial));
	vec3 water=mix(vec3(.0015,.01,.017),vec3(.005,.094,.114),clamp(.36+a*b*.29+wave*.86,0.,1.));
	vec3 glint=vec3(.26,.57,.54)*(lamp+.61*circle+crest*.21);
	ALBEDO=water+vec3(.046,.184,.198)*edge+(wall?vec3(.0,.081,.068)*crest:glint);
	ALPHA=wall?.65+edge*.27:.81+crest*.14;
}
