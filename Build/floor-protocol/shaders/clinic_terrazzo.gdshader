shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/paving_joint.gdshaderinc"

// One local metre grid across the stock MultiMeshes, infill and entrance. Remove the large chapter offset in the vertex stage.
uniform vec3 origin_m;
uniform mat3 to_clinic;
uniform sampler2D contact : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 site;
varying vec3 facing;

void vertex() {
	mat3 axes=to_clinic*mat3(MODEL_MATRIX);
	site=axes*VERTEX+to_clinic*(MODEL_MATRIX[3].xyz-origin_m);
	facing=normalize(axes*NORMAL);
}

float strip(float delta,float radius,float px) {
	return (1.-smoothstep(radius-px,radius+px,abs(delta)))*min(1.,radius*1.41/px);
}

void fragment() {
	vec2 p=abs(facing.y)>.7 ? site.xz : vec2(abs(facing.x)>.7 ? site.z : site.x,site.y);
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 footprint=max(abs(dx)+abs(dy),vec2(.0004));
	vec2 px=.53*footprint;
	float major=max(px.x,px.y);
	float detail=(1.-smoothstep(.014,.059,major))*(1.-smoothstep(12.,31.,length(VERTEX)));
	float layer=floor((site.y+.24)/3.2);
	float h=site.y-layer*3.2;
	bool lobby=layer<.5;
	bool lab=layer>.5 && layer<1.5;
	bool board=COLOR.a>.9;
	bool ceiling=board && h>2.3;
	vec3 colour=COLOR.rgb*COLOR.rgb;
	// Muted stone edging stays distinct from the saturated route vinyl.
	vec3 dye=lobby ? vec3(.271,.327,.412) : (lab ? vec3(.157,.263,.393) : vec3(.331,.253,.174));
	float rough=.524;
	float metal=0.;
	float ao=1.;
	float chip=0.;
	float bloom=0.;
	if(detail>0.) {
		vec2 f=vec2(.823);
		vec3 inclusion=textureGrad(aggregate,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) inclusion*=inclusion;
		chip=(inclusion.g-.445)*detail;
	}
	if(COLOR.a>.12 && detail>0.) {
		vec2 f=vec2(.202,.183);
		vec3 patches=textureGrad(lime,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) patches*=patches;
		bloom=(patches.g-.49)*detail;
	}
	float relief=chip*.0011;
	if(board && abs(facing.y)<.7) {
		colour=vec3(.284,.315,.293);
		rough=.706;
	} else if(ceiling) {
		// Satin tees over acoustic panel edges, aligned through each room.
		vec2 gap=abs(fract(p/.6+.5)-.5)*.6;
		float bar=max(strip(gap.x,.009,px.x),strip(gap.y,.009,px.y));
		float shadow=max(strip(gap.x,.015,px.x),strip(gap.y,.015,px.y));
		colour=vec3(.806,.789,.742)*(1.-.22*shadow+.12*bar+.23*chip);
		relief+=bar*.0017;
		rough=.842-.267*bar;
	} else if(board) {
		// Fine brass separators in poured terrazzo. The two-metre bays
		// continue across the tube of the stair and every former tile seam.
		float seam,rim,wear;
		joint_profile(fract(p*.5),footprint,vec2(2.),seam,rim,wear);
		float x=abs(p.x),z=abs(p.y);
		float inner=lobby ? 2. : (lab ? 4. : 5.1);
		float door=lobby ? abs(p.y-1.) : (lab ? abs(p.y+(p.x<0. ? 3.85 : 4.965)) :
			abs(z-5.56));
		float opening=1.-smoothstep(-px.y,px.y,door-(lobby ? .5 : .87));
		float side_door=lobby ? 1.-smoothstep(-px.x,px.x,abs(x-(p.x<0. ? 9.45 : 8.7))-1.02) : 0.;
		float outer=min(12.-x,10.-z);
		float partition=abs(x-inner);
		float wing=abs(p.y-1.97);
		// The two ward corridors are wider than diagnostics. Follow the
		// actual wall run, stopping the inlay at every public junction.
		bool crossing=lobby ? (p.y>1.97 || p.y< -6.8) : (lab ? p.y>(p.x<0. ? -.85 : 0.) :
			(p.y> -2.05 && p.y<(p.x<0. ? .85 : 2.05)));
		float aisle=crossing || opening>.5 ? 10. : partition;
		if(lobby && x>inner && side_door<.5) aisle=min(aisle,wing);
		vec2 scale=vec2(1./24.,1./20.);
		vec3 blocked=textureGrad(contact,p*scale+.5,dx*scale,dy*scale).rgb;
		float contact_shadow=lobby ? blocked.r : (lab ? blocked.g : blocked.b);
		float toe=1.-smoothstep(.078,.336,min(outer,aisle));
		float inset=strip(outer-.308,.047,major);
		float margin=strip(outer-.375,.006,major);
		if(lobby && p.y>9. && x<1.89) { inset=0.; margin=0.; toe=0.; }
		float lane=strip(x-inner+.316,.041,px.x)*(1.-opening);
		float tracer=strip(x-inner+.379,.005,px.x)*(1.-opening);
		if(crossing) { lane=0.; tracer=0.; }
		float zone=mix(.19,.04,smoothstep(.04,.99,10.-z));
		float line=max(inset,lane*(1.-smoothstep(9.57,9.65,z)));
		float gold=max(seam,max(margin,tracer*(1.-smoothstep(9.57,9.65,z))));
		vec3 stone=lab ? vec3(.55,.591,.648) : vec3(.607,.563,.482);
		if(x>inner && (!lobby || p.y<1.97)) stone=mix(stone,dye,.09);
		colour=mix(stone,dye,line*.875);
		colour*=1.+1.14*chip+.46*bloom-.109*toe-.064*wear+.043*rim-zone*.172;
		colour=mix(colour,vec3(.463,.339,.164),gold*.83);
		metal=.49*gold;
		rough=.463+.23*chip+.24*bloom+.128*toe-.083*gold;
		ao-=.132*toe+.33*contact_shadow;
		colour*=1.-.385*contact_shadow;
		relief+=.00048*rim-.00078*seam;
		// The wax is buffed through at the two queues, the stair mouth
		// and in front of the records and nursing desks. Use incidence
		// from the real fittings; a blackout leaves no luminous trail.
		if(detail>0.) {
			vec2 to_desk=lobby ? (p.x<0. ? p-vec2(-6.94,6.85) : (p-vec2(8.54,7.15)).yx) :
				p-vec2(0.,lab ? 3.68 : 2.16);
			float turn=1.-smoothstep(.29,1.57,length(to_desk*vec2(.62,1.))+.48*bloom);
			float landing=1.-smoothstep(.42,1.62,length((p+vec2(0.,.98))*vec2(.5,1.)));
			float walk=max(turn,landing);
			if(lobby) {
				float entrance=1.-smoothstep(.6,2.39,length((p-vec2(0.,9.48))*vec2(1.,.61)));
				walk=max(walk,entrance);
				// Ground-in grey rubber in two broken arcs where the
				// supply wheels turn off the stone, beneath the vinyl.
				vec2 arc=p-vec2(4.132,5.974);
				float radius=length(arc);
				float band=strip(abs(radius-1.178)-.23,.012,major);
				float scuff=band*smoothstep(.07,.58,min(arc.x,arc.y));
				scuff*=detail*smoothstep(-.065,.143,chip+.73*bloom);
				colour*=1.-.202*scuff;
				rough+=.14*scuff;
			}
			walk*=detail*(1.-contact_shadow)*(1.-gold);
			rough-=.141*walk;
			colour*=1.-.076*walk;
		}
		// Flush transfer plates rather than another plane over the door.
		float saddle=strip(partition,.079,px.x)*opening;
		float groove=strip(abs(partition)-.053,.0045,px.x)*opening;
		if(lobby) {
			saddle=max(saddle,strip(wing,.083,px.y)*side_door);
			groove=max(groove,strip(wing-.051,.0045,px.y)*side_door);
			float entry=1.-smoothstep(1.875-px.x,1.875+px.x,x);
			saddle=max(saddle,strip(p.y-9.939,.061,px.y)*entry);
			groove=max(groove,strip(abs(p.y-9.939)-.032,.006,px.y)*entry);
		}
		if(lab) {
			float clinic=1.-smoothstep(.87-px.x,.87+px.x,min(abs(p.x+5.48),abs(p.x-6.16)));
			saddle=max(saddle,strip(p.y-6.11,.083,px.y)*clinic);
			groove=max(groove,strip(abs(p.y-6.11)-.051,.0045,px.y)*clinic);
		}
		// Twin contrasting lines only at an active stair mouth, never
		// at the old back landing, the hose cabinet or the third-floor guard.
		float warning=max(strip(p.y+1.312,.029,px.y),strip(p.y+1.244,.009,px.y));
		warning*=1.-smoothstep(.862-px.x,.862+px.x,abs(x-1.));
		if((lobby && p.x>0.) || (layer>1.5 && p.x<0.)) warning=0.;
		vec3 caution=lobby ? vec3(.066,.23,.199) : (lab ? vec3(.084,.202,.305) : vec3(.142,.244,.176));
		colour=mix(colour,caution*.78,warning);
		colour=mix(colour,vec3(.31,.351,.33)*(1.-.59*groove+.66*chip),saddle);
		rough=mix(rough,.364+.18*groove,saddle);
		metal=mix(metal,.48,saddle);
		relief-=groove*.001;
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-.123),vec3(.123)));
	colour=clamp(colour,vec3(.016),vec3(.91));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(colour) : colour;
	ROUGHNESS=clamp(rough,.256,.914);
	METALLIC=metal;
	AO=ao;
	SPECULAR=.305;
}
