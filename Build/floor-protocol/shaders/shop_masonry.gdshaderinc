// Only the outside material slots on the original six businesses. World
// metres around a return, source UVs for sheet metal & historic shopfronts.
uniform mat4 street_from_mesh;
uniform vec4 plan;  // west, east, back, front
uniform vec2 levels; // apron and soffit
uniform int finish; // clay, painted brick, concrete, metal, postal atlas, arch atlas
uniform bool rising_walk;
uniform vec4 colour : source_color;
uniform sampler2D source_sheet : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D clay : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pointing : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness;
varying vec3 here;
varying vec3 face;

void vertex() {
	here=(street_from_mesh*vec4(VERTEX,1.)).xyz;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float line_at(float distance_m,float radius,float px) {
	return (1.-smoothstep(radius-px,radius+px,abs(distance_m)))*min(1.,1.4*radius/px);
}

float panes(vec2 p,vec2 aa) {
	// The four arch centres on the 696 x 839 source elevation. Exclude
	// the stone mullions, vented heads, lower shop and existing cooler.
	float a=min(abs(p.x-105.),abs(p.x-263.5));
	float b=min(abs(p.x-436.5),abs(p.x-600.5));
	vec2 edge=vec2(min(a,b),min(abs(p.y-226.),abs(p.y-451.)));
	vec2 margin=1.-smoothstep(vec2(30.,58.)-aa,vec2(30.,58.)+aa,edge);
	float bar=1.-line_at(edge.y-1.,2.,aa.y);
	if(p.y>479. && abs(p.x-436.5)<26.) return 0.;
	return margin.x*margin.y*bar;
}

void fragment() {
	bool side=abs(face.x)>.69;
	bool flat_top=abs(face.y)>.69;
	float w=plan.y-plan.x;
	float l=plan.w-plan.z;
	float x=here.x-plan.x;
	float z=plan.w-here.z;
	float along=side ? (face.x>0. ? w+z : 2.*(w+l)-z) : (face.z>0. ? x : 2.*w+l-x);
	vec3 tangent=side ? vec3(0.,0.,-sign(face.x)) : vec3(sign(face.z),0.,0.);
	vec2 p=flat_top ? here.xz : vec2(along,here.y-levels.x);
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 px=max(.54*fwidth(p),vec2(.00035));
	vec2 du=dFdx(UV),dv=dFdy(UV);
	float d=length(VERTEX);
	float medium=1.-smoothstep(40.,83.,d);
	float fine=(1.-smoothstep(14.,41.,d))*(1.-smoothstep(.029,.118,max(px.x,px.y)));
	vec3 pigment=OUTPUT_IS_SRGB ? colour.rgb*colour.rgb : colour.rgb;
	float bloom=0.;
	float grit=0.;
	if(medium>0.) {
		vec2 scale=vec2(.123,.221);
		vec3 wash=textureGrad(lime,p*scale,dx*scale,dy*scale).rgb;
		if(OUTPUT_IS_SRGB) wash*=wash;
		bloom=(wash.g-.49)*medium;
	}
	if(fine>0.) {
		vec2 scale=vec2(1.03,.39);
		vec3 wear=textureGrad(zinc,p*scale,dx*scale,dy*scale).rgb;
		if(OUTPUT_IS_SRGB) wear*=wear;
		grit=(wear.g-.374)*fine;
	}
	float base=levels.x;
	if(rising_walk) base=mix(.15,.697071,smoothstep(-78.25,-73.653,here.z));
	float height=here.y-base;
	float above=levels.y-here.y;
	float drip=1.-smoothstep(.016,.31,above+.28*bloom);
	float splash=1.-smoothstep(.008,.39,height+bloom*.36+grit*.55);
	float damp=1.-smoothstep(.046,1.07,height+.85*bloom+.45*grit);
	float shelter=0.;
	if(rising_walk && here.z>plan.w-.34) {
		float edge=abs(here.x-11.7875);
		shelter=(1.-smoothstep(8.58,9.19,edge))*(1.-smoothstep(3.87,4.03,here.y));
		drip=max(drip,shelter*smoothstep(3.25,3.89,here.y));
	}
	float water=wetness*clamp(.62+.37*damp+.64*bloom-.22*drip,0.,1.);
	water*=FRONT_FACING ? 1.-.59*shelter : 0.;
	float gloss=0.;
	float rough=.83;
	float metal=0.;
	float relief=0.;
	float occlusion=1.;
	vec3 tint=pigment;
	if(finish<2 && !flat_top) {
		// The brick and the raked joint come from the same scan. Do not
		// stretch a tiny 256 px shop image over the entire side alley.
		if(medium>0.) {
			vec2 pitch=vec2(2.50,2.556);
			vec3 body=textureGrad(clay,p/pitch,dx/pitch,dy/pitch).rgb;
			if(OUTPUT_IS_SRGB) body*=body;
			vec3 fired=mix(body,pigment,.31)+.024;
			if(finish==1) fired=pigment*(.97+.76*(body.g-.131));
			tint=mix(pigment,fired,medium);
			if(fine>0.) {
				vec3 mortar=textureGrad(pointing,p/pitch,dx/pitch,dy/pitch).rgb;
				float rebate=1.-smoothstep(.822,.86,mortar.b);
				float strength=finish==1 ? .54 : .89;
				vec3 n=(FRONT_FACING ? face : -face)+fine*strength*(tangent*(mortar.x*2.-1.)+vec3(0.,mortar.y*2.-1.,0.));
				NORMAL=normalize(mat3(VIEW_MATRIX)*n);
				occlusion-=fine*rebate*.16;
				tint*=1.-strength*.12*fine*rebate;
			}
		}
		if(finish==1) {
			float foot=1.-smoothstep(.488-px.y,.488+px.y,height);
			float bead=line_at(height-.513,.014,px.y);
			tint=mix(tint,vec3(.057,.113,.101)*(1.+bloom),foot*.86);
			tint*=1.-.38*bead;
		}
	} else if(finish==2 && !flat_top) {
		// Cast returns, equal shutter boards and paired recessed ties.
		if(fine>0.) {
			vec2 form=vec2(1.2,.89);
			vec2 slab=(fract(p/form)-.5)*form;
			vec2 gap=form*.5-abs(slab);
			float score=max(line_at(gap.x,.0038,px.x),line_at(gap.y,.0042,px.y));
			float pin=length(abs(slab)-vec2(.472,.31));
			float hole=1.-smoothstep(.009,.017+px.x,pin);
			tint*=1.-fine*(.24*score+.48*hole);
			relief=.0019*grit-fine*(.0018*score+.0032*hole);
		}
		tint*=1.+.64*grit;
	} else {
		// Original atlas: keep the arches, carved spandrels, loading doors,
		// painted joinery and roof. No edits to signs or clear window slots.
		vec3 raw=textureGrad(source_sheet,UV,du,dv).rgb;
		if(OUTPUT_IS_SRGB) raw*=raw;
		tint=raw*pigment;
		if(finish==3) {
			rough=.562+grit*.426;
			metal=.268;
			tint*=.97+.48*grit;
			relief=.009*(raw.g-.28)*fine+.001*grit;
		} else if(finish==4 && UV.x>.390 && UV.x<.517 && UV.y<.126) {
			// Only the brick swatch of Houses. Keep the shutter, window
			// rebates and rolled roof on their original atlas islands.
			vec2 joint=abs(fract(p/vec2(.30,.15)+.5)-.5)*vec2(.30,.15);
			float grout=max(line_at(joint.x,.002,px.x),line_at(joint.y,.002,px.y));
			float base_band=1.-smoothstep(.54-px.y,.54+px.y,here.y);
			float stripe=line_at(here.y-1.04,.067,px.y);
			tint=mix(vec3(.65,.69,.70),vec3(.051,.096,.16),base_band);
			tint=mix(tint,vec3(.012,.133,.46),stripe);
			tint*=1.+.49*grit-.31*grout*fine;
			rough=.46+.27*grout;
		} else if(finish==5 && !flat_top && here.y>4.28 && here.y<10.82) {
			vec2 size=vec2(696.,839.);
			vec2 aa=max(.55*(abs(du)+abs(dv))*size,vec2(.18));
			gloss=panes(fract(UV)*size,aa);
			float sky=smoothstep(-.05,.46,-(mat3(INV_VIEW_MATRIX)*VIEW).y);
			vec3 glass=mix(vec3(.035,.057,.062),vec3(.149,.224,.254),sky);
			tint=mix(tint,mix(raw,glass,.69),gloss);
			rough=mix(.86,.319,gloss);
		}
	}
	if(finish==2 || finish==3) {
		vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
		vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
		NORMAL=normalize(NORMAL-clamp(slope,vec3(-.29),vec3(.29)));
	}
	float stain=(.934+1.03*bloom+.39*grit)*(1.-.167*damp-.232*drip);
	if(FRONT_FACING) {
		tint*=mix(stain,1.,gloss*.79);
		tint*=mix(vec3(1.),vec3(.622,.768,.688),splash);
	}
	tint*=1.-water*.196;
	tint=clamp(tint,vec3(.009),vec3(.94));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	ROUGHNESS=clamp(rough-.192*water+.07*bloom,.198,.96);
	METALLIC=metal;
	AO=occlusion;
	SPECULAR=.287+.124*gloss;
}
