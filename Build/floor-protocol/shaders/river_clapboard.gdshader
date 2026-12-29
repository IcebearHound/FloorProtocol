shader_type spatial;
render_mode specular_schlick_ggx;

// The survey atlas is only 256 px across. Its UV still defines every
// course and mitre. Fine fibres and runoff live in metres, not in the atlas.
uniform sampler2D boards : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : repeat_enable, filter_linear_mipmap;
uniform sampler2D fibres : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 home;
uniform float wetness;
uniform bool lodgings=false;
uniform sampler2D stamp : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 face;

void vertex(){
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-home;
	face=MODEL_NORMAL_MATRIX*NORMAL;
}

float sill(vec2 p, float x, float y, float w) {
	vec2 d=vec2(abs(p.x-x)-w,p.y-y);
	float lip=(1.-smoothstep(.0,.084,d.x))*(1.-smoothstep(.0,.16,abs(d.y+.047)));
	float run=(1.-smoothstep(.012,.113,abs(d.x)))*smoothstep(-1.11,-.19,d.y)*step(d.y,.0);
	return lip+.67*run;
}

void fragment(){
	vec3 original=texture(boards,UV).rgb;
	vec2 wall=vec2(abs(face.x)>.6 ? at.z : at.x,at.y);
	float course=UV.y*15.;
	float d=length(VERTEX);
	float broad=1.-smoothstep(47.,86.,d);
	float fine=(1.-smoothstep(14.,39.,d))*(1.-smoothstep(.26,.88,fwidth(course)));
	float band=mix(.5,fract(floor(course)*.61803+.167),1.-smoothstep(.21,1.04,fwidth(course)));
	vec2 knot=UV*vec2(1.81,3.37);
	vec2 dx=dFdx(knot),dy=dFdy(knot);
	vec2 wx=dFdx(wall),wy=dFdy(wall);
	vec3 grain=vec3(.39);
	vec2 pore=vec2(0.);
	vec3 marks=vec3(0.);
	float streak=0.;
	if(broad>0.) {
		vec2 scale=vec2(.247,.313);
		marks=(textureGrad(lime,wall*scale,wx*scale,wy*scale).rgb-vec3(.68,.728,.7))*broad;
	}
	if(fine>0.) {
		grain=mix(grain,textureGrad(ash,knot+band*vec2(.83,.38),dx,dy).rgb,fine);
		pore=(textureGrad(fibres,knot.yx,dx.yx,dy.yx).rg*2.-1.)*fine;
		vec2 scale=vec2(1.27,.085);
		streak=(textureGrad(lime,wall*scale,wx*scale,wy*scale).r-.681)*fine;
	}
	float broken=(grain.r-.39)*.46+marks.g*.67+streak*.34;
	float upright=1.-smoothstep(.3,.88,abs(face.y));
	float lip=1.-smoothstep(.0,.113+fwidth(course)*.55,fract(course));
	lip*=1.-smoothstep(.18,.66,fwidth(course));
	float base=1.-smoothstep(.17,.93,at.y+broken*1.91);
	float under=1.-smoothstep(.04,.41,abs(at.y-3.63));
	float plumbing=0.;
	float darken=0.;
	float drain=0.;
	float reveal=0.;
	if(broad>0. && face.z>.8 && at.z>5.) {
		float service=lodgings ? 0. : 1.-smoothstep(5.35,5.6,at.z);
		vec2 meter=wall-vec2(-2.593,1.339);
		float pipes=1.-smoothstep(.025,.082,abs(abs(meter.x)-.251));
		pipes*=smoothstep(-.824,-.671,meter.y)*(1.-smoothstep(-.08,.046,meter.y));
		float body=1.-smoothstep(.177,.291,max(abs(meter.x),abs(meter.y)));
		float letter=1.-smoothstep(.188,.312,max(abs(meter.x),abs(meter.y-.49)*1.27));
		plumbing=service*max(pipes,max(body,letter));
		drain=1.-smoothstep(.033,.165,abs(wall.x-(at.z<6.? -7.56:5.79)));
		float behind=smoothstep(-1.34,-.59,meter.y)*(1.-smoothstep(-.57,-.19,meter.y));
		behind*=1.-smoothstep(.017,.133,abs(abs(meter.x)-.251)+broken*.4);
		darken=.6*behind*service;
		if(at.z>7.4) {
			reveal=max(sill(wall,.731,.94,.535),sill(wall,2.628,.94,1.064));
			reveal=max(reveal,sill(wall,4.499,.94,.534));
			reveal=max(reveal,sill(wall,1.735,4.69,1.07));
			// A short cast shadow just behind the rail of the window box.
			vec2 bracket=abs(wall-vec2(2.63,.665));
			reveal+=.81*(1.-smoothstep(.97,1.12,bracket.x))*(1.-smoothstep(.115,.374,bracket.y));
		} else {
			reveal=sill(wall,-5.31,4.69,1.);
			float line=length(vec2(max(0.,abs(wall.x+3.55)-1.83),at.y-3.32));
			reveal+=.64*(1.-smoothstep(.015,.086,line));
		}
	}
	bool mark=lodgings && face.x<-.8 && at.x<-7.7;
	if(mark){
		float ac=max(abs(wall.x-2.69)-.63,abs(wall.y-3.006)-.428);
		plumbing=max(plumbing,.79*(1.-smoothstep(-.05,.28,ac)));
		float stain=abs(wall.x-3.26)+.3*broken;
		darken+=.77*(1.-smoothstep(.026,.152,stain))*(1.-smoothstep(2.38,2.61,wall.y));
		reveal=sill(wall,-1.136,4.678,.704);
		reveal+=sill(wall,-4.851,1.192,.298)*.8;
		drain=1.-smoothstep(.03,.22,min(abs(wall.x+5.814),abs(wall.x-4.527)));
	}
	drain*=broad;
	plumbing*=broad;
	reveal*=broad;
	float seep=clamp(base*.86+.36*drain+.26*reveal+darken*broad,0.,1.)*upright;
	float exposed=1.-smoothstep(.0,.53,abs(at.z-5.25))*(1.-smoothstep(.85,1.24,abs(at.x+1.655)));
	float wet=wetness*upright*clamp(seep+.53*exposed,0.,1.);
	vec3 colour=mix(vec3(.748,.836,.781),vec3(.94,.916,.791),band);
	if(lodgings){
		colour*=mix(vec3(.6,.825,.749),vec3(.828,.93,.848),.39+band*.31);
		float apron=1.-smoothstep(.767,.791,at.y+.05*broken);
		colour*=mix(vec3(1.),vec3(.18,.436,.401),apron*upright);
		if(mark){
			vec2 st=vec2((wall.x+1.417)/5.964,(2.185-wall.y)/1.739)+.5;
			vec2 step_uv=vec2(1./5.964,-1./1.739);
			vec2 ink=textureGrad(stamp,st,wx*step_uv,wy*step_uv).rg;
			float salt=0.;
			if(fine>0.) {
				vec2 scale=vec2(.573,.95);
				salt=(textureGrad(lime,wall*scale,wx*scale,wy*scale).g-.727)*fine;
			}
			float exposed_wood=grain.r+.039*lip-broken*.16+marks.g*1.74+salt*1.64;
			float chips=smoothstep(.419,.463,exposed_wood);
			float coverage=clamp(.927-.72*chips-.34*lip-band*.11+streak*1.79,.03,.93);
			colour=mix(colour,vec3(.641,.097,.047),ink.r*coverage);
			colour=mix(colour,vec3(.017,.061,.074),ink.g*coverage);
		}
	}
	if(lodgings) colour*=clamp(.965+marks.g*2.146+streak*1.377,.55,1.19);
	float old=clamp(.53+broken*3.+seep*.58+lip*.35,0.,1.);
	colour*=clamp(.981+broken*1.75,.63,1.24);
	colour*=mix(vec3(1.),vec3(.34,.393,.294),seep*(1.-old*.32));
	colour*=1.-.092*lip-.125*under*upright;
	colour*=1.-.43*plumbing-.28*drain-.29*min(reveal,1.);
	colour*=1.-wet*.32;
	// Old dark undercoat exposed at splits, not painted stripes.
	float split=smoothstep(.16,.239,.385-grain.r+seep*.078+lip*.036);
	colour=mix(colour,colour*vec3(.55,.431,.32),split);
	ALBEDO=original*(OUTPUT_IS_SRGB ? sqrt(colour) : colour);
	NORMAL_MAP=vec3(.5+.09*pore.yx+vec2(.031*broken,.09*lip),1.);
	ROUGHNESS=clamp(.81-.13*band+broken*.7-wet*.28,.34,.93);
	SPECULAR=.29;
}
