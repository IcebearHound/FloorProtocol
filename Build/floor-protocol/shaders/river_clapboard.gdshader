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
	float band=fract(floor(course)*.61803+.167);
	vec2 knot=UV*vec2(1.81,3.37);
	vec3 grain=textureGrad(ash,knot+band*vec2(.83,.38),dFdx(knot),dFdy(knot)).rgb;
	vec2 pore=texture(fibres,knot.yx).rg*2.-1.;
	vec3 marks=texture(lime,wall*vec2(.247,.313)).rgb-vec3(.68,.728,.7);
	float streak=texture(lime,wall*vec2(1.27,.085)).r-.681;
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
	if(face.z>.8 && at.z>5.) {
		float service=1.-smoothstep(5.35,5.6,at.z);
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
	float seep=clamp(base*.86+.36*drain+.26*reveal+darken,0.,1.)*upright;
	float exposed=1.-smoothstep(.0,.53,abs(at.z-5.25))*(1.-smoothstep(.85,1.24,abs(at.x+1.655)));
	float wet=wetness*upright*clamp(seep+.53*exposed,0.,1.);
	vec3 colour=mix(vec3(.748,.836,.781),vec3(.94,.916,.791),band);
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
